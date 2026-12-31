//! Audio, video and animated GIF output, directly through the codec libraries.
mod crop;
mod gif;
mod mux;
mod video;
mod vulkan;
use super::{
    av::*,
    input::check,
    mix::Mix,
    native::{AGAIN, Codec, EOF, Filters, Frame, Packet, Result},
};
use crate::{
    export::{self, Codec as Kind, Request},
    paint::Raster,
};
use mux::Mux;
use serde_json::json;
use std::{collections::BTreeMap, ffi::CString, path::Path, ptr, time::Instant};
use vulkan::Direct;

fn stage(name: &str, percent: i32) {
    if std::env::var_os("LAYERCAKE_EXPORT_PROGRESS").is_some() {
        println!(
            "LAYERCAKE_EXPORT_STAGE {}",
            json!({"stage":name,"percent":percent})
        )
    }
}
fn implementation(name: &str) -> Result<*const AVCodec> {
    let key = CString::new(name).map_err(|_| "Invalid encoder name")?;
    let codec = unsafe { avcodec_find_encoder_by_name(key.as_ptr()) };
    if codec.is_null() {
        return Err(format!("{name} is not installed"));
    }
    Ok(codec)
}
pub(crate) fn audio(path: &Path, mix: Mix) -> Result<()> {
    let (name, bitrate) = export::audio_format(path)?;
    let mut mux = Mux::new(path)?;
    mux.sound(mix, name, bitrate)?;
    mux.begin()?;
    mux.finish()
}
#[derive(Default)]
struct Timings {
    conversion: f64,
    send: f64,
    receive: f64,
    write: f64,
    count: i64,
}
fn elapsed(start: Instant) -> f64 {
    start.elapsed().as_secs_f64() * 1000.
}
struct Encoder {
    codec: Codec,
    packet: Packet,
    crop: Option<crop::Crop>,
    durations: BTreeMap<i64, i64>,
    mux: Mux,
    timings: Timings,
}
impl Encoder {
    fn send(&mut self, frame: Option<&Frame>) -> Result<()> {
        let t = Instant::now();
        if let Some(f) = frame {
            self.durations.insert(f.pts, f.duration);
            self.timings.count += 1;
        }
        unsafe {
            check(
                avcodec_send_frame(
                    self.codec.0,
                    frame.map_or(ptr::null(), |f| f.0.cast_const()),
                ),
                "Encoding video frame",
            )?
        }
        self.timings.send += elapsed(t);
        loop {
            let t = Instant::now();
            let rc = unsafe { avcodec_receive_packet(self.codec.0, self.packet.0) };
            self.timings.receive += elapsed(t);
            if matches!(rc, EOF | AGAIN) {
                break;
            }
            check(rc, "Receiving video packet")?;
            let t = Instant::now();
            if let Some(crop) = &self.crop {
                crop.apply(&mut self.packet)?;
            }
            self.packet.duration = self
                .durations
                .remove(&self.packet.pts)
                .ok_or("Encoder returned an unexpected packet timestamp.")?;
            self.mux
                .video_packet(&mut self.packet, self.codec.time_base)?;
            self.timings.write += elapsed(t)
        }
        Ok(())
    }
}

