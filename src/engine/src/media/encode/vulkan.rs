//! Device-local video delivery. Choose the conversion path before opening
//! the codec so every submitted frame belongs to its declared NV12 pool.
use super::*;
use crate::gpu::{Batch, Programs, vulkan::Device};

use crate::media::hardware::VideoDevice;

struct Pool(*mut AVBufferRef);

impl Drop for Pool {
    fn drop(&mut self) {
        unsafe { av_buffer_unref(&mut self.0) }
    }
}

impl Pool {
    fn new(codec: &Codec, format: AVPixelFormat) -> Result<Self> {
        // SAFETY: The codec owns a valid device reference. Initialization
        // takes its own reference and Pool handles every partially built state.
        unsafe {
            let pool = Self(av_hwframe_ctx_alloc(codec.hw_device_ctx));
            if pool.0.is_null() {
                return Err("Cannot allocate Vulkan frame pool".into());
            }
            let ctx = &mut *(*pool.0).data.cast::<AVHWFramesContext>();
            ctx.format = AV_PIX_FMT_VULKAN;
            ctx.sw_format = format;
            ctx.width = codec.width;
            ctx.height = codec.height;
            check(
                av_hwframe_ctx_init(pool.0),
                "Initializing Vulkan frame pool",
            )?;
            Ok(pool)
        }
    }

    fn frame(&self) -> Result<Frame> {
        let frame = Frame::new()?;
        unsafe {
            check(
                av_hwframe_get_buffer(self.0, frame.0, 0),
                "Acquiring Vulkan video frame",
            )?
        }
        Ok(frame)
    }
}

struct Span {
    pts: i64,
    duration: i64,
    cfr: bool,
}
impl Span {
    fn write(self, frame: &mut Frame, output: &mut Encoder) -> Result<()> {
        frame.duration = if self.cfr { 1 } else { self.duration };
        for i in 0..if self.cfr { self.duration } else { 1 } {
            frame.pts = self.pts + i;
            output.send(Some(frame))?;
        }
        Ok(())
    }
}

pub(super) struct Direct {
    pub(super) device: Device,
    pool: Pool,
    filter: Option<Filters>,
    pending: std::collections::VecDeque<Span>,
    pub programs: Programs,
    pub converted: i64,
}

impl Direct {
    fn device(codec: &mut Codec, filter: bool) -> Result<Device> {
        let device = VideoDevice::new(filter)?;
        device.attach(codec)?;
        Device::for_media(device)
    }

    pub fn new(codec: &mut Codec, profile: bool, decode: bool) -> Result<Self> {
        codec.pix_fmt = AV_PIX_FMT_VULKAN;
        codec.level = 52;
        codec.bit_rate = 20_000_000;
        let use_filter = std::env::var_os("LAYERCAKE_DISABLE_GPU_NV12").is_some();
        let mut device = Self::device(codec, decode || use_filter)?;
        if profile || std::env::var_os("LAYERCAKE_PROFILE_VULKAN_DEVICE").is_some() {
            eprintln!("layercake-vulkan-device ffmpeg");
        }
        let trace = profile || std::env::var_os("LAYERCAKE_PROFILE_GPU_NV12").is_some();
        let compute = if !use_filter {
            Pool::new(codec, AV_PIX_FMT_NV12)
                .and_then(|pool| {
                    device.prepare_nv12(&pool.frame()?)?;
                    Ok(pool)
                })
                .map_err(|e| {
                    if trace {
                        eprintln!("NV12 compute unavailable: {e}")
                    }
                })
                .ok()
        } else {
            None
        };
        let (pool, filter) = if let Some(pool) = compute {
            codec.hw_frames_ctx = unsafe { av_buffer_ref(pool.0) };
            if codec.hw_frames_ctx.is_null() {
                return Err("Cannot retain the NV12 frame pool".into());
            }
            if trace {
                eprintln!("layercake-gpu-conversion compute")
            }
            (pool, None)
        } else {
            if !use_filter && !decode {
                // The compute setup failed before publishing a frame pool.
                // Retry with queue capabilities supported by libplacebo.
                drop(device);
                device = Self::device(codec, true)?;
            }
            let pool = Pool::new(codec, AV_PIX_FMT_RGBA)?;
            let mut frame = pool.frame()?;
            // SAFETY: The initialized hardware pool belongs to this device.
            // The blit targets a transferable RGBA8 image.
            unsafe {
                let ctx = &*(*pool.0).data.cast::<AVHWFramesContext>();
                let vk = &*ctx.hwctx.cast::<AVVulkanFramesContext>();
                if vk.format[0] != ash::vk::Format::R8G8B8A8_UNORM.as_raw() as u32
                    || vk.usage & ash::vk::ImageUsageFlags::TRANSFER_DST.as_raw() == 0
                {
                    return Err(format!(
                        "Vulkan conversion requires transferable RGBA images (format {}, usage {})",
                        vk.format[0], vk.usage
                    ));
                }
            }
            rgb(&mut frame);
            let filters = Filters::vulkan_nv12(&frame, codec)?;
            if trace {
                eprintln!("layercake-gpu-conversion libplacebo")
            }
            (pool, Some(filters))
        };
        Ok(Self {
            device,
            pool,
            filter,
            programs: Programs::default(),
            pending: Default::default(),
            converted: 0,
        })
    }

