//! AVIF stores its color and auxiliary alpha images as separate AV1 items.
//! Reuse the linked AV1 decoder and the renderer's color and rotation logic.
use super::*;
use image::RgbaImage;
use std::{ffi::CStr, ptr};

fn primary(input: &input::Input) -> Result<&AVStream> {
    let stream = input
        .stream(AVMEDIA_TYPE_VIDEO)
        .ok_or("Missing AVIF color image")?;
    let params = unsafe { &*stream.codecpar };
    if params.codec_id != AV_CODEC_ID_AV1 {
        return Err("Expected an AV1 image".into());
    }
    Raster::validate(params.width as u32, params.height as u32)?;
    Ok(stream)
}

pub(crate) fn size(path: &Path) -> Result<(u32, u32)> {
    let input = input::Input::open(path)?;
    let stream = primary(&input)?;
    let params = unsafe { &*stream.codecpar };
    let (w, h) = (params.width as u32, params.height as u32);
    Ok(if input::orientation(stream).1 {
        (h, w)
    } else {
        (w, h)
    })
}

fn plane(input: input::Input, index: i32) -> Result<Raster> {
    let mut decoder = Decoder::open_stream(input, index, None)?;
    if !decoder.next()? {
        return Err("Missing AVIF pixels".into());
    }
    Convert::default()
        .image(decoder.stream(), &decoder.frame, false)
        .map(|(pixels, _)| pixels)
}

pub(crate) fn load(path: &Path) -> Result<RgbaImage> {
    let input = input::Input::open(path)?;
    let color = primary(&input)?.index;
    let alpha = input.streams().find_map(|stream| {
        // Extra tracks may be thumbnails. Only use a labeled auxiliary alpha
        // image, never an unrelated second video stream.
        if stream.index == color || unsafe { (*stream.codecpar).codec_id } != AV_CODEC_ID_AV1 {
            return None;
        }
        unsafe {
            let label = av_dict_get(stream.metadata, c"title".as_ptr(), ptr::null(), 0);
            if !label.is_null()
                && CStr::from_ptr((*label).value)
                    .to_bytes()
                    .eq_ignore_ascii_case(b"alpha")
            {
                return Some(stream.index);
            }
        }
        None
    });
    let pixels = plane(input, color)?;
    let mut data = pixels.rgba(false);
    if let Some(index) = alpha {
        let mask = plane(input::Input::open(path)?, index)?;
        if mask.w != pixels.w || mask.h != pixels.h {
            return Err("Inconsistent AVIF alpha plane size".into());
        }
        for (p, a) in data.chunks_exact_mut(4).zip(mask.pixels()) {
            p[3] = *a as u8
        }
    }
    RgbaImage::from_raw(pixels.w, pixels.h, data).ok_or("Invalid AVIF dimensions".into())
}
