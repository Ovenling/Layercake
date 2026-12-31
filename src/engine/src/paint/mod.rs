//! Drawing shared by the worker and the export pipeline.
pub(crate) mod color;
#[cfg(feature = "native")]
mod raster;
#[cfg(feature = "native")]
pub(crate) mod shapes;
#[cfg(feature = "native")]
pub(crate) use raster::{Raster, pack, transform, unpack};
#[cfg(feature = "native")]
pub(crate) mod text;

#[cfg(feature = "native")]
mod renderer;
#[cfg(feature = "native")]
pub(crate) use renderer::{Backend, Frame, Renderer, temporal};
