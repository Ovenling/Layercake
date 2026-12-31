//! Renderer options shared by the command line and the egui export dialog.
mod formats;
mod options;
pub use formats::audio_format;
pub use options::{Codec, Fps, Output, ParseError, Request, SCALES, parse_bitrate, pixel_size};

#[cfg(feature = "native")]
mod driver;
#[cfg(feature = "native")]
pub use driver::run;
#[cfg(any(test, feature = "native"))]
mod schedule;
#[cfg(feature = "native")]
mod sequence;
#[cfg(feature = "native")]
mod workers;
