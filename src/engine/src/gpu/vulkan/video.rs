//! Render into a shared Vulkan device and convert nonlinear RGB to BT.709
//! NV12. Copy the two planes from a device-local buffer, because storage
//! writes to multi-planar video images are optional in Vulkan.
use super::*;
use crate::media::{
    av::{AV_PIX_FMT_VULKAN, AVHWFramesContext, AVVkFrame, AVVulkanFramesContext},
    native::Frame,
};
use vk::Handle;

pub(super) struct Converter {
    context: Rc<Context>,
    pipeline: Pipeline,
    buffer: vk::Buffer,
    memory: vk::DeviceMemory,
    width: u32,
    height: u32,
    stride: u32,
    bytes: u64,
}
impl Drop for Converter {
    fn drop(&mut self) {
        unsafe {
            self.context.destroy_buffer(self.buffer, None);
            self.context.free_memory(self.memory, None)
        }
    }
}
impl Converter {
    pub fn new(device: &Device, frame: &Frame) -> Result<Self> {
        if frame.hw_frames_ctx.is_null() || frame.format != AV_PIX_FMT_VULKAN {
            return Err("Missing Vulkan frame pool".into());
        }
        let (width, height) = (frame.width as u32, frame.height as u32);
        if width % 2 != 0 || height % 2 != 0 {
            return Err("Vulkan NV12 output requires an even width and height".into());
        }
        unsafe {
            let frames = &*(*frame.hw_frames_ctx).data.cast::<AVHWFramesContext>();
            let pool = &*frames.hwctx.cast::<AVVulkanFramesContext>();
            if pool.format[0] != vk::Format::G8_B8R8_2PLANE_420_UNORM.as_raw() as u32
                || pool.usage & vk::ImageUsageFlags::TRANSFER_DST.as_raw() == 0
            {
                return Err("Vulkan encoder requires a transferable two-plane NV12 image".into());
            }
        }
        let stride = width.next_multiple_of(4);
        let bytes = stride as u64 * height as u64 * 3 / 2;
        let d = &device.context;
        if bytes > u64::from(d.limits.max_storage_buffer_range) {
            return Err("NV12 output exceeds the device storage limit".into());
        }
        let program = Programs::default().load("layercake://render/nv12.comp")?;
        let pipeline = Pipeline::new(d.clone(), &program, &device.vertex, device.target)?;
        let info = vk::BufferCreateInfo::default()
            .size(bytes)
            .usage(vk::BufferUsageFlags::TRANSFER_SRC | vk::BufferUsageFlags::STORAGE_BUFFER);
        unsafe {
            let buffer = d
                .create_buffer(&info, None)
                .context("creating NV12 buffer")?;
            let mut converter = Self {
                context: d.clone(),
                pipeline,
                buffer,
                memory: vk::DeviceMemory::null(),
                width,
                height,
                stride,
                bytes,
            };
            converter.memory = d.allocate(
                d.get_buffer_memory_requirements(buffer),
                vk::MemoryPropertyFlags::DEVICE_LOCAL,
            )?;
            d.bind_buffer_memory(buffer, converter.memory, 0)
                .context("binding NV12 buffer")?;
            Ok(converter)
        }
    }
    fn record(&self, dev: &Device, dest: &AVVkFrame) -> Result<()> {
        let d = &self.context;
        let cmd = dev.cmd;
        let input = dev.targets.last().ok_or("Missing encoder input")?;
        if input.spec.0 != self.width || input.spec.1 != self.height {
            return Err("Vulkan output dimensions changed".into());
        }
        let layouts = [self.pipeline.set];
        let alloc = vk::DescriptorSetAllocateInfo::default()
            .descriptor_pool(dev.descriptors)
            .set_layouts(&layouts);
        unsafe {
            let set = d
                .allocate_descriptor_sets(&alloc)
                .context("allocating NV12 descriptors")?[0];
            let source = [vk::DescriptorImageInfo::default()
                .sampler(dev.nearest)
                .image_view(input.view)
                .image_layout(Layout::SHADER_READ_ONLY_OPTIMAL)];
            let store = [vk::DescriptorBufferInfo::default()
                .buffer(self.buffer)
                .range(self.bytes)];
            d.update_descriptor_sets(
                &[
                    vk::WriteDescriptorSet::default()
                        .dst_set(set)
                        .dst_binding(0)
                        .descriptor_type(vk::DescriptorType::SAMPLED_IMAGE)
                        .image_info(&source),
                    vk::WriteDescriptorSet::default()
                        .dst_set(set)
                        .dst_binding(compiler::SAMPLERS)
                        .descriptor_type(vk::DescriptorType::SAMPLER)
                        .image_info(&source),
                    vk::WriteDescriptorSet::default()
                        .dst_set(set)
                        .dst_binding(1)
                        .descriptor_type(vk::DescriptorType::STORAGE_BUFFER)
                        .buffer_info(&store),
                ],
                &[],
            );
            let image = vk::Image::from_raw(dest.img[0] as u64);
            let barrier = vk::ImageMemoryBarrier::default()
                .image(image)
                .subresource_range(COLOR)
                .src_queue_family_index(vk::QUEUE_FAMILY_IGNORED)
                .dst_queue_family_index(vk::QUEUE_FAMILY_IGNORED)
                .old_layout(Layout::from_raw(dest.layout[0] as i32))
                .new_layout(Layout::TRANSFER_DST_OPTIMAL)
                .dst_access_mask(Access::TRANSFER_WRITE);
            d.cmd_pipeline_barrier(
                cmd,
                Stage::TOP_OF_PIPE,
                Stage::TRANSFER,
                vk::DependencyFlags::empty(),
                &[],
                &[],
                &[barrier],
            );
            let point = vk::PipelineBindPoint::COMPUTE;
            d.cmd_bind_pipeline(cmd, point, self.pipeline.pipeline);
            d.cmd_bind_descriptor_sets(cmd, point, self.pipeline.layout, 0, &[set], &[]);
            d.cmd_dispatch(cmd, self.width.div_ceil(64), self.height.div_ceil(16), 1);
            let sync = vk::MemoryBarrier::default()
                .src_access_mask(Access::SHADER_WRITE)
                .dst_access_mask(Access::TRANSFER_READ);
            d.cmd_pipeline_barrier(
                cmd,
                Stage::COMPUTE_SHADER,
                Stage::TRANSFER,
                vk::DependencyFlags::empty(),
                &[sync],
                &[],
                &[],
            );
            let plane = |aspect, offset, scale| {
                vk::BufferImageCopy::default()
                    .buffer_offset(offset)
                    .buffer_row_length(self.stride / scale)
                    .image_subresource(
                        vk::ImageSubresourceLayers::default()
                            .aspect_mask(aspect)
                            .layer_count(1),
                    )
                    .image_extent(vk::Extent3D {
                        width: self.width / scale,
                        height: self.height / scale,
                        depth: 1,
                    })
            };
            let planes = [
                plane(vk::ImageAspectFlags::PLANE_0, 0, 1),
                plane(
                    vk::ImageAspectFlags::PLANE_1,
                    self.stride as u64 * self.height as u64,
                    2,
                ),
            ];
            d.cmd_copy_buffer_to_image(
                cmd,
                self.buffer,
                image,
                Layout::TRANSFER_DST_OPTIMAL,
                &planes,
            );
        }
        Ok(())
    }
}
impl Device {
    pub(crate) fn encode(&mut self, batch: &Batch, frame: &mut Frame) -> Result<()> {
        if frame.format != AV_PIX_FMT_VULKAN
            || frame.data[0].is_null()
            || frame.hw_frames_ctx.is_null()
        {
            return Err("Invalid Vulkan video frame".into());
        }
        // Retain the image until the next fence wait. The video encoder
        // can start waiting on its timeline while the CPU prepares more work.
        let retained = Frame::new()?;
        unsafe {
            if crate::media::av::av_frame_ref(retained.0, frame.0) < 0 {
                return Err("Cannot retain Vulkan target".into());
            }
        }
        let (_, locks) = self.begin(&batch.jobs, false)?;
        // A fresh video frame is exclusively held by the worker from pool
        // acquisition to submission. The timeline synchronizes recycled images
        // with previous video operations before they are modified again.
        let dest = unsafe { &mut *frame.data[0].cast::<AVVkFrame>() };
        if dest.img[0].is_null() || !dest.img[1].is_null() || dest.sem[0].is_null() {
            return Err("Incompatible Vulkan video frame".into());
        }
        if dest.queue_family[0] != vk::QUEUE_FAMILY_IGNORED
            && dest.queue_family[0] != self.context.family
        {
            return Err("The encoder did not allocate a shared Vulkan image".into());
        }
        if let Some(converter) = &self.conversion {
            converter.record(self, dest)?;
        } else {
            self.copy_video_source(dest, frame.width as u32, frame.height as u32)?;
        }
        self.finish()?;
        self.submit_frames(locks, Some(dest))?;
        self.inflight = Some(retained);
        Ok(())
    }
}

