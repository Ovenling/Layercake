//! A single submission runs uploads, compute passes and the fragment shader.
//! Resources are reused only after the submission fence has signaled.
mod context;
mod input;
mod memory;
mod pipeline;
mod video;
use super::*;
use ash::vk;
use context::Context;
use memory::{Buffer, COLOR, Offsets, Texture};
use pipeline::{Module, Pipeline, descriptor};
use std::rc::Rc;
use vk::{AccessFlags as Access, ImageLayout as Layout, PipelineStageFlags as Stage};

trait Checked<T> {
    fn context(self, action: &str) -> Result<T>;
}
impl<T> Checked<T> for std::result::Result<T, vk::Result> {
    fn context(self, action: &str) -> Result<T> {
        self.map_err(|e| format!("Vulkan failed while {action}: {e}"))
    }
}
#[cfg(windows)]
pub(crate) fn available() -> bool {
    // The default may be requested on every message of a render stream.
    // Keep only the probe result. Each renderer still owns its actual device.
    static AVAILABLE: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *AVAILABLE.get_or_init(|| Context::new().is_ok())
}

pub(crate) struct Device {
    context: Rc<Context>,
    vertex: Module,
    target: vk::RenderPass,
    wide: vk::RenderPass,
    pool: vk::CommandPool,
    cmd: vk::CommandBuffer,
    fence: vk::Fence,
    descriptors: vk::DescriptorPool,
    linear: vk::Sampler,
    nearest: vk::Sampler,
    arena: Option<Buffer>,
    textures: Vec<Vec<Option<Texture>>>,
    targets: Vec<Texture>,
    inputs: input::Inputs,
    conversion: Option<video::Converter>,
    inflight: Option<crate::media::native::Frame>,
    pipelines: HashMap<u64, Compiled<Pipeline>>,
}
impl Drop for Device {
    fn drop(&mut self) {
        let d = &self.context;
        unsafe {
            let _ = d.device_wait_idle();
            self.pipelines.clear();
            self.inflight = None;
            self.conversion = None;
            self.targets.clear();
            self.textures.clear();
            d.destroy_descriptor_pool(self.descriptors, None);
            d.destroy_sampler(self.linear, None);
            d.destroy_sampler(self.nearest, None);
            d.destroy_fence(self.fence, None);
            d.destroy_command_pool(self.pool, None);
            d.destroy_render_pass(self.target, None);
            d.destroy_render_pass(self.wide, None);
        }
    }
}
impl Device {
    pub fn new() -> Result<Self> {
        Self::from_context(Context::new()?)
    }
    pub fn for_media(media: crate::media::hardware::VideoDevice) -> Result<Self> {
        Self::from_context(Context::for_media(media)?)
    }
    pub(crate) fn prepare_nv12(&mut self, frame: &crate::media::native::Frame) -> Result<()> {
        self.conversion = Some(video::Converter::new(self, frame)?);
        Ok(())
    }
    fn from_context(d: Rc<Context>) -> Result<Self> {
        let vertex = Module::new(d.clone(), &spirv("fullscreen.vert", VERTEX)?)?;
        let mut dev = Self {
            context: d.clone(),
            vertex,
            target: pipeline::render_pass(&d, false)?,
            wide: vk::RenderPass::null(),
            pool: vk::CommandPool::null(),
            cmd: vk::CommandBuffer::null(),
            fence: vk::Fence::null(),
            descriptors: vk::DescriptorPool::null(),
            linear: vk::Sampler::null(),
            nearest: vk::Sampler::null(),
            arena: None,
            textures: vec![],
            targets: vec![],
            inputs: Default::default(),
            conversion: None,
            inflight: None,
            pipelines: HashMap::new(),
        };
        unsafe {
            dev.wide = pipeline::render_pass(&d, true)?;
            let pool = vk::CommandPoolCreateInfo::default()
                .queue_family_index(d.family)
                .flags(vk::CommandPoolCreateFlags::TRANSIENT);
            dev.pool = d
                .create_command_pool(&pool, None)
                .context("creating command pool")?;
            let info = vk::CommandBufferAllocateInfo::default()
                .command_pool(dev.pool)
                .level(vk::CommandBufferLevel::PRIMARY)
                .command_buffer_count(1);
            dev.cmd = d
                .allocate_command_buffers(&info)
                .context("allocating command buffer")?[0];
            dev.fence = d
                .create_fence(&vk::FenceCreateInfo::default(), None)
                .context("creating command fence")?;
            let mut sizes = [Kind::Uniform, Kind::Sampled, Kind::Image, Kind::Storage]
                .map(|kind| {
                    vk::DescriptorPoolSize::default()
                        .ty(descriptor(kind))
                        .descriptor_count(8192)
                })
                .to_vec();
            sizes.push(
                vk::DescriptorPoolSize::default()
                    .ty(vk::DescriptorType::SAMPLER)
                    .descriptor_count(8192),
            );
            let pool = vk::DescriptorPoolCreateInfo::default()
                .max_sets(4096)
                .pool_sizes(&sizes);
            dev.descriptors = d
                .create_descriptor_pool(&pool, None)
                .context("creating descriptor pool")?;
            let sampler = |filter| {
                let edge = vk::SamplerAddressMode::CLAMP_TO_EDGE;
                let info = vk::SamplerCreateInfo::default()
                    .min_filter(filter)
                    .mag_filter(filter)
                    .address_mode_u(edge)
                    .address_mode_v(edge)
                    .address_mode_w(edge);
                d.create_sampler(&info, None)
                    .context("creating Vulkan sampler")
            };
            dev.linear = sampler(vk::Filter::LINEAR)?;
            dev.nearest = sampler(vk::Filter::NEAREST)?;
        }
        Ok(dev)
    }
    pub(super) fn program_count(&self) -> usize {
        self.pipelines.len()
    }
    fn setup(&mut self, jobs: &[Job], readback: bool) -> Result<Vec<Offsets>> {
        let d = &self.context;
        unsafe {
            d.reset_command_pool(self.pool, vk::CommandPoolResetFlags::empty())
                .context("resetting commands")?;
            d.reset_descriptor_pool(self.descriptors, vk::DescriptorPoolResetFlags::empty())
                .context("resetting descriptors")?;
        }
        // The previous submission has completed and the command and
        // descriptor pools have been reset. Retired pipelines can be freed.
        self.pipelines.retain(|_, compiled| compiled.live());
        let mut offsets = vec![];
        let mut size = 0;
        for (index, job) in jobs.iter().enumerate() {
            let handle = Offsets::new(
                job,
                d,
                size,
                readback && index + 1 == jobs.len(),
                self.textures.get(index).map_or(&[], Vec::as_slice),
            )?;
            size = handle.size;
            offsets.push(handle);
        }
        if self.arena.as_ref().is_none_or(|a| a.capacity < size) {
            self.arena = Some(Buffer::new(d.clone(), size.max(1).next_multiple_of(65536))?);
        }
        self.textures.resize_with(jobs.len(), Vec::new);
        self.targets.truncate(jobs.len());
        for (index, job) in jobs.iter().enumerate() {
            offsets[index].upload(job, self.arena.as_mut().unwrap());
            let textures = &mut self.textures[index];
            textures.resize_with(job.planes.len(), || None);
            for (surface, plane) in textures.iter_mut().zip(&job.planes) {
                if plane.video.is_some() {
                    *surface = None;
                    continue;
                }
                if let Some(previous) = plane.input {
                    if previous >= index {
                        return Err("Invalid forward reference to GPU pass".into());
                    }
                    *surface = None;
                    continue;
                }
                if plane.format == Format::Buffer {
                    *surface = None;
                    continue;
                }
                if surface
                    .as_ref()
                    .is_none_or(|t| t.spec != (plane.w, plane.h, plane.format, false))
                {
                    *surface = Some(Texture::new(
                        d.clone(),
                        plane.w,
                        plane.h,
                        plane.format,
                        None,
                    )?)
                }
            }
            let (format, pass_type) = if job
                .passes
                .first()
                .is_some_and(|p| p.shader.name == "layercake://temporal/accumulate.frag")
            {
                (Format::Half, self.wide)
            } else {
                (Format::Bgra, self.target)
            };
            if self
                .targets
                .get(index)
                .is_none_or(|t| t.spec != (job.w, job.h, format, true))
            {
                let target = Texture::new(d.clone(), job.w, job.h, format, Some(pass_type))?;
                if index == self.targets.len() {
                    self.targets.push(target)
                } else {
                    self.targets[index] = target
                }
            }
            for pass in &job.passes {
                if let std::collections::hash_map::Entry::Vacant(slot) =
                    self.pipelines.entry(pass.shader.id)
                {
                    let pipeline = Pipeline::new(d.clone(), &pass.shader, &self.vertex, pass_type)?;
                    slot.insert(Compiled::new(&pass.shader, pipeline));
                }
            }
        }
        Ok(offsets)
    }
    fn descriptors(
        &self,
        index: usize,
        job: &Job,
        n: usize,
        offsets: &Offsets,
    ) -> Result<vk::DescriptorSet> {
        let d = &self.context;
        let pass = &job.passes[n];
        let pipeline = &self.pipelines[&pass.shader.id].object;
        let layouts = [pipeline.set];
        let info = vk::DescriptorSetAllocateInfo::default()
            .descriptor_pool(self.descriptors)
            .set_layouts(&layouts);
        let set = unsafe {
            d.allocate_descriptor_sets(&info)
                .context("allocating descriptor set")?[0]
        };
        for (&binding, &kind) in &pass.shader.layout.bindings {
            let write = vk::WriteDescriptorSet::default()
                .dst_set(set)
                .dst_binding(binding)
                .descriptor_type(descriptor(kind));
            match kind {
                Kind::Uniform | Kind::Storage => {
                    let (at, size) = if kind == Kind::Uniform {
                        (offsets.uniforms[n], pass.uniform.len())
                    } else {
                        let slot = pass.bindings[&binding];
                        (offsets.planes[slot], job.planes[slot].bytes())
                    };
                    let buffers = [vk::DescriptorBufferInfo::default()
                        .buffer(self.arena.as_ref().unwrap().buffer)
                        .offset(at as u64)
                        .range(size as u64)];
                    unsafe { d.update_descriptor_sets(&[write.buffer_info(&buffers)], &[]) }
                }
                _ => {
                    let slot = pass.bindings[&binding];
                    let view = if let Some(i) = job.planes[slot].input {
                        self.targets[i].view
                    } else if job.planes[slot].video.is_some() {
                        self.inputs.view(index, slot)
                    } else {
                        self.textures[index][slot].as_ref().unwrap().view
                    };
                    let color = job.planes[slot].format == Format::Bgra;
                    let layout = if color {
                        Layout::SHADER_READ_ONLY_OPTIMAL
                    } else {
                        Layout::GENERAL
                    };
                    let sampler = if kind == Kind::Image {
                        vk::Sampler::null()
                    } else if color {
                        self.linear
                    } else {
                        self.nearest
                    };
                    let images = [vk::DescriptorImageInfo::default()
                        .sampler(sampler)
                        .image_view(view)
                        .image_layout(layout)];
                    if kind == Kind::Sampled {
                        unsafe {
                            d.update_descriptor_sets(
                                &[write
                                    .dst_binding(binding + compiler::SAMPLERS)
                                    .descriptor_type(vk::DescriptorType::SAMPLER)
                                    .image_info(&images)],
                                &[],
                            )
                        }
                    }
                    unsafe { d.update_descriptor_sets(&[write.image_info(&images)], &[]) }
                }
            }
        }
        Ok(set)
    }
    fn upload(&self, index: usize, offsets: &Offsets) {
        let d = &self.context;
        let buffer = self.arena.as_ref().unwrap().buffer;
        let cmd = self.cmd;
        let mut barriers = vec![];
        let mut ready = vec![];
        for (i, texture) in self.textures[index].iter().enumerate() {
            if offsets.planes[i] == usize::MAX {
                continue;
            }
            let Some(t) = texture else { continue };
            let color = t.spec.2 == Format::Bgra;
            let barrier = vk::ImageMemoryBarrier::default()
                .image(t.image)
                .subresource_range(COLOR)
                .src_queue_family_index(vk::QUEUE_FAMILY_IGNORED)
                .dst_queue_family_index(vk::QUEUE_FAMILY_IGNORED);
            barriers.push(
                barrier
                    .old_layout(Layout::UNDEFINED)
                    .new_layout(if color {
                        Layout::TRANSFER_DST_OPTIMAL
                    } else {
                        Layout::GENERAL
                    })
                    .dst_access_mask(if color {
                        Access::TRANSFER_WRITE
                    } else {
                        Access::SHADER_WRITE | Access::SHADER_READ
                    }),
            );
            if color {
                ready.push(
                    barrier
                        .old_layout(Layout::TRANSFER_DST_OPTIMAL)
                        .new_layout(Layout::SHADER_READ_ONLY_OPTIMAL)
                        .src_access_mask(Access::TRANSFER_WRITE)
                        .dst_access_mask(Access::SHADER_READ),
                );
            }
        }
        unsafe {
            d.cmd_pipeline_barrier(
                cmd,
                Stage::TOP_OF_PIPE,
                Stage::TRANSFER | Stage::COMPUTE_SHADER,
                vk::DependencyFlags::empty(),
                &[],
                &[],
                &barriers,
            );
            for (slot, texture) in self.textures[index].iter().enumerate() {
                if let Some(t) = texture
                    && t.spec.2 == Format::Bgra
                    && offsets.planes[slot] != usize::MAX
                {
                    d.cmd_copy_buffer_to_image(
                        cmd,
                        buffer,
                        t.image,
                        Layout::TRANSFER_DST_OPTIMAL,
                        &[t.transfer(offsets.planes[slot])],
                    );
                }
            }
            d.cmd_pipeline_barrier(
                cmd,
                Stage::TRANSFER,
                Stage::COMPUTE_SHADER | Stage::FRAGMENT_SHADER,
                vk::DependencyFlags::empty(),
                &[],
                &[],
                &ready,
            );
        }
    }
    fn record(&self, index: usize, job: &Job, offsets: &Offsets) -> Result<()> {
        let d = &self.context;
        let cmd = self.cmd;
        let output = &self.targets[index];
        self.upload(index, offsets);
        let mut painting = false;
        for (n, pass) in job.passes.iter().enumerate() {
            let set = self.descriptors(index, job, n, offsets)?;
            let program = &self.pipelines[&pass.shader.id].object;
            if pass.shader.compute {
                if painting {
                    return Err(
                        "A compute pass cannot follow a graphics pass in the same target".into(),
                    );
                }
                let point = vk::PipelineBindPoint::COMPUTE;
                unsafe {
                    d.cmd_bind_pipeline(cmd, point, program.pipeline);
                    d.cmd_bind_descriptor_sets(cmd, point, program.layout, 0, &[set], &[]);
                    d.cmd_dispatch(cmd, pass.groups[0], pass.groups[1], 1);
                    let barrier = vk::MemoryBarrier::default()
                        .src_access_mask(Access::SHADER_WRITE)
                        .dst_access_mask(Access::SHADER_READ | Access::SHADER_WRITE);
                    d.cmd_pipeline_barrier(
                        cmd,
                        Stage::COMPUTE_SHADER,
                        Stage::COMPUTE_SHADER | Stage::FRAGMENT_SHADER,
                        vk::DependencyFlags::empty(),
                        &[barrier],
                        &[],
                        &[],
                    );
                }
            } else {
                let point = vk::PipelineBindPoint::GRAPHICS;
                let area = vk::Rect2D::default().extent(vk::Extent2D {
                    width: job.w,
                    height: job.h,
                });
                let viewport = vk::Viewport::default()
                    .width(job.w as f32)
                    .height(job.h as f32)
                    .max_depth(1.);
                let clear = [vk::ClearValue {
                    color: vk::ClearColorValue {
                        float32: [0., 0., 0., if job.opaque { 1. } else { 0. }],
                    },
                }];
                let draw = vk::RenderPassBeginInfo::default()
                    .render_pass(if output.spec.2 == Format::Half {
                        self.wide
                    } else {
                        self.target
                    })
                    .framebuffer(output.framebuffer)
                    .render_area(area)
                    .clear_values(&clear);
                unsafe {
                    if !painting {
                        d.cmd_begin_render_pass(cmd, &draw, vk::SubpassContents::INLINE);
                        d.cmd_set_viewport(cmd, 0, &[viewport]);
                        painting = true;
                    }
                    let scissor = pass
                        .scissor
                        .map_or(area, |[x, y, width, height]| vk::Rect2D {
                            offset: vk::Offset2D {
                                x: x as i32,
                                y: y as i32,
                            },
                            extent: vk::Extent2D { width, height },
                        });
                    d.cmd_set_scissor(cmd, 0, &[scissor]);
                    d.cmd_bind_pipeline(cmd, point, program.pipeline);
                    d.cmd_bind_descriptor_sets(cmd, point, program.layout, 0, &[set], &[]);
                    d.cmd_draw(cmd, 3, 1, 0, 0);
                }
            }
        }
        if !painting {
            return Err("Missing Vulkan draw pass".into());
        }
        unsafe { d.cmd_end_render_pass(cmd) }
        Ok(())
    }
    fn begin(&mut self, jobs: &[Job], readback: bool) -> Result<(usize, Vec<input::AccessGuard>)> {
        if jobs.is_empty() {
            return Err("Missing Vulkan targets".into());
        }
        if self.inflight.is_some() {
            self.wait()?;
            self.inflight = None;
        }
        if self.context.media.is_none()
            && jobs
                .iter()
                .any(|j| j.planes.iter().any(|p| p.video.is_some()))
        {
            // A standalone still render only needs a Vulkan Video context
            // once the first visible hardware video layer reaches the device.
            *self = Self::for_media(crate::media::hardware::VideoDevice::new(true)?)?;
        }
        self.inputs.prepare(&self.context, jobs)?;
        let offsets = self.setup(jobs, readback)?;
        let begin = vk::CommandBufferBeginInfo::default()
            .flags(vk::CommandBufferUsageFlags::ONE_TIME_SUBMIT);
        unsafe {
            self.context
                .begin_command_buffer(self.cmd, &begin)
                .context("recording commands")?
        }
        let locks = self.inputs.acquire(&self.context, self.cmd)?;
        for (index, (job, offset)) in jobs.iter().zip(&offsets).enumerate() {
            self.record(index, job, offset)?
        }
        for (job, textures) in jobs.iter().zip(&mut self.textures) {
            for (plane, texture) in job.planes.iter().zip(textures) {
                if let (Some(src), Some(texture)) = (&plane.pixels, texture) {
                    texture.contents = src.identity()
                }
            }
        }
        Ok((offsets.last().unwrap().output, locks))
    }
    fn finish(&self) -> Result<()> {
        let d = &self.context;
        unsafe {
            d.end_command_buffer(self.cmd)
                .context("ending command buffer")?;
            d.reset_fences(&[self.fence])
                .context("resetting command fence")
        }
    }
    fn wait(&self) -> Result<()> {
        unsafe {
            self.context
                .wait_for_fences(&[self.fence], true, u64::MAX)
                .context("waiting for Vulkan commands")
        }
    }
    fn record_pixels(&mut self, jobs: &[Job]) -> Result<usize> {
        let (at, locks) = self.begin(jobs, true)?;
        let d = &self.context;
        let cmd = self.cmd;
        let buffer = self.arena.as_ref().unwrap().buffer;
        let output = self.targets.last().unwrap();
        unsafe {
            let image = vk::ImageMemoryBarrier::default()
                .image(output.image)
                .subresource_range(COLOR)
                .src_queue_family_index(vk::QUEUE_FAMILY_IGNORED)
                .dst_queue_family_index(vk::QUEUE_FAMILY_IGNORED)
                .old_layout(Layout::SHADER_READ_ONLY_OPTIMAL)
                .new_layout(Layout::TRANSFER_SRC_OPTIMAL)
                .src_access_mask(Access::COLOR_ATTACHMENT_WRITE)
                .dst_access_mask(Access::TRANSFER_READ);
            d.cmd_pipeline_barrier(
                cmd,
                Stage::COLOR_ATTACHMENT_OUTPUT,
                Stage::TRANSFER,
                vk::DependencyFlags::empty(),
                &[],
                &[],
                &[image],
            );
            d.cmd_copy_image_to_buffer(
                cmd,
                output.image,
                Layout::TRANSFER_SRC_OPTIMAL,
                buffer,
                &[output.transfer(at)],
            );
            let barrier = vk::MemoryBarrier::default()
                .src_access_mask(Access::TRANSFER_WRITE)
                .dst_access_mask(Access::HOST_READ);
            d.cmd_pipeline_barrier(
                cmd,
                Stage::TRANSFER,
                Stage::HOST,
                vk::DependencyFlags::empty(),
                &[barrier],
                &[],
                &[],
            );
        }
        self.finish()?;
        self.submit_frames(locks, None)?;
        Ok(at)
    }
    fn collect_pixels(&self, at: usize) -> Result<Raster> {
        self.wait()?;
        let output = self
            .targets
            .last()
            .ok_or("Missing Vulkan readback target")?;
        let mut result = Raster::new(output.spec.0, output.spec.1);
        self.arena.as_ref().unwrap().read(at, result.bytes_mut());
        Ok(result)
    }
    fn pixels(&mut self, jobs: &[Job]) -> Result<Raster> {
        let at = self.record_pixels(jobs)?;
        self.collect_pixels(at)
    }
    pub(super) fn render(&mut self, job: &Job) -> Result<Raster> {
        self.pixels(std::slice::from_ref(job))
    }
    pub fn render_batch(&mut self, batch: &Batch) -> Result<Raster> {
        self.pixels(&batch.jobs)
    }
}

/// Every slot owns all command-local state (pool, descriptors, uploads,
/// attachments, staging allocation and fence). They share one logical device
/// and queue. A slot cannot be recycled before its fence signals.
pub(super) struct Readbacks {
    context: Rc<Context>,
    idle: Vec<Device>,
    pending: std::collections::VecDeque<(Device, usize)>,
}
impl Readbacks {
    pub(super) fn new() -> Result<Self> {
        Ok(Self {
            context: Context::new()?,
            idle: vec![],
            pending: Default::default(),
        })
    }
    pub(super) fn submit(&mut self, batch: &Batch) -> Result<()> {
        let mut slot = match self.idle.pop() {
            Some(slot) => slot,
            None => Device::from_context(self.context.clone())?,
        };
        let at = slot.record_pixels(&batch.jobs)?;
        self.pending.push_back((slot, at));
        Ok(())
    }
    pub(super) fn read(&mut self) -> Result<Raster> {
        let (slot, at) = self
            .pending
            .pop_front()
            .ok_or("Missing Vulkan submission")?;
        let pixels = slot.collect_pixels(at)?;
        self.idle.push(slot);
        Ok(pixels)
    }
}
