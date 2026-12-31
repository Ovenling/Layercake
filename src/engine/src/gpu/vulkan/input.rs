//! Import decoded RGBA images as sampled textures. A frame can appear in
//! multiple layers or shutter samples. It needs only one layout transition
//! and one wait/signal pair per queue submission.
use super::*;
use crate::media::{
    av::{AV_PIX_FMT_RGBA, AV_PIX_FMT_VULKAN, AVHWFramesContext, AVVkFrame, AVVulkanFramesContext},
    native::Frame,
    video::DeviceCache,
};
use vk::Handle;

struct Sample {
    context: Rc<Context>,
    view: vk::ImageView,
    frame: Rc<Frame>,
}
impl Drop for Sample {
    fn drop(&mut self) {
        // The device waits on the submission fence before retiring views.
        unsafe {
            self.context.destroy_image_view(self.view, None);
        }
    }
}

#[derive(Default)]
pub(super) struct Inputs {
    cache: DeviceCache,
    samples: Vec<Sample>,
    slots: HashMap<(usize, usize), usize>,
    decoded: usize,
    reused: usize,
}

impl Inputs {
    pub fn prepare(&mut self, d: &Rc<Context>, jobs: &[Job]) -> Result<()> {
        self.slots.clear();
        self.samples.clear();
        self.decoded = 0;
        self.reused = 0;
        for (index, job) in jobs.iter().enumerate() {
            for (slot, plane) in job.planes.iter().enumerate() {
                let Some(request) = &plane.video else {
                    continue;
                };
                let media = d
                    .media
                    .as_ref()
                    .ok_or("A hardware decoder needs a shared Vulkan device")?;
                let (frame, hit) = self.cache.load(request, media)?;
                if hit {
                    self.reused += 1
                } else {
                    self.decoded += 1
                }
                if frame.format != AV_PIX_FMT_VULKAN
                    || frame.data[0].is_null()
                    || frame.hw_frames_ctx.is_null()
                {
                    return Err("Vulkan decoding did not return a hardware frame".into());
                }
                let source = if let Some(n) = self
                    .samples
                    .iter()
                    .position(|s| s.frame.data[0] == frame.data[0])
                {
                    n
                } else {
                    // The frame reference holds its immutable image and device
                    // for longer than the view. Mutable sync state is read only
                    // under its frame lock below.
                    let view = unsafe {
                        let pool = &*(*frame.hw_frames_ctx).data.cast::<AVHWFramesContext>();
                        let config = &*pool.hwctx.cast::<AVVulkanFramesContext>();
                        let data = &*frame.data[0].cast::<AVVkFrame>();
                        if pool.device_ctx != media.context()
                            || pool.sw_format != AV_PIX_FMT_RGBA
                            || config.format[0] != vk::Format::R8G8B8A8_UNORM.as_raw() as u32
                            || config.usage & vk::ImageUsageFlags::SAMPLED.as_raw() == 0
                            || data.img[0].is_null()
                            || !data.img[1].is_null()
                            || data.sem[0].is_null()
                        {
                            return Err("Incompatible Vulkan video texture".into());
                        }
                        let info = vk::ImageViewCreateInfo::default()
                            .image(vk::Image::from_raw(data.img[0] as u64))
                            .view_type(vk::ImageViewType::TYPE_2D)
                            .format(vk::Format::R8G8B8A8_UNORM)
                            .subresource_range(COLOR);
                        d.create_image_view(&info, None)
                            .context("creating decoded frame view")?
                    };
                    let n = self.samples.len();
                    self.samples.push(Sample {
                        context: d.clone(),
                        view,
                        frame,
                    });
                    n
                };
                self.slots.insert((index, slot), source);
            }
        }
        Ok(())
    }

    pub fn view(&self, job: usize, slot: usize) -> vk::ImageView {
        self.samples[self.slots[&(job, slot)]].view
    }

    pub fn acquire(&self, d: &Context, cmd: vk::CommandBuffer) -> Result<Vec<AccessGuard>> {
        let mut locks = Vec::with_capacity(self.samples.len());
        for sample in &self.samples {
            let lock = AccessGuard::new(sample.frame.clone())?;
            let frame = lock.frame();
            if frame.queue_family[0] != vk::QUEUE_FAMILY_IGNORED
                && frame.queue_family[0] != d.family
            {
                return Err("Decoded texture requires an exclusive queue transfer".into());
            }
            // SAFETY: The AVVkFrame's timeline is waited on during submit.
            // The guard spans recording through queue submission.
            unsafe {
                let barrier = vk::ImageMemoryBarrier::default()
                    .image(vk::Image::from_raw(frame.img[0] as u64))
                    .subresource_range(COLOR)
                    .src_queue_family_index(vk::QUEUE_FAMILY_IGNORED)
                    .dst_queue_family_index(vk::QUEUE_FAMILY_IGNORED)
                    .old_layout(Layout::from_raw(frame.layout[0] as i32))
                    .new_layout(Layout::SHADER_READ_ONLY_OPTIMAL)
                    .dst_access_mask(Access::SHADER_READ);
                d.cmd_pipeline_barrier(
                    cmd,
                    Stage::ALL_COMMANDS,
                    Stage::FRAGMENT_SHADER,
                    vk::DependencyFlags::empty(),
                    &[],
                    &[],
                    &[barrier],
                );
            }
            locks.push(lock);
        }
        Ok(locks)
    }
}

