//! Shared Layercake application logic for the renderer, Lua host, analyzer and Preview.
pub mod export;

#[cfg(feature = "native")]
mod effects;

#[cfg(feature = "native")]
mod geometry;

mod media;
#[cfg(feature = "native")]
pub use media::analyze_audio;
#[cfg(feature = "native")]
mod cache;
#[cfg(feature = "native")]
mod files;
pub use media::waveform::Waveform;

#[cfg(feature = "native")]
pub mod lua;

#[cfg(feature = "native")]
mod scene;

#[cfg(feature = "native")]
mod gpu;
mod paint;
pub use paint::color::parse as parse_color;
#[cfg(feature = "native")]
mod world;

#[cfg(feature = "native")]
mod bundle {
    include!(concat!(env!("OUT_DIR"), "/bundle.rs"));
}
#[cfg(feature = "native")]
pub mod worker;

#[cfg(all(test, feature = "native"))]
#[path = "../../../tests/engine/mod.rs"]
mod acceptance;
