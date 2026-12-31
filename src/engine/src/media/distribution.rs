//! Audit the actual libraries resolved by the application loader. A system
//! ffmpeg executable may have a completely different configuration.
use super::av::*;
use std::ffi::CStr;

fn validate(name: &str, license: &str, flags: &str) -> Result<(), String> {
    if !matches!(
        license,
        "LGPL version 2.1 or later" | "LGPL version 3 or later"
    ) {
        return Err(format!("{name} reports {license:?}, expected LGPL FFmpeg"));
    }
    for flag in flags.split_ascii_whitespace() {
        if matches!(
            flag,
            "--enable-gpl" | "--enable-nonfree" | "--enable-libx264" | "--enable-libx265"
        ) {
            return Err(format!("Forbidden FFmpeg option for {name}: {flag}"));
        }
    }
    Ok(())
}

pub(crate) fn check() -> Result<(), String> {
    // SAFETY: FFmpeg returns static NUL-terminated strings and immutable
    // registry entries. No device is opened on packaging hosts.
    unsafe {
        for (name, license, config) in [
            ("avcodec", avcodec_license(), avcodec_configuration()),
            ("avformat", avformat_license(), avformat_configuration()),
            ("avfilter", avfilter_license(), avfilter_configuration()),
            ("avutil", avutil_license(), avutil_configuration()),
            ("swscale", swscale_license(), swscale_configuration()),
            (
                "swresample",
                swresample_license(),
                swresample_configuration(),
            ),
        ] {
            let license = CStr::from_ptr(license).to_string_lossy();
            validate(name, &license, &CStr::from_ptr(config).to_string_lossy())?;
            println!("{name} — {license}");
        }
        for encoder in [
            c"libopenh264",
            c"libkvazaar",
            c"h264_vulkan",
            c"libvpx-vp9",
            c"prores_ks",
            c"gif",
            c"flac",
            c"libmp3lame",
            c"libopus",
            c"aac",
            c"pcm_s16le",
            c"pcm_s24le",
        ] {
            if avcodec_find_encoder_by_name(encoder.as_ptr()).is_null() {
                return Err(format!("Missing FFmpeg encoder {encoder:?}"));
            }
        }
        for name in [c"h264", c"hevc", c"av1"] {
            let decoder = avcodec_find_decoder_by_name(name.as_ptr());
            if decoder.is_null() {
                return Err(format!("Missing decoder {name:?}"));
            }
            let mut index = 0;
            loop {
                let config = avcodec_get_hw_config(decoder, index);
                if config.is_null() {
                    return Err(format!("Missing Vulkan decoding for {name:?}"));
                }
                if (*config).device_type == AV_HWDEVICE_TYPE_VULKAN {
                    break;
                }
                index += 1;
            }
        }
        for filter in [
            c"libplacebo",
            c"scale",
            c"atempo",
            c"palettegen",
            c"paletteuse",
        ] {
            if avfilter_get_by_name(filter.as_ptr()).is_null() {
                return Err(format!("Missing FFmpeg filter {filter:?}"));
            }
        }
        for filter in [c"hevc_metadata", c"h264_metadata"] {
            if av_bsf_get_by_name(filter.as_ptr()).is_null() {
                return Err(format!("Missing FFmpeg bitstream filter {filter:?}"));
            }
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn reject_restricted_builds_even_when_the_cli_is_different() {
        let lgpl = "LGPL version 3 or later";
        assert!(
            validate(
                "avcodec",
                lgpl,
                "--disable-gpl --enable-version3 --disable-nonfree"
            )
            .is_ok()
        );
        for license in [
            "GPL version 3 or later",
            "nonfree and unredistributable",
            "unknown",
        ] {
            assert!(validate("avcodec", license, "").is_err());
        }
        for flag in [
            "--enable-nonfree",
            "--enable-gpl",
            "--enable-libx264",
            "--enable-libx265",
        ] {
            assert!(validate("avformat", lgpl, flag).is_err());
        }
    }
}
