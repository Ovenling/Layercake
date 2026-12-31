//! The muxer writes to a seekable temporary file and only publishes it after
//! every encoder is drained and the trailer has been flushed successfully.
use super::*;
use crate::files;
use crate::media::mono::Resampler;
use std::{
    ffi::c_void,
    fs::File,
    io::{Seek, SeekFrom, Write},
    path::PathBuf,
};
use tempfile::NamedTempFile;
const SAMPLE_TIME: AVRational = AVRational { num: 1, den: 48000 };

unsafe extern "C" fn write(opaque: *mut c_void, bytes: *const u8, len: i32) -> i32 {
    if len <= 0 {
        return 0;
    }
    // SAFETY: AVIO borrows the Box<File> owned by the muxer and supplies
    // exactly len readable bytes for each synchronous callback.
    let file = unsafe { &mut *opaque.cast::<File>() };
    let data = unsafe { std::slice::from_raw_parts(bytes, len as usize) };
    if file.write_all(data).is_ok() {
        len
    } else {
        -5
    }
}
unsafe extern "C" fn seek(opaque: *mut c_void, offset: i64, whence: i32) -> i64 {
    let file = unsafe { &mut *opaque.cast::<File>() };
    let mode = whence & !(AVSEEK_FORCE as i32);
    let location = match mode {
        0 if offset >= 0 => SeekFrom::Start(offset as u64),
        1 => SeekFrom::Current(offset),
        2 => SeekFrom::End(offset),
        _ if mode == AVSEEK_SIZE as i32 => return file.metadata().map_or(-5, |m| m.len() as i64),
        _ => return -22,
    };
    file.seek(location).map_or(-5, |n| n as i64)
}
struct Container {
    format: *mut AVFormatContext,
    io: *mut AVIOContext,
    file: Box<File>,
}
impl Drop for Container {
    fn drop(&mut self) {
        unsafe {
            avformat_free_context(self.format);
            if !self.io.is_null() {
                av_free((*self.io).buffer.cast());
                (*self.io).buffer = ptr::null_mut();
                avio_context_free(&mut self.io)
            }
        }
    }
}
impl Container {
    fn new(file: File, path: &Path) -> Result<Self> {
        let mut output = Self {
            format: ptr::null_mut(),
            io: ptr::null_mut(),
            file: Box::new(file),
        };
        let name = CString::new(path.to_string_lossy().as_bytes())
            .map_err(|_| "Invalid output filename")?;
        unsafe {
            check(
                avformat_alloc_output_context2(
                    &mut output.format,
                    ptr::null(),
                    ptr::null(),
                    name.as_ptr(),
                ),
                "Creating output container",
            )?;
            let capacity = 65536;
            let buffer = av_malloc(capacity);
            if buffer.is_null() {
                return Err("Cannot allocate output buffer".into());
            }
            output.io = avio_alloc_context(
                buffer.cast(),
                capacity as i32,
                1,
                ptr::from_mut(output.file.as_mut()).cast(),
                None,
                Some(write),
                Some(seek),
            );
            if output.io.is_null() {
                av_free(buffer);
                return Err("Cannot initialize output buffer".into());
            }
            (*output.format).pb = output.io;
            (*output.format).flags |= AVFMT_FLAG_CUSTOM_IO as i32;
        }
        Ok(output)
    }
    fn write_packet(&mut self, packet: &mut Packet) -> Result<()> {
        unsafe {
            check(
                av_interleaved_write_frame(self.format, packet.0),
                "Muxing packet",
            )
        }
    }
    fn stream(&mut self, codec: &Codec) -> Result<*mut AVStream> {
        unsafe {
            let stream = avformat_new_stream(self.format, ptr::null());
            if stream.is_null() {
                return Err("Cannot allocate output stream".into());
            }
            check(
                avcodec_parameters_from_context((*stream).codecpar, codec.0),
                "Configuring output stream",
            )?;
            (*stream).time_base = codec.time_base;
            Ok(stream)
        }
    }
    fn finish(mut self) -> Result<()> {
        unsafe {
            check(av_write_trailer(self.format), "Writing container trailer")?;
            avio_flush(self.io);
            check((*self.io).error, "Flushing container")?;
        }
        self.file.flush().map_err(|e| e.to_string())
    }
}
pub(super) struct Mux {
    container: Container,
    temp: NamedTempFile,
    path: PathBuf,
    audio: Option<Audio>,
}
impl Mux {
    pub fn new(path: &Path) -> Result<Self> {
        let temp = files::temp(path)?;
        let file = temp.as_file().try_clone().map_err(|e| e.to_string())?;
        let container = Container::new(file, path)?;
        Ok(Self {
            container,
            temp,
            path: path.into(),
            audio: None,
        })
    }
    pub fn global_header(&self) -> bool {
        unsafe { (*(*self.container.format).oformat).flags & AVFMT_GLOBALHEADER as i32 != 0 }
    }
    pub fn video(
        &mut self,
        encoder: &Codec,
        request: &Request,
        crop: Option<&super::crop::Crop>,
    ) -> Result<()> {
        let stream = self.container.stream(encoder)?;
        unsafe {
            if let Some(c) = crop {
                c.configure_stream((*stream).codecpar)?;
            }
            (*stream).avg_frame_rate = if request.cfr || request.codec == Kind::Gif {
                encoder.framerate
            } else {
                AVRational { num: 0, den: 1 }
            };
            if request.codec == Kind::H265 {
                (*(*stream).codecpar).codec_tag = u32::from_le_bytes(*b"hvc1");
            }
            if request.codec == Kind::Vp9 && request.transparent {
                check(
                    av_dict_set(
                        &mut (*stream).metadata,
                        c"alpha_mode".as_ptr(),
                        c"1".as_ptr(),
                        0,
                    ),
                    "Configuring alpha metadata",
                )?;
            }
            if request.codec == Kind::Gif {
                check(
                    av_opt_set_int((*self.container.format).priv_data, c"loop".as_ptr(), 0, 0),
                    "Configuring GIF loop",
                )?;
            }
        }
        Ok(())
    }
    pub fn sound(&mut self, mix: Mix, name: &str, bitrate: i32) -> Result<()> {
        let codec = implementation(name)?;
        let mut encoder = Codec::new(codec)?;
        encoder.sample_rate = 48000;
        encoder.time_base = SAMPLE_TIME;
        unsafe { av_channel_layout_default(&mut encoder.ch_layout, 2) }
        encoder.sample_fmt = match name {
            "aac" | "libmp3lame" => AV_SAMPLE_FMT_FLTP,
            "pcm_s24le" | "flac" => {
                encoder.bits_per_raw_sample = 24;
                AV_SAMPLE_FMT_S32
            }
            _ => AV_SAMPLE_FMT_FLT,
        };
        if bitrate > 0 {
            encoder.bit_rate = bitrate.into()
        }
        if name == "libmp3lame" {
            encoder.flags |= AV_CODEC_FLAG_QSCALE as i32;
            encoder.global_quality = (2 * FF_QP2LAMBDA) as i32
        }
        if self.global_header() {
            encoder.flags |= AV_CODEC_FLAG_GLOBAL_HEADER as i32
        }
        unsafe {
            check(
                avcodec_open2(encoder.0, codec, ptr::null_mut()),
                "Opening audio encoder",
            )?
        }
        let stream = self.container.stream(&encoder)?;
        let block = if encoder.frame_size > 0 {
            encoder.frame_size
        } else {
            4096
        };
        let mut frame = Frame::new()?;
        frame.sample_rate = 48000;
        frame.format = encoder.sample_fmt;
        frame.nb_samples = block;
        let mut swr = Resampler::default();
        unsafe {
            check(
                av_channel_layout_copy(&mut frame.ch_layout, &encoder.ch_layout),
                "Configuring audio channels",
            )?;
            check(av_frame_get_buffer(frame.0, 0), "Allocating audio buffer")?;
            check(
                swr_alloc_set_opts2(
                    &mut swr.0,
                    &encoder.ch_layout,
                    encoder.sample_fmt,
                    48000,
                    &encoder.ch_layout,
                    AV_SAMPLE_FMT_FLT,
                    48000,
                    0,
                    ptr::null_mut(),
                ),
                "Creating audio converter",
            )?;
            check(swr_init(swr.0), "Initializing audio converter")?;
        }
        self.audio = Some(Audio {
            encoder,
            frame,
            stream,
            packet: Packet::new()?,
            swr,
            mix,
            position: 0,
            samples: vec![[0.; 2]; block as usize],
        });
        Ok(())
    }
    pub fn begin(&mut self) -> Result<()> {
        unsafe {
            check(
                avformat_write_header(self.container.format, ptr::null_mut()),
                "Writing container header",
            )
        }
    }
    pub fn video_packet(&mut self, packet: &mut Packet, base: AVRational) -> Result<()> {
        unsafe {
            // Video is always registered first. Use decoding timestamps, so a
            // long hold or delayed packet does not queue a soundtrack in RAM.
            let stream = &**(*self.container.format).streams;
            av_packet_rescale_ts(packet.0, base, stream.time_base);
            packet.stream_index = stream.index;
            if let Some(audio) = &mut self.audio
                && packet.dts != i64::MIN
            {
                let until = av_rescale_q(packet.dts, stream.time_base, SAMPLE_TIME);
                audio.write(&mut self.container, until)?
            }
        }
        self.container.write_packet(packet)
    }
    pub fn finish(mut self) -> Result<()> {
        if let Some(audio) = &mut self.audio {
            if unsafe { (*self.container.format).nb_streams } > 1 {
                stage("Combining audio and video", -1)
            }
            audio.write(&mut self.container, audio.mix.count)?;
            audio.send(&mut self.container, true)?;
        }
        stage("Saving output file", -1);
        self.container.finish()?;
        stage("Completing file save", -1);
        self.temp
            .persist(&self.path)
            .map_err(|e| format!("Cannot save {}: {e}", self.path.display()))?;
        Ok(())
    }
}
struct Audio {
    encoder: Codec,
    frame: Frame,
    stream: *mut AVStream,
    packet: Packet,
    swr: Resampler,
    mix: Mix,
    position: i64,
    samples: Vec<[f32; 2]>,
}
impl Audio {
    fn send(&mut self, output: &mut Container, drain: bool) -> Result<()> {
        unsafe {
            let frame = if drain {
                ptr::null()
            } else {
                self.frame.0.cast_const()
            };
            check(avcodec_send_frame(self.encoder.0, frame), "Encoding audio")?;
            loop {
                let rc = avcodec_receive_packet(self.encoder.0, self.packet.0);
                if rc == AGAIN || rc == EOF {
                    break;
                }
                check(rc, "Receiving audio packet")?;
                av_packet_rescale_ts(
                    self.packet.0,
                    self.encoder.time_base,
                    (*self.stream).time_base,
                );
                self.packet.stream_index = (*self.stream).index;
                output.write_packet(&mut self.packet)?;
            }
        }
        Ok(())
    }
    fn write(&mut self, output: &mut Container, target: i64) -> Result<()> {
        while self.position < self.mix.count.min(target) {
            let n = self
                .samples
                .len()
                .min((self.mix.count - self.position) as usize);
            self.mix.read(&mut self.samples[..n])?;
            self.frame.nb_samples = self.samples.len() as i32;
            unsafe {
                check(
                    av_frame_make_writable(self.frame.0),
                    "Allocating audio samples",
                )?;
                let src = self.samples.as_ptr().cast();
                let count = swr_convert(
                    self.swr.0,
                    self.frame.data.as_ptr(),
                    n as i32,
                    &src,
                    n as i32,
                );
                check(count, "Converting stereo samples")?;
                if count as usize != n {
                    return Err("Incomplete stereo sample conversion".into());
                }
            }
            self.frame.pts = self.position;
            self.frame.nb_samples = n as i32;
            self.frame.duration = n as i64;
            self.send(output, false)?;
            self.position += n as i64;
        }
        Ok(())
    }
}
