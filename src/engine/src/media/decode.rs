//! In-process FFmpeg demux, seek and decode. The same packet loop drives
//! software video, Vulkan video, audio extraction and animated PNGs.
use super::{
    av::*,
    input::{Input, check},
    native::{AGAIN, Codec, EOF, Frame, Packet, Result},
};
use std::{path::Path, ptr};

pub(super) struct Stream {
    pub index: i32,
    pub width: i32,
    pub height: i32,
    pub channels: i32,
    pub packets: bool,
    pub preferred: bool,
    pub cover: bool,
}
impl Stream {
    fn score(&self, video: bool) -> i64 {
        if self.cover {
            return 1;
        }
        let size = if video {
            i64::from(self.width) * i64::from(self.height)
        } else {
            i64::from(self.channels)
        };
        size + 100_000_000 * i64::from(self.packets) + 5_000_000 * i64::from(self.preferred)
    }
}
pub(super) fn select(streams: &[Stream], video: bool) -> i32 {
    // Keep the first equal-scoring track, matching automatic input mapping.
    let (mut index, mut best) = (-1, 0);
    for stream in streams {
        let score = stream.score(video);
        if score > best {
            index = stream.index;
            best = score
        }
    }
    index
}

pub(super) fn transform(rotation: f64, x: i32, y: i32, z: i32) -> (String, bool) {
    if !rotation.is_finite() {
        return (String::new(), false);
    }
    let angle = (-(rotation.round() as i64 % 360)).rem_euclid(360);
    let filters = match angle {
        90 if y > 0 => "transpose=cclock_flip",
        90 => "transpose=clock",
        270 if y < 0 => "transpose=clock_flip",
        270 => "transpose=cclock",
        180 if x < 0 && z < 0 => "hflip,vflip",
        180 if x < 0 => "hflip",
        0 | 180 if z < 0 => "vflip",
        0 | 180 => "",
        _ => return (format!("rotate={angle}*PI/180"), false),
    };
    (filters.to_owned(), matches!(angle, 90 | 270))
}

pub(super) struct Decoder {
    pub input: Input,
    codec: Codec,
    packet: Packet,
    pub frame: Frame,
    index: i32,
    draining: bool,
    hardware: bool,
}
unsafe extern "C" fn hardware_format(
    _: *mut AVCodecContext,
    mut formats: *const AVPixelFormat,
) -> AVPixelFormat {
    // FFmpeg supplies a list terminated with AV_PIX_FMT_NONE.
    unsafe {
        while *formats != AV_PIX_FMT_NONE {
            if *formats == AV_PIX_FMT_VULKAN {
                return *formats;
            }
            formats = formats.add(1);
        }
    }
    AV_PIX_FMT_NONE
}
impl Decoder {
    pub fn open(path: &Path, kind: AVMediaType, hardware: bool) -> Result<Self> {
        let device = hardware
            .then(|| super::hardware::VideoDevice::new(false))
            .transpose()?;
        Self::on_device(path, kind, device.as_ref())
    }

    pub fn on_device(
        path: &Path,
        kind: AVMediaType,
        device: Option<&super::hardware::VideoDevice>,
    ) -> Result<Self> {
        let input = Input::open(path)?;
        let stream = input.stream(kind).ok_or(if kind == AVMEDIA_TYPE_AUDIO {
            "No audio stream"
        } else {
            "File has no video track"
        })?;
        if kind == AVMEDIA_TYPE_VIDEO
            && stream.disposition & AV_DISPOSITION_ATTACHED_PIC as i32 != 0
        {
            return Err("File has no video track".into());
        }
        let index = stream.index;
        Self::open_stream(input, index, device)
    }

