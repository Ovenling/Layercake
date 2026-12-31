//! Reusable optimal-tiling textures and one host-coherent transfer arena.
use super::*;
use std::rc::Rc;

pub(super) struct Buffer {
    device: Rc<Context>,
    pub buffer: vk::Buffer,
    memory: vk::DeviceMemory,
    address: *mut u8,
    pub capacity: usize,
}
impl Drop for Buffer {
    fn drop(&mut self) {
        unsafe {
            if !self.address.is_null() {
                self.device.unmap_memory(self.memory)
            }
            self.device.destroy_buffer(self.buffer, None);
            self.device.free_memory(self.memory, None);
        }
    }
}
impl Buffer {
    pub fn new(device: Rc<Context>, capacity: usize) -> Result<Self> {
        use vk::BufferUsageFlags as Usage;
        let usage = Usage::TRANSFER_SRC
            | Usage::TRANSFER_DST
            | Usage::UNIFORM_BUFFER
            | Usage::STORAGE_BUFFER;
        let description = vk::BufferCreateInfo::default()
            .size(capacity as u64)
            .usage(usage);
        unsafe {
            let buffer = device
                .create_buffer(&description, None)
                .context("creating a transfer buffer")?;
            let mut resource = Self {
                device,
                buffer,
                memory: vk::DeviceMemory::null(),
                address: std::ptr::null_mut(),
                capacity,
            };
            let d = &resource.device;
            let flags =
                vk::MemoryPropertyFlags::HOST_VISIBLE | vk::MemoryPropertyFlags::HOST_COHERENT;
            resource.memory = d.allocate(d.get_buffer_memory_requirements(buffer), flags)?;
            d.bind_buffer_memory(buffer, resource.memory, 0)
                .context("binding transfer memory")?;
            resource.address = d
                .map_memory(
                    resource.memory,
                    0,
                    capacity as u64,
                    vk::MemoryMapFlags::empty(),
                )
                .context("mapping transfer memory")?
                .cast();
            Ok(resource)
        }
    }
    pub fn put(&mut self, offset: usize, data: &[u8]) {
        assert!(offset + data.len() <= self.capacity);
        unsafe {
            std::ptr::copy_nonoverlapping(data.as_ptr(), self.address.add(offset), data.len())
        }
    }
    pub fn read(&self, offset: usize, out: &mut [u8]) {
        assert!(offset + out.len() <= self.capacity);
        // Called only after waiting on the fence for the corresponding copy.
        unsafe {
            std::ptr::copy_nonoverlapping(self.address.add(offset), out.as_mut_ptr(), out.len())
        }
    }
}
fn pixel_format(format: Format) -> vk::Format {
    match format {
        Format::Bgra => vk::Format::B8G8R8A8_UNORM,
        Format::Half => vk::Format::R16G16B16A16_SFLOAT,
        Format::Float => vk::Format::R32G32B32A32_SFLOAT,
        Format::Uint => vk::Format::R32G32B32A32_UINT,
        Format::Head => vk::Format::R32_UINT,
        Format::Buffer => unreachable!(),
    }
}
pub(super) const COLOR: vk::ImageSubresourceRange = vk::ImageSubresourceRange {
    aspect_mask: vk::ImageAspectFlags::COLOR,
    base_mip_level: 0,
    level_count: 1,
    base_array_layer: 0,
    layer_count: 1,
};
pub(super) struct Texture {
    device: Rc<Context>,
    pub image: vk::Image,
    pub view: vk::ImageView,
    pub framebuffer: vk::Framebuffer,
    memory: vk::DeviceMemory,
    pub spec: (u32, u32, Format, bool),
    pub contents: std::sync::Weak<Vec<u32>>,
}
impl Drop for Texture {
    fn drop(&mut self) {
        unsafe {
            self.device.destroy_framebuffer(self.framebuffer, None);
            self.device.destroy_image_view(self.view, None);
            self.device.destroy_image(self.image, None);
            self.device.free_memory(self.memory, None)
        }
    }
}
impl Texture {
    pub fn new(
        device: Rc<Context>,
        w: u32,
        h: u32,
        format: Format,
        target: Option<vk::RenderPass>,
    ) -> Result<Self> {
        use vk::ImageUsageFlags as Usage;
        if w > device.limits.max_image_dimension2_d || h > device.limits.max_image_dimension2_d {
            return Err(format!("Vulkan texture {w}x{h} exceeds device limit"));
        }
        let usage = if target.is_some() {
            Usage::COLOR_ATTACHMENT | Usage::TRANSFER_SRC | Usage::SAMPLED
        } else if format == Format::Bgra {
            Usage::SAMPLED | Usage::TRANSFER_DST
        } else {
            Usage::SAMPLED | Usage::STORAGE
        };
        let info = vk::ImageCreateInfo::default()
            .image_type(vk::ImageType::TYPE_2D)
            .format(pixel_format(format))
            .extent(vk::Extent3D {
                width: w,
                height: h,
                depth: 1,
            })
            .mip_levels(1)
            .array_layers(1)
            .samples(vk::SampleCountFlags::TYPE_1)
            .tiling(vk::ImageTiling::OPTIMAL)
            .usage(usage);
        unsafe {
            let image = device
                .create_image(&info, None)
                .context("creating Vulkan image")?;
            let mut resource = Self {
                device,
                image,
                view: vk::ImageView::null(),
                framebuffer: vk::Framebuffer::null(),
                memory: vk::DeviceMemory::null(),
                spec: (w, h, format, target.is_some()),
                contents: Default::default(),
            };
            let d = &resource.device;
            resource.memory = d.allocate(
                d.get_image_memory_requirements(image),
                vk::MemoryPropertyFlags::DEVICE_LOCAL,
            )?;
            d.bind_image_memory(image, resource.memory, 0)
                .context("binding image memory")?;
            let view = vk::ImageViewCreateInfo::default()
                .image(image)
                .view_type(vk::ImageViewType::TYPE_2D)
                .format(pixel_format(format))
                .subresource_range(COLOR);
            resource.view = d
                .create_image_view(&view, None)
                .context("creating Vulkan image view")?;
            if let Some(pass) = target {
                let attachments = [resource.view];
                let fb = vk::FramebufferCreateInfo::default()
                    .render_pass(pass)
                    .attachments(&attachments)
                    .width(w)
                    .height(h)
                    .layers(1);
                resource.framebuffer = d
                    .create_framebuffer(&fb, None)
                    .context("creating Vulkan framebuffer")?;
            }
            Ok(resource)
        }
    }
    pub fn transfer(&self, offset: usize) -> vk::BufferImageCopy {
        vk::BufferImageCopy::default()
            .buffer_offset(offset as u64)
            .image_subresource(
                vk::ImageSubresourceLayers::default()
                    .aspect_mask(vk::ImageAspectFlags::COLOR)
                    .layer_count(1),
            )
            .image_extent(vk::Extent3D {
                width: self.spec.0,
                height: self.spec.1,
                depth: 1,
            })
    }
}

