//! Owned reference to a Vulkan media device. Decode, rendering and encode
//! keep their own references to the same logical device and queue locks.
use super::{
    av::*,
    input::check,
    native::{Codec, Result},
};
use std::ptr;

#[cfg(av_vulkan_queue_flags)]
mod queues;

pub(crate) struct VideoDevice(*mut AVBufferRef);
impl VideoDevice {
    pub fn new(for_filter: bool) -> Result<Self> {
        let mut device = Self(ptr::null_mut());
        // SAFETY: A fresh device has no externally visible state. If setup
        // fails Drop releases the reference and any partially created handles.
        unsafe {
            check(
                av_hwdevice_ctx_create(
                    &mut device.0,
                    AV_HWDEVICE_TYPE_VULKAN,
                    ptr::null(),
                    ptr::null_mut(),
                    0,
                ),
                "Creating Vulkan video device",
            )?;
        }
        if for_filter {
            #[cfg(av_vulkan_queue_flags)]
            queues::external_sync(&mut device.0)?;
        }
        Ok(device)
    }
    pub fn context(&self) -> *mut AVHWDeviceContext {
        unsafe { (*self.0).data.cast() }
    }
    pub(super) fn attach(&self, codec: &mut Codec) -> Result<()> {
        // SAFETY: Called before opening the codec. Acquire a new reference
        // before dropping a previous configuration, including on a retry.
        unsafe {
            let reference = av_buffer_ref(self.0);
            if reference.is_null() {
                return Err("Cannot retain the Vulkan video device".into());
            }
            av_buffer_unref(&mut codec.hw_device_ctx);
            codec.hw_device_ctx = reference;
        }
        Ok(())
    }
}
impl Drop for VideoDevice {
    fn drop(&mut self) {
        unsafe { av_buffer_unref(&mut self.0) }
    }
}