    pub fn open_stream(
        input: Input,
        index: i32,
        device: Option<&super::hardware::VideoDevice>,
    ) -> Result<Self> {
        let hardware = device.is_some();
        let stream = input
            .streams()
            .nth(index as usize)
            .ok_or("Unknown stream index")?;
        let kind = unsafe { (*stream.codecpar).codec_type };
        let mut codec;
        unsafe {
            let implementation = avcodec_find_decoder((*stream.codecpar).codec_id);
            if implementation.is_null() {
                return Err("Cannot locate decoder for media".into());
            }
            codec = Codec::new(implementation)?;
            check(
                avcodec_parameters_to_context(codec.0, stream.codecpar),
                "Cannot read codec parameters",
            )?;
            codec.pkt_timebase = stream.time_base;
            codec.thread_count = if kind == AVMEDIA_TYPE_VIDEO && !hardware {
                2
            } else {
                1
            };
            if let Some(device) = device {
                device.attach(&mut codec)?;
                codec.get_format = Some(hardware_format);
                codec.extra_hw_frames = 4;
            }
            check(
                avcodec_open2(codec.0, implementation, ptr::null_mut()),
                "Cannot open decoder",
            )?;
        }
        Ok(Self {
            input,
            codec,
            packet: Packet::new()?,
            frame: Frame::new()?,
            index,
            draining: false,
            hardware,
        })
    }
    pub fn stream(&self) -> &AVStream {
        // The stream index is selected from this demuxer in open().
        unsafe { &**(*self.input.format).streams.add(self.index as usize) }
    }
    pub fn next(&mut self) -> Result<bool> {
        self.input.renew();
        unsafe {
            loop {
                let status = avcodec_receive_frame(self.codec.0, self.frame.0);
                if status >= 0 {
                    if self.hardware && self.frame.format != AV_PIX_FMT_VULKAN {
                        return Err(
                            "The requested Vulkan decoder is unavailable for this source".into(),
                        );
                    }
                    return Ok(true);
                }
                if status == EOF {
                    return Ok(false);
                }
                if status != AGAIN || self.draining {
                    check(status, "Cannot decode frame")?
                }
                loop {
                    av_packet_unref(self.packet.0);
                    let status = av_read_frame(self.input.format, self.packet.0);
                    if status == EOF {
                        self.draining = true;
                        break;
                    }
                    check(status, "Cannot read media packet")?;
                    if self.packet.stream_index == self.index {
                        break;
                    }
                }
                let packet = if self.draining {
                    ptr::null()
                } else {
                    self.packet.0.cast_const()
                };
                let rc = avcodec_send_packet(self.codec.0, packet);
                if rc == EOF && self.draining {
                    return Ok(false);
                }
                check(rc, "Cannot send packet to decoder")?;
            }
        }
    }
    pub fn seek(&mut self, target: i64) -> Result<()> {
        self.input.renew();
        unsafe {
            check(
                av_seek_frame(
                    self.input.format,
                    self.index,
                    target,
                    AVSEEK_FLAG_BACKWARD as i32,
                ),
                "Cannot seek media",
            )?;
            avcodec_flush_buffers(self.codec.0);
        }
        self.frame.reset();
        self.draining = false;
        Ok(())
    }
    pub fn transfer(&self) -> Result<Frame> {
        let copy = Frame::new()?;
        unsafe {
            if self.frame.format == AV_PIX_FMT_VULKAN {
                check(
                    av_hwframe_transfer_data(copy.0, self.frame.0, 0),
                    "Cannot download decoded frame",
                )?;
                check(
                    av_frame_copy_props(copy.0, self.frame.0),
                    "Cannot copy frame metadata",
                )?;
            } else {
                check(
                    av_frame_ref(copy.0, self.frame.0),
                    "Cannot retain decoded frame",
                )?
            }
        }
        Ok(copy)
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn tracks_and_display_matrices() {
        let mut tracks = [
            Stream {
                index: 2,
                width: 4000,
                height: 4000,
                channels: 0,
                packets: true,
                preferred: true,
                cover: true,
            },
            Stream {
                index: 3,
                width: 800,
                height: 600,
                channels: 0,
                packets: true,
                preferred: false,
                cover: false,
            },
            Stream {
                index: 4,
                width: 800,
                height: 600,
                channels: 0,
                packets: true,
                preferred: false,
                cover: false,
            },
        ];
        assert_eq!(select(&tracks, true), 3);
        tracks[2].preferred = true;
        assert_eq!(select(&tracks, true), 4);
        assert_eq!(
            transform(-90., 0, 1, 0),
            ("transpose=cclock_flip".into(), true)
        );
        assert_eq!(transform(180., -1, 0, -1), ("hflip,vflip".into(), false));
        assert_eq!(transform(f64::NAN, 0, 0, 0), (String::new(), false));
    }
}
