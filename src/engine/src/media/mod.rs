#[cfg(any(test, feature = "native"))]
mod analysis;
#[cfg(feature = "native")]
mod mix;
#[cfg(feature = "native")]
mod sounds;
#[cfg(feature = "native")]
mod source;

#[cfg(feature = "native")]
const RATE: f64 = 48000.;
#[cfg(feature = "native")]
const BLOCK: usize = 4096;
#[cfg(feature = "native")]
type Stereo = [f32; 2];

#[cfg(feature = "native")]
mod analyze;
#[cfg(feature = "native")]
pub use analyze::run as analyze_audio;
#[cfg(feature = "native")]
mod animation;
#[cfg(feature = "native")]
mod decode;
#[cfg(feature = "native")]
pub(crate) mod distribution;
#[cfg(feature = "native")]
mod lottie;
#[cfg(feature = "native")]
mod mono;
pub mod waveform;

#[cfg(feature = "native")]
#[allow(
    non_snake_case,
    non_camel_case_types,
    non_upper_case_globals,
    dead_code,
    unnecessary_transmutes,
    unsafe_op_in_unsafe_fn,
    clippy::all
)]
pub(crate) mod av {
    include!(concat!(env!("OUT_DIR"), "/av.rs"));
}
#[cfg(feature = "native")]
mod input;
#[cfg(feature = "native")]
pub(crate) use input::video_info;
#[cfg(feature = "native")]
pub(crate) fn check_sounds(spec: &serde_json::Value) -> Result<(), String> {
    sounds::parse(spec).map(|_| ())
}
#[cfg(feature = "native")]
pub(crate) mod assets;
#[cfg(feature = "native")]
pub(crate) use assets::{animation_info, image_info};
#[cfg(feature = "native")]
mod audio;
#[cfg(feature = "native")]
pub(crate) use audio::mix_file;
#[cfg(feature = "native")]
pub(crate) use mono::{samples, transcription};

#[cfg(feature = "native")]
pub(crate) mod hardware;
#[cfg(feature = "native")]
pub(crate) mod native;
#[cfg(feature = "native")]
pub(crate) use mix::Mix;
#[cfg(feature = "native")]
pub(crate) mod encode;
#[cfg(feature = "native")]
pub(crate) mod video;
