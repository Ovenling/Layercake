//! A worker owns one headless device and one graphics/compute queue.
use super::*;
use std::ops::Deref;
use std::rc::Rc;

struct Instance {
    instance: ash::Instance,
    _entry: ash::Entry,
    owned: bool,
}
impl Drop for Instance {
    fn drop(&mut self) {
        if self.owned {
            unsafe { self.instance.destroy_instance(None) }
        }
    }
}
impl Instance {
    fn new() -> Result<Self> {
        unsafe {
            let entry = ash::Entry::load().map_err(|e| format!("Cannot load Vulkan: {e}"))?;
            let app = vk::ApplicationInfo::default()
                .application_name(c"Layercake")
                .engine_name(c"Layercake")
                .api_version(vk::API_VERSION_1_1);
            let info = vk::InstanceCreateInfo::default().application_info(&app);
            let instance = entry
                .create_instance(&info, None)
                .context("creating Vulkan instance")?;
            Ok(Self {
                instance,
                _entry: entry,
                owned: true,
            })
        }
    }
}
pub(super) struct Context {
    _instance: Instance,
    device: ash::Device,
    memory: vk::PhysicalDeviceMemoryProperties,
    pub limits: vk::PhysicalDeviceLimits,
    pub queue: vk::Queue,
    pub family: u32,
    pub media: Option<crate::media::hardware::VideoDevice>,
}
impl Deref for Context {
    type Target = ash::Device;
    fn deref(&self) -> &Self::Target {
        &self.device
    }
}
impl Drop for Context {
    fn drop(&mut self) {
        unsafe {
            if self.media.is_none() {
                self.device.destroy_device(None)
            }
        }
    }
}
impl Context {
    pub fn new() -> Result<Rc<Self>> {
        let runtime = Instance::new()?;
        let instance = &runtime.instance;
        unsafe {
            let adapters = instance
                .enumerate_physical_devices()
                .context("enumerating Vulkan adapters")?;
            let mut candidates = Vec::new();
            for physical in adapters {
                let props = instance.get_physical_device_properties(physical);
                if props.api_version < vk::API_VERSION_1_1 {
                    continue;
                }
                let families = instance.get_physical_device_queue_family_properties(physical);
                let flags = vk::QueueFlags::GRAPHICS | vk::QueueFlags::COMPUTE;
                let Some(i) = families
                    .iter()
                    .position(|f| f.queue_count > 0 && f.queue_flags.contains(flags))
                else {
                    continue;
                };
                let preference = match props.device_type {
                    vk::PhysicalDeviceType::DISCRETE_GPU => 0,
                    vk::PhysicalDeviceType::INTEGRATED_GPU => 1,
                    vk::PhysicalDeviceType::VIRTUAL_GPU => 2,
                    _ => 3,
                };
                candidates.push((preference, physical, i as u32, props.limits))
            }
            candidates.sort_by_key(|a| a.0);
            for (_, physical, family, limits) in candidates {
                let features = instance.get_physical_device_features(physical);
                let enabled = vk::PhysicalDeviceFeatures::default()
                    .shader_storage_image_extended_formats(
                        features.shader_storage_image_extended_formats != 0,
                    )
                    .shader_float64(features.shader_float64 != 0)
                    .shader_int64(features.shader_int64 != 0);
                let queues = [vk::DeviceQueueCreateInfo::default()
                    .queue_family_index(family)
                    .queue_priorities(&[1.])];
                let info = vk::DeviceCreateInfo::default()
                    .queue_create_infos(&queues)
                    .enabled_features(&enabled);
                let Ok(device) = instance.create_device(physical, &info, None) else {
                    continue;
                };
                let memory = instance.get_physical_device_memory_properties(physical);
                let queue = device.get_device_queue(family, 0);
                return Ok(Rc::new(Self {
                    _instance: runtime,
                    device,
                    memory,
                    queue,
                    family,
                    limits,
                    media: None,
                }));
            }
        }
        Err("No Vulkan 1.1 device with a graphics and compute queue was found.".into())
    }
    pub fn allocate(
        &self,
        req: vk::MemoryRequirements,
        flags: vk::MemoryPropertyFlags,
    ) -> Result<vk::DeviceMemory> {
        let types = &self.memory.memory_types[..self.memory.memory_type_count as usize];
        let index = types
            .iter()
            .enumerate()
            .filter(|(i, t)| {
                req.memory_type_bits & (1 << i) != 0 && t.property_flags.contains(flags)
            })
            .max_by_key(|(_, t)| {
                t.property_flags
                    .contains(vk::MemoryPropertyFlags::HOST_CACHED)
            })
            .map(|(i, _)| i)
            .ok_or("No suitable Vulkan memory type")?;
        let info = vk::MemoryAllocateInfo::default()
            .allocation_size(req.size)
            .memory_type_index(index as u32);
        unsafe {
            self.allocate_memory(&info, None)
                .context("allocating Vulkan memory")
        }
    }
}