impl Device {
    /// Copy the offscreen BGRA result into a pooled image for libplacebo.
    /// Transfer and sampling are both device-local, including on a hold.
    fn copy_video_source(&self, dest: &AVVkFrame, width: u32, height: u32) -> Result<()> {
        let input = self.targets.last().ok_or("Missing video source")?;
        if input.spec.0 != width || input.spec.1 != height || input.spec.2 != Format::Bgra {
            return Err("Unexpected libplacebo source format or dimensions".into());
        }
        let image = vk::Image::from_raw(dest.img[0] as u64);
        let barrier = vk::ImageMemoryBarrier::default()
            .src_queue_family_index(vk::QUEUE_FAMILY_IGNORED)
            .dst_queue_family_index(vk::QUEUE_FAMILY_IGNORED)
            .subresource_range(COLOR);
        let before = [
            barrier
                .image(input.image)
                .old_layout(Layout::SHADER_READ_ONLY_OPTIMAL)
                .new_layout(Layout::TRANSFER_SRC_OPTIMAL)
                .src_access_mask(Access::COLOR_ATTACHMENT_WRITE)
                .dst_access_mask(Access::TRANSFER_READ),
            barrier
                .image(image)
                .old_layout(Layout::from_raw(dest.layout[0] as i32))
                .new_layout(Layout::TRANSFER_DST_OPTIMAL)
                .dst_access_mask(Access::TRANSFER_WRITE),
        ];
        let layer = vk::ImageSubresourceLayers::default()
            .aspect_mask(vk::ImageAspectFlags::COLOR)
            .layer_count(1);
        let offsets = [
            vk::Offset3D::default(),
            vk::Offset3D {
                x: width as i32,
                y: height as i32,
                z: 1,
            },
        ];
        let region = vk::ImageBlit::default()
            .src_subresource(layer)
            .dst_subresource(layer)
            .src_offsets(offsets)
            .dst_offsets(offsets);
        // SAFETY: Both images use the encoder's device. A same-size blit
        // performs BGRA-to-RGBA component mapping without a host transfer.
        // The caller synchronizes the frame timeline and retains both images.
        unsafe {
            self.context.cmd_pipeline_barrier(
                self.cmd,
                Stage::COLOR_ATTACHMENT_OUTPUT,
                Stage::TRANSFER,
                vk::DependencyFlags::empty(),
                &[],
                &[],
                &before,
            );
            self.context.cmd_blit_image(
                self.cmd,
                input.image,
                Layout::TRANSFER_SRC_OPTIMAL,
                image,
                Layout::TRANSFER_DST_OPTIMAL,
                &[region],
                vk::Filter::NEAREST,
            );
        }
        Ok(())
    }
}
