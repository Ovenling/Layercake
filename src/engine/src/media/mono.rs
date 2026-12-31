//! Streaming audio conversion shared by the analyzer, caption audio and
//! Preview. Drain delayed samples before reconfiguring on format changes.
use super::{
    av::*,
    decode::Decoder,
    input::check,
    native::{Frame, Result},
};
use std::{path::Path, ptr};

pub(super) struct Resampler(pub *mut SwrContext);
impl Drop for Resampler {
    fn drop(&mut self) {
        unsafe { swr_free(&mut self.0) }
    }
}
impl Default for Resampler {
    fn default() -> Self {
        Self(ptr::null_mut())
    }
}
struct Layout(AVChannelLayout);
impl Drop for Layout {
    fn drop(&mut self) {
        unsafe { av_channel_layout_uninit(&mut self.0) }
    }
}
impl Layout {
    fn new(count: i32) -> Self {
        unsafe {
            let mut layout = std::mem::zeroed();
            if count > 0 {
                av_channel_layout_default(&mut layout, count)
            }
            Self(layout)
        }
    }
}
trait Sample: Default + Clone {
    const FORMAT: AVSampleFormat;
}
impl Sample for f32 {
    const FORMAT: AVSampleFormat = AV_SAMPLE_FMT_FLT;
}
impl Sample for i16 {
    const FORMAT: AVSampleFormat = AV_SAMPLE_FMT_S16;
}
fn convert<T: Sample>(
    swr: &Resampler,
    channels: i32,
    frame: Option<&Frame>,
    buffer: &mut Vec<T>,
    callback: &mut impl FnMut(&[T]) -> Result<()>,
) -> Result<i32> {
    let (src, samples) = frame.map_or((ptr::null(), 0), |frame| {
        (frame.extended_data.cast_const().cast(), frame.nb_samples)
    });
    let capacity = unsafe { swr_get_out_samples(swr.0, samples) };
    check(capacity, "Cannot size audio block")?;
    let capacity = capacity.max(1);
    let length = capacity as usize * channels as usize;
    if length > 32 * 1024 * 1024 {
        return Err("Decoded audio block is too large".into());
    }
    buffer.resize(length, T::default());
    let dest = buffer.as_mut_ptr().cast();
    let count = unsafe { swr_convert(swr.0, &dest, capacity, src, samples) };
    check(count, "Cannot resample audio")?;
    if count > capacity {
        return Err("Oversized resampler output".into());
    }
    if count > 0 {
        callback(&buffer[..count as usize * channels as usize])?
    }
    Ok(count)
}
fn decode<T: Sample>(
    path: &Path,
    rate: i32,
    channels: i32,
    mut callback: impl FnMut(&[T]) -> Result<()>,
) -> Result<()> {
    let mut decoder = Decoder::open(path, AVMEDIA_TYPE_AUDIO, false)?;
    let mut swr = Resampler::default();
    let output = Layout::new(channels);
    let mut layout = Layout::new(0);
    let mut active = None;
    let mut buffer = Vec::new();
    while decoder.next()? {
        let frame = &decoder.frame;
        if frame.sample_rate <= 0 || frame.ch_layout.nb_channels <= 0 || frame.nb_samples < 0 {
            return Err("Invalid input audio".into());
        }
        let shape = (frame.sample_rate, frame.format);
        // Compare the same effective layout that libswresample uses. A
        // decoder may specify a channel count without a speaker mask. Reopening
        // the converter every packet would round each packet independently.
        let conventional;
        let input_layout = if frame.ch_layout.order == AV_CHANNEL_ORDER_UNSPEC {
            conventional = Layout::new(frame.ch_layout.nb_channels);
            &conventional.0
        } else {
            &frame.ch_layout
        };
        if active != Some(shape)
            || unsafe { av_channel_layout_compare(&layout.0, input_layout) } != 0
        {
            if active.is_some() {
                while convert(&swr, channels, None, &mut buffer, &mut callback)? > 0 {}
            }
            unsafe {
                av_channel_layout_uninit(&mut layout.0);
                check(
                    av_channel_layout_copy(&mut layout.0, input_layout),
                    "Cannot copy channel layout",
                )?;
                check(
                    swr_alloc_set_opts2(
                        &mut swr.0,
                        &output.0,
                        T::FORMAT,
                        rate,
                        &layout.0,
                        frame.format,
                        frame.sample_rate,
                        0,
                        ptr::null_mut(),
                    ),
                    "Cannot allocate audio resampler",
                )?;
                check(swr_init(swr.0), "Cannot configure audio resampler")?;
            }
            active = Some(shape);
        }
        if frame.nb_samples > 0 {
            convert(&swr, channels, Some(frame), &mut buffer, &mut callback)?;
        }
    }
    if active.is_none() {
        return Err("No audio samples".into());
    }
    while convert(&swr, channels, None, &mut buffer, &mut callback)? > 0 {}
    Ok(())
}
pub(crate) fn samples(
    path: &Path,
    rate: i32,
    stereo: bool,
    consume: impl FnMut(&[f32]) -> Result<()>,
) -> Result<()> {
    decode(path, rate, if stereo { 2 } else { 1 }, consume)
}
pub(crate) fn transcription(path: &Path, wav: &Path) -> Result<()> {
    let spec = hound::WavSpec {
        channels: 1,
        sample_rate: 16000,
        bits_per_sample: 16,
        sample_format: hound::SampleFormat::Int,
    };
    let mut output = hound::WavWriter::create(wav, spec).map_err(|e| e.to_string())?;
    decode::<i16>(path, 16000, 1, |data| {
        for v in data {
            output.write_sample(*v).map_err(|e| e.to_string())?
        }
        Ok(())
    })
    .map_err(|e| format!("Could not prepare caption audio {}: {e}", path.display()))?;
    output.finalize().map_err(|e| e.to_string())
}
