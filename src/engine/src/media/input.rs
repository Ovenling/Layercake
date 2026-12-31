//! FFmpeg demux input and stream metadata. Access to the AVStream and
//! codec parameter pointers is tied to the lifetime of the demuxer.
use super::{av::*, decode};
use serde_json::{Value as Json, json};
use std::{
    ffi::{CStr, CString, c_void},
    path::Path,
    ptr,
    time::{Duration, Instant},
};

pub(crate) fn message(rc: i32) -> String {
    let mut buf = [0 as std::ffi::c_char; 256];
    unsafe {
        av_strerror(rc, buf.as_mut_ptr(), buf.len());
        CStr::from_ptr(buf.as_ptr()).to_string_lossy().into_owned()
    }
}
pub(crate) fn check(rc: i32, context: &str) -> Result<(), String> {
    if rc < 0 {
        Err(format!("{context}: {}", message(rc)))
    } else {
        Ok(())
    }
}
pub(crate) fn seconds(r: AVRational) -> f64 {
    r.num as f64 / r.den as f64
}
pub(crate) struct Input {
    pub format: *mut AVFormatContext,
    deadline: Box<Instant>,
}
impl Drop for Input {
    fn drop(&mut self) {
        unsafe { avformat_close_input(&mut self.format) }
    }
}
unsafe extern "C" fn expired(ctx: *mut c_void) -> i32 {
    i32::from(Instant::now() >= unsafe { *ctx.cast::<Instant>() })
}
impl Input {
    pub fn open(path: &Path) -> Result<Self, String> {
        let name =
            CString::new(path.to_string_lossy().as_bytes()).map_err(|_| "Invalid input path")?;
        let mut data = Self {
            format: unsafe { avformat_alloc_context() },
            deadline: Box::new(Instant::now() + Duration::from_secs(30)),
        };
        if data.format.is_null() {
            return Err("Cannot allocate demuxer".into());
        }
        unsafe {
            (*data.format).interrupt_callback = AVIOInterruptCB {
                callback: Some(expired),
                opaque: ptr::from_mut(data.deadline.as_mut()).cast(),
            };
            check(
                avformat_open_input(
                    &mut data.format,
                    name.as_ptr(),
                    ptr::null(),
                    ptr::null_mut(),
                ),
                "Cannot open media",
            )?;
            check(
                avformat_find_stream_info(data.format, ptr::null_mut()),
                "Cannot read media streams",
            )?;
        }
        Ok(data)
    }
    pub fn renew(&mut self) {
        *self.deadline = Instant::now() + Duration::from_secs(30)
    }
    pub fn streams(&self) -> impl Iterator<Item = &AVStream> {
        // The demuxer owns the stream array and streams for its lifetime.
        let c = unsafe { &*self.format };
        (0..c.nb_streams as usize).map(move |i| unsafe { &**c.streams.add(i) })
    }
    pub fn stream(&self, kind: AVMediaType) -> Option<&AVStream> {
        let mut candidates = vec![];
        for (i, s) in self.streams().enumerate() {
            let c = unsafe { &*s.codecpar };
            if c.codec_type != kind || s.discard == AVDISCARD_ALL {
                continue;
            }
            candidates.push(decode::Stream {
                index: i as i32,
                width: c.width,
                height: c.height,
                channels: c.ch_layout.nb_channels,
                packets: s.event_flags & (AVSTREAM_EVENT_FLAG_NEW_PACKETS as i32) != 0,
                preferred: s.disposition & (AV_DISPOSITION_DEFAULT as i32) != 0,
                cover: s.disposition & (AV_DISPOSITION_ATTACHED_PIC as i32) != 0,
            });
        }
        let i = decode::select(&candidates, kind == AVMEDIA_TYPE_VIDEO);
        self.streams().nth(i as usize)
    }
    pub fn duration(&self, stream: &AVStream) -> f64 {
        if stream.duration > 0 {
            stream.duration as f64 * seconds(stream.time_base)
        } else {
            (unsafe { (*self.format).duration as f64 }) / AV_TIME_BASE as f64
        }
    }
}
pub(crate) fn orientation(s: &AVStream) -> (String, bool) {
    unsafe {
        let p = &*s.codecpar;
        let side = av_packet_side_data_get(
            p.coded_side_data,
            p.nb_coded_side_data,
            AV_PKT_DATA_DISPLAYMATRIX,
        );
        if side.is_null() || (*side).size < 36 || (*side).data.is_null() {
            return (String::new(), false);
        }
        let matrix = (*side).data.cast::<i32>();
        decode::transform(
            av_display_rotation_get(matrix),
            *matrix,
            *matrix.add(3),
            *matrix.add(4),
        )
    }
}
pub(crate) fn video_info(path: &Path) -> Result<Json, String> {
    let input =
        Input::open(path).map_err(|e| format!("Cannot inspect video {}: {e}", path.display()))?;
    let stream = input
        .stream(AVMEDIA_TYPE_VIDEO)
        .ok_or("Video requires a finite duration")?;
    let info = unsafe { &*stream.codecpar };
    let (mut width, mut height) = (info.width, info.height);
    if orientation(stream).1 {
        std::mem::swap(&mut width, &mut height)
    }
    let duration = input.duration(stream);
    if width <= 0 || height <= 0 || !duration.is_finite() || duration <= 0. {
        return Err(format!(
            "Video requires a finite duration: {}",
            path.display()
        ));
    }
    Ok(
        json!({"width":width,"height":height,"duration":duration,"audio":input.stream(AVMEDIA_TYPE_AUDIO).is_some()}),
    )
}
