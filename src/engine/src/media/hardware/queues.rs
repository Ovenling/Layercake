//! Older libplacebo ABIs cannot import queues created with flags. If FFmpeg
//! chose internally synchronized queues, create ordinary queues on the same
//! physical device for the filter. The regular compute path needs no retry.
use super::*;
use ash::vk::{self, Handle};
use std::{
    collections::BTreeMap,
    ffi::{CStr, c_char},
};

struct Owner {
    device: ash::Device,
    _loader: ash::Entry,
    source: *mut AVBufferRef,
    extensions: Vec<*const c_char>,
}

unsafe extern "C" fn release(context: *mut AVHWDeviceContext) {
    // SAFETY: AVHWDeviceContext calls free exactly once after releasing its
    // children. Keep the source instance, features and allocation callbacks
    // alive until its last child device is destroyed.
    unsafe {
        let mut owner = Box::from_raw((*context).user_opaque.cast::<Owner>());
        let vk = &*(*context).hwctx.cast::<AVVulkanDeviceContext>();
        owner
            .device
            .destroy_device(vk.alloc.cast::<vk::AllocationCallbacks>().as_ref());
        av_buffer_unref(&mut owner.source);
    }
}

pub(super) fn external_sync(reference: &mut *mut AVBufferRef) -> Result<()> {
    const INTERNAL_QUEUES: u32 = 0x04; // VK_DEVICE_QUEUE_CREATE_INTERNALLY_SYNCHRONIZED_BIT_KHR
    // SAFETY: Before codec opening this function owns the sole reference to
    // the source device. FFmpeg owns the pointer arrays and feature chain.
    // Every pointer reused below is backed by the retained source reference.
    unsafe {
        let origin = *reference;
        let context = &*(*origin).data.cast::<AVHWDeviceContext>();
        let src = &*context.hwctx.cast::<AVVulkanDeviceContext>();
        if src.queue_flags == 0 {
            return Ok(());
        }
        if src.queue_flags != INTERNAL_QUEUES {
            return Err("Unsupported Vulkan queue flags for the conversion filter".into());
        }
        let loader = ash::Entry::load().map_err(|e| e.to_string())?;
        let inst = ash::Instance::load(loader.static_fn(), vk::Instance::from_raw(src.inst as u64));
        let physical = vk::PhysicalDevice::from_raw(src.phys_dev as u64);
        let mut counts = BTreeMap::<u32, usize>::new();
        for q in src.qf.iter().take(src.nb_qf as usize) {
            if q.idx >= 0 && q.num > 0 {
                let n = counts.entry(q.idx as u32).or_default();
                *n = (*n).max(q.num as usize);
            }
        }
        let max = counts.values().max().ok_or("Missing Vulkan queues")?;
        let priorities = vec![1.; *max];
        let queues = counts
            .into_iter()
            .map(|(index, count)| {
                vk::DeviceQueueCreateInfo::default()
                    .queue_family_index(index)
                    .queue_priorities(&priorities[..count])
            })
            .collect::<Vec<_>>();
        let names = std::slice::from_raw_parts(
            src.enabled_dev_extensions,
            src.nb_enabled_dev_extensions as usize,
        );
        // Preserve every enabled feature for device creation, but tell the
        // media libraries to acquire the ordinary external queue locks.
        let extensions = names
            .iter()
            .copied()
            .filter(|&name| CStr::from_ptr(name) != c"VK_KHR_internally_synchronized_queues")
            .collect();
        let mut info = vk::DeviceCreateInfo::default()
            .queue_create_infos(&queues)
            .enabled_extension_names(names);
        info.p_next = ptr::addr_of!(src.device_features).cast();
        let device = inst
            .create_device(
                physical,
                &info,
                src.alloc.cast::<vk::AllocationCallbacks>().as_ref(),
            )
            .map_err(|e| format!("Cannot create externally synchronized Vulkan queues: {e:?}"))?;
        let replacement = av_hwdevice_ctx_alloc(AV_HWDEVICE_TYPE_VULKAN);
        if replacement.is_null() {
            device.destroy_device(src.alloc.cast::<vk::AllocationCallbacks>().as_ref());
            return Err("Cannot allocate a compatible filter device".into());
        }
        let mut owner = Box::new(Owner {
            device,
            _loader: loader,
            source: origin,
            extensions,
        });
        let context = &mut *(*replacement).data.cast::<AVHWDeviceContext>();
        let target = &mut *context.hwctx.cast::<AVVulkanDeviceContext>();
        target.alloc = src.alloc;
        target.get_proc_addr = src.get_proc_addr;
        target.inst = src.inst;
        target.phys_dev = src.phys_dev;
        target.act_dev = owner.device.handle().as_raw() as _;
        target.device_features = src.device_features;
        target.enabled_inst_extensions = src.enabled_inst_extensions;
        target.nb_enabled_inst_extensions = src.nb_enabled_inst_extensions;
        target.enabled_dev_extensions = owner.extensions.as_mut_ptr();
        target.nb_enabled_dev_extensions = owner.extensions.len() as i32;
        target.qf = src.qf;
        target.nb_qf = src.nb_qf;
        context.user_opaque = Box::into_raw(owner).cast();
        context.free = Some(release);
        *reference = replacement;
        check(
            av_hwdevice_ctx_init(replacement),
            "Initializing externally synchronized Vulkan queues",
        )?;
        let initialized = &*(*(*replacement).data.cast::<AVHWDeviceContext>())
            .hwctx
            .cast::<AVVulkanDeviceContext>();
        if initialized.lock_queue.is_none() || initialized.unlock_queue.is_none() {
            return Err("The conversion device requires externally synchronized queues".into());
        }
    }
    Ok(())
}
