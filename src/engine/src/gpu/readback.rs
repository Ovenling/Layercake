//! A bounded queue of submitted transfers. Frame metadata travels with its
//! readback, independent of how many frames share the rendered image.
use super::*;
use std::collections::VecDeque;

enum Transfers {
    Vulkan(vulkan::Readbacks),
    Gl(Box<opengl::Readbacks>),
}
pub(crate) struct Readbacks<T> {
    transfers: Transfers,
    pending: VecDeque<T>,
    depth: usize,
    peak: usize,
    completed: u64,
}

impl<T> Readbacks<T> {
    pub(crate) fn new(backend: Backend, depth: usize) -> Result<Self> {
        let transfers = match backend {
            Backend::Vulkan => Transfers::Vulkan(vulkan::Readbacks::new()?),
            Backend::Egl | Backend::OpenGL => Transfers::Gl(Box::new(opengl::Readbacks::new()?)),
            Backend::Software => return Err("Software rendering uses no transfer queue".into()),
        };
        Ok(Self {
            transfers,
            pending: VecDeque::new(),
            depth,
            peak: 0,
            completed: 0,
        })
    }

    pub(crate) fn pending(&self) -> usize {
        self.pending.len()
    }
    pub(crate) fn peak(&self) -> usize {
        self.peak
    }
    pub(crate) fn completed(&self) -> u64 {
        self.completed
    }

    pub(crate) fn capacity_for(&self, batch: &Batch) -> usize {
        // The plan already limits final pixels. Vulkan also needs separate
        // intermediate textures and uploads for every concurrent submission.
        // Large temporal and multi-layer passes can exceed the final image
        // cost many times. Always permit one frame even when it is oversized.
        if !matches!(self.transfers, Transfers::Vulkan(_)) {
            return self.depth;
        }
        let mut bytes = 0usize;
        for job in &batch.jobs {
            bytes = bytes.saturating_add(job.w as usize * job.h as usize * 8);
            for plane in &job.planes {
                if plane.input.is_none() {
                    bytes = bytes.saturating_add(plane.bytes().saturating_mul(2));
                }
            }
        }
        self.depth.min(((512 << 20) / bytes.max(1)).max(1))
    }

    pub(crate) fn submit(&mut self, batch: &Batch, data: T) -> Result<&mut T> {
        if self.pending.len() >= self.depth {
            return Err("GPU readback queue is full".into());
        }
        match &mut self.transfers {
            Transfers::Vulkan(queue) => queue.submit(batch)?,
            Transfers::Gl(queue) => queue.submit(batch)?,
        }
        self.pending.push_back(data);
        self.peak = self.peak.max(self.pending.len());
        Ok(self.pending.back_mut().expect("just enqueued a transfer"))
    }

    pub(crate) fn read(&mut self) -> Result<(T, Raster)> {
        let data = self.pending.pop_front().ok_or("No outstanding readback")?;
        let image = match &mut self.transfers {
            Transfers::Vulkan(queue) => queue.read()?,
            Transfers::Gl(queue) => queue.read()?,
        };
        self.completed += 1;
        Ok((data, image))
    }
}
