//! Decode and pack filters into the common GPU stage representation.
pub(crate) mod shader;
mod stages;
pub(crate) use stages::filter;
pub(crate) mod uniforms;