enum Frames {
    Video(video::Frames),
    Gif(gif::Frames),
    Vulkan(Box<Direct>),
}
pub(crate) struct Movie {
    output: Encoder,
    size: (u32, u32),
    frames: Frames,
    name: String,
    profile: bool,
    start: Instant,
    next: i64,
}
impl Movie {
    pub fn new(path: &Path, r: &Request, w: u32, h: u32, mix: Option<Mix>) -> Result<Self> {
        unsafe { av_log_set_level(AV_LOG_ERROR as i32) }
        let mut mux = Mux::new(path)?;
        let video::Opened {
            codec,
            name,
            direct,
        } = video::open(r, w, h, mux.global_header())?;
        let crop = crop::Crop::new(&codec, w, h)?;
        mux.video(&codec, r, crop.as_ref())?;
        if let Some(mix) = mix {
            let audio = match r.codec {
                Kind::Vp9 => "libopus",
                Kind::ProRes => "pcm_s24le",
                _ => "aac",
            };
            mux.sound(mix, audio, 0)?;
        }
        let frames = if let Some(direct) = direct {
            Frames::Vulkan(direct)
        } else if r.codec == Kind::Gif {
            Frames::Gif(gif::Frames::new(&codec)?)
        } else {
            Frames::Video(video::Frames::new(&codec, r.transparent, w, h)?)
        };
        mux.begin()?;
        let output = Encoder {
            codec,
            packet: Packet::new()?,
            crop,
            durations: BTreeMap::new(),
            timings: Timings::default(),
            mux,
        };
        Ok(Self {
            output,
            size: (w, h),
            frames,
            name,
            profile: r.profile,
            start: Instant::now(),
            next: 0,
        })
    }
    pub fn write(&mut self, image: &Raster, pts: i64, duration: i64) -> Result<()> {
        if pts != self.next || duration <= 0 {
            return Err("Video frames must be contiguous and ordered.".into());
        }
        if (image.w, image.h) != self.size {
            return Err("Video dimensions changed during export.".into());
        }
        match &mut self.frames {
            Frames::Video(v) => v.write(&mut self.output, image, pts, duration)?,
            Frames::Gif(g) => g.store(image, pts, duration)?,
            Frames::Vulkan(v) => {
                let batch = v.programs.copy(image.clone())?;
                return self.submit(&batch, pts, duration, false);
            }
        }
        self.next += duration;
        Ok(())
    }
    pub fn video_stats(&self, profile: &mut serde_json::Value) {
        if let Frames::Vulkan(direct) = &self.frames {
            direct.device.video_stats(profile)
        }
    }
    pub fn direct(&self) -> bool {
        matches!(self.frames, Frames::Vulkan(_))
    }
    pub fn submit(
        &mut self,
        batch: &crate::gpu::Batch,
        pts: i64,
        duration: i64,
        cfr: bool,
    ) -> Result<()> {
        let Frames::Vulkan(v) = &mut self.frames else {
            return Err("This encoder requires CPU frames".into());
        };
        if pts != self.next || duration <= 0 {
            return Err("Video frames must be contiguous and ordered.".into());
        }
        v.submit(&mut self.output, batch, pts, duration, cfr)?;
        self.next += duration;
        Ok(())
    }
    pub fn finish(mut self) -> Result<()> {
        let converted = match &mut self.frames {
            Frames::Vulkan(v) => {
                v.flush(&mut self.output)?;
                v.converted
            }
            _ => 0,
        };
        if let Frames::Gif(g) = self.frames {
            g.encode(&mut self.output)?
        }
        self.output.send(None)?;
        if !self.output.durations.is_empty() {
            return Err("The encoder did not emit every requested frame.".into());
        }
        let t = Instant::now();
        self.output.mux.finish()?;
        let metrics = self.output.timings;
        let mode = if matches!(
            self.name.as_str(),
            "libopenh264" | "libkvazaar" | "prores_ks" | "libvpx-vp9" | "gif"
        ) {
            "software"
        } else {
            "hardware"
        };
        if self.profile {
            let stats = json!({"encoder":self.name,"encodedFrames":metrics.count,"conversionHostMs":metrics.conversion,
                "encoderSendHostMs":metrics.send,"encoderReceiveHostMs":metrics.receive,"packetMuxHostMs":metrics.write,
                "finalizeHostMs":elapsed(t)});
            eprintln!("layercake-encoder-profile {stats}")
        }
        println!(
            "Encoded {} frames with {} ({mode}) in {:.2} ms.",
            metrics.count,
            self.name,
            elapsed(self.start)
        );
        if converted > 0 {
            println!(
                "Encoder frame path: gpu-resident; GPU conversions={converted}; CPU conversions=0"
            )
        } else {
            println!(
                "Encoder frame path: cpu-images; GPU conversions=0; CPU conversions={}",
                metrics.count
            )
        }
        Ok(())
    }
}