/// All slices are disjoint. Each binding uses the device-reported alignment,
/// including storage buffers used by multiple compute dispatches.
pub(super) struct Offsets {
    pub planes: Vec<usize>,
    pub uniforms: Vec<usize>,
    pub output: usize,
    pub size: usize,
}
impl Offsets {
    pub fn new(
        job: &Job,
        device: &Context,
        mut size: usize,
        readback: bool,
        textures: &[Option<Texture>],
    ) -> Result<Self> {
        let limit = &device.limits;
        let mut reserve = |bytes: usize, alignment: u64| {
            let at = size.next_multiple_of(alignment.max(4) as usize);
            size = at + bytes;
            at
        };
        let mut planes = vec![];
        for (i, plane) in job.planes.iter().enumerate() {
            // Reuse an immutable GPU copy while the same pixel allocation is
            // alive. A copy-on-write edit invalidates the weak reference.
            let current = plane.pixels.as_ref().is_some_and(|p| {
                textures.get(i).and_then(Option::as_ref).is_some_and(|t| {
                    t.contents.ptr_eq(&p.identity()) && t.spec == (p.w, p.h, Format::Bgra, false)
                })
            });
            planes.push(if current {
                usize::MAX
            } else if plane.format == Format::Buffer {
                if plane.bytes() > limit.max_storage_buffer_range as usize {
                    return Err("Storage buffer exceeds Vulkan limits".into());
                }
                reserve(plane.bytes(), limit.min_storage_buffer_offset_alignment)
            } else if plane.pixels.is_some() {
                reserve(plane.bytes(), limit.optimal_buffer_copy_offset_alignment)
            } else {
                0
            })
        }
        let mut uniforms = vec![];
        for pass in &job.passes {
            if pass.uniform.len() > limit.max_uniform_buffer_range as usize {
                return Err("Shader uniform block exceeds Vulkan limits".into());
            }
            uniforms.push(reserve(
                pass.uniform.len(),
                limit.min_uniform_buffer_offset_alignment,
            ))
        }
        let output = if readback {
            reserve(
                job.w as usize * job.h as usize * 4,
                limit.optimal_buffer_copy_offset_alignment,
            )
        } else {
            0
        };
        Ok(Self {
            planes,
            uniforms,
            output,
            size,
        })
    }
    pub fn upload(&self, job: &Job, buffer: &mut Buffer) {
        for (&at, plane) in self.planes.iter().zip(&job.planes) {
            if at == usize::MAX {
                continue;
            }
            if let Some(src) = &plane.pixels {
                buffer.put(at, src.bytes())
            } else if !plane.buffer.is_empty() {
                buffer.put(at, bytemuck::cast_slice(&plane.buffer))
            }
        }
        for (&at, pass) in self.uniforms.iter().zip(&job.passes) {
            if !pass.uniform.is_empty() {
                buffer.put(at, &pass.uniform)
            }
        }
    }
}