    pub(super) fn submit(
        &mut self,
        output: &mut Encoder,
        batch: &Batch,
        pts: i64,
        duration: i64,
        cfr: bool,
    ) -> Result<()> {
        let start = Instant::now();
        let mut frame = self.pool.frame()?;
        self.device.encode(batch, &mut frame)?;
        self.converted += 1;
        let span = Span { pts, duration, cfr };
        if let Some(filter) = &mut self.filter {
            rgb(&mut frame);
            frame.pts = pts;
            frame.duration = 1;
            filter.push(Some(&mut frame))?;
            self.pending.push_back(span);
            output.timings.conversion += elapsed(start);
            self.drain(output, false)
        } else {
            output.timings.conversion += elapsed(start);
            span.write(&mut frame, output)
        }
    }

    pub(super) fn flush(&mut self, output: &mut Encoder) -> Result<()> {
        if let Some(filter) = &mut self.filter {
            filter.push(None)?;
            self.drain(output, true)?;
            if !self.pending.is_empty() {
                return Err("GPU color conversion omitted input frames".into());
            }
        }
        Ok(())
    }

    // A filter may need the next timestamp before it releases the current
    // frame. Defer any CFR repetitions until after the conversion.
    fn drain(&mut self, output: &mut Encoder, flushing: bool) -> Result<()> {
        let filter = self.filter.as_mut().ok_or("Missing Vulkan filter")?;
        loop {
            let start = Instant::now();
            let status = filter.pull();
            output.timings.conversion += elapsed(start);
            if status == EOF && flushing || status == AGAIN && !flushing {
                return Ok(());
            }
            check(status, "Converting Vulkan frame to NV12")?;
            let span = self
                .pending
                .pop_front()
                .ok_or("GPU conversion returned an extra frame")?;
            let time_base = filter.output_time_base();
            let frame = &mut filter.output;
            if frame.format != AV_PIX_FMT_VULKAN || frame.hw_frames_ctx.is_null() {
                return Err("Vulkan conversion returned a software frame".into());
            }
            let pts = unsafe { av_rescale_q(frame.pts, time_base, output.codec.time_base) };
            if pts != span.pts {
                return Err(format!(
                    "Unexpected Vulkan presentation timestamp: {pts}, expected {}",
                    span.pts
                ));
            }
            span.write(frame, output)?;
        }
    }
}

fn rgb(frame: &mut Frame) {
    frame.sample_aspect_ratio = AVRational { num: 1, den: 1 };
    frame.color_range = AVCOL_RANGE_JPEG;
    frame.colorspace = AVCOL_SPC_RGB;
    frame.color_primaries = AVCOL_PRI_BT709;
    frame.color_trc = AVCOL_TRC_BT709;
}