pub(super) struct AccessGuard {
    _owner: Rc<Frame>,
    pool: *mut AVHWFramesContext,
    data: *mut AVVkFrame,
}
impl AccessGuard {
    fn new(owner: Rc<Frame>) -> Result<Self> {
        // SAFETY: prepare checked the frame type, backing pool and data. The
        // reference remains live until the lock has been released by Drop.
        unsafe {
            let pool = (*owner.hw_frames_ctx).data.cast::<AVHWFramesContext>();
            let config = &*(*pool).hwctx.cast::<AVVulkanFramesContext>();
            let data = owner.data[0].cast::<AVVkFrame>();
            let (Some(lock), Some(_)) = (config.lock_frame, config.unlock_frame) else {
                return Err("Vulkan decoder did not supply frame locks".into());
            };
            lock(pool, data);
            Ok(Self {
                _owner: owner,
                pool,
                data,
            })
        }
    }

    fn frame(&self) -> &AVVkFrame {
        unsafe { &*self.data }
    }

    fn commit(&mut self, value: u64) {
        // SAFETY: One guard per distinct input frame. Only its owner can
        // modify these fields until unlock, after a successful submission.
        unsafe {
            let frame = &mut *self.data;
            frame.layout[0] = Layout::SHADER_READ_ONLY_OPTIMAL.as_raw() as u32;
            frame.access[0] = Access::SHADER_READ.as_raw() as _;
            frame.sem_value[0] = value;
        }
    }
}
impl Drop for AccessGuard {
    fn drop(&mut self) {
        unsafe {
            let config = &*(*self.pool).hwctx.cast::<AVVulkanFramesContext>();
            if let Some(unlock) = config.unlock_frame {
                unlock(self.pool, self.data)
            }
        }
    }
}

impl Device {
    pub(crate) fn video_stats(&self, profile: &mut Json) {
        if self.inputs.decoded + self.inputs.reused == 0 {
            return;
        }
        for (key, delta) in [
            ("gpuDecodedVideoFrames", self.inputs.decoded),
            ("gpuVideoFrameCacheHits", self.inputs.reused),
            ("gpuVideoTextures", self.inputs.samples.len()),
        ] {
            profile[key] = (profile[key].as_u64().unwrap_or_default() + delta as u64).into();
        }
    }

    pub(super) fn submit_frames(
        &self,
        mut frames: Vec<AccessGuard>,
        dest: Option<&mut AVVkFrame>,
    ) -> Result<()> {
        let commands = [self.cmd];
        let submit = vk::SubmitInfo::default().command_buffers(&commands);
        if frames.is_empty() && dest.is_none() {
            return self.context.submit(&[submit], self.fence);
        }
        let count = frames.len() + usize::from(dest.is_some());
        let mut sem = Vec::with_capacity(count);
        let mut wait = Vec::with_capacity(count);
        let mut signal = Vec::with_capacity(count);
        for frame in frames.iter().map(AccessGuard::frame).chain(dest.as_deref()) {
            sem.push(vk::Semaphore::from_raw(frame.sem[0] as u64));
            wait.push(frame.sem_value[0]);
            signal.push(
                frame.sem_value[0]
                    .checked_add(1)
                    .ok_or("Timeline semaphore exhausted")?,
            );
        }
        let stages = vec![Stage::ALL_COMMANDS; count];
        let mut timeline = vk::TimelineSemaphoreSubmitInfo::default()
            .wait_semaphore_values(&wait)
            .signal_semaphore_values(&signal);
        let submit = submit
            .push_next(&mut timeline)
            .wait_semaphores(&sem)
            .wait_dst_stage_mask(&stages)
            .signal_semaphores(&sem);
        self.context.submit(&[submit], self.fence)?;
        for (lock, &value) in frames.iter_mut().zip(&signal) {
            lock.commit(value)
        }
        if let Some(frame) = dest {
            frame.layout[0] = Layout::TRANSFER_DST_OPTIMAL.as_raw() as u32;
            frame.access[0] = Access::TRANSFER_WRITE.as_raw() as _;
            frame.sem_value[0] = signal[frames.len()];
        }
        Ok(())
    }
}