impl Context {
    /// Borrow the media device's Vulkan handles, retaining its reference-counted
    /// device until the last render allocation has been freed. Driver queues
    /// created with flags must be retrieved with exactly those flags.
    pub fn for_media(media: crate::media::hardware::VideoDevice) -> Result<Rc<Self>> {
        use crate::media::av::AVVulkanDeviceContext;
        use vk::Handle;
        unsafe {
            let av = &*media.context();
            let context = &*av.hwctx.cast::<AVVulkanDeviceContext>();
            let entry = ash::Entry::load().map_err(|e| format!("Cannot load Vulkan: {e}"))?;
            let instance = ash::Instance::load(
                entry.static_fn(),
                vk::Instance::from_raw(context.inst as u64),
            );
            let physical = vk::PhysicalDevice::from_raw(context.phys_dev as u64);
            let device = ash::Device::load(
                instance.fp_v1_0(),
                vk::Device::from_raw(context.act_dev as u64),
            );
            let memory = instance.get_physical_device_memory_properties(physical);
            let limits = instance.get_physical_device_properties(physical).limits;
            let families = instance.get_physical_device_queue_family_properties(physical);
            let required = vk::QueueFlags::GRAPHICS | vk::QueueFlags::COMPUTE;
            let family = context
                .qf
                .iter()
                .take(context.nb_qf as usize)
                .find_map(|f| {
                    let info = families.get(f.idx as usize)?;
                    (f.num > 0 && info.queue_flags.contains(required)).then_some(f.idx as u32)
                })
                .ok_or("The Vulkan video device has no graphics queue")?;
            #[cfg(av_vulkan_queue_flags)]
            let flags = vk::DeviceQueueCreateFlags::from_raw(context.queue_flags);
            #[cfg(not(av_vulkan_queue_flags))]
            let flags = vk::DeviceQueueCreateFlags::empty();
            let info = vk::DeviceQueueInfo2::default()
                .queue_family_index(family)
                .queue_index(0)
                .flags(flags);
            let queue = device.get_device_queue2(&info);
            if queue == vk::Queue::null() {
                return Err("Cannot access Vulkan video graphics queue".into());
            }
            Ok(Rc::new(Self {
                _instance: Instance {
                    instance,
                    _entry: entry,
                    owned: false,
                },
                device,
                queue,
                family,
                memory,
                limits,
                media: Some(media),
            }))
        }
    }
    pub fn submit(&self, info: &[vk::SubmitInfo<'_>], fence: vk::Fence) -> Result<()> {
        use crate::media::av::AVVulkanDeviceContext;
        unsafe {
            let Some(media) = &self.media else {
                return self
                    .queue_submit(self.queue, info, fence)
                    .context("submitting graphics commands");
            };
            let device = media.context();
            let context = &*(*device).hwctx.cast::<AVVulkanDeviceContext>();
            if let (Some(lock), Some(unlock)) = (context.lock_queue, context.unlock_queue) {
                lock(device, self.family, 0);
                let rc = self.queue_submit(self.queue, info, fence);
                unlock(device, self.family, 0);
                rc.context("submitting video graphics commands")
            } else {
                self.queue_submit(self.queue, info, fence)
                    .context("submitting synchronized video commands")
            }
        }
    }
}
