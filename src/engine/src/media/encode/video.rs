use super::*;

fn descriptors(kind: Kind) -> (&'static str, AVCodecID) {
    match kind {
        Kind::H264 => ("libopenh264", AV_CODEC_ID_H264),
        Kind::H265 => ("libkvazaar", AV_CODEC_ID_HEVC),
        Kind::Vp9 => ("libvpx-vp9", AV_CODEC_ID_VP9),
        Kind::ProRes => ("prores_ks", AV_CODEC_ID_PRORES),
        Kind::Gif => ("gif", AV_CODEC_ID_GIF),
    }
}
fn choices(r: &Request) -> Vec<String> {
    if !matches!(r.encoder.as_str(), "auto" | "none" | "") {
        return vec![r.encoder.clone()];
    }
    let mut list = Vec::new();
    if r.encoder == "auto" && !r.transparent {
        if r.codec == Kind::H264
            && r.backend == "vulkan"
            && r.directory.is_none()
            && r.workers.is_none_or(|n| n == 1)
        {
            list.push("h264_vulkan".to_owned());
        }
        let prefix = match r.codec {
            Kind::H264 => "h264",
            Kind::H265 => "hevc",
            Kind::Vp9 => "vp9",
            _ => "",
        };
        if !prefix.is_empty() {
            let candidates: &[&str] = if r.codec == Kind::Vp9 {
                &["qsv", "vaapi"]
            } else if cfg!(windows) {
                &["nvenc", "qsv", "amf", "mf"]
            } else if cfg!(target_os = "macos") {
                &["videotoolbox"]
            } else {
                &["nvenc", "qsv", "vaapi", "v4l2m2m"]
            };
            for kind in candidates {
                list.push(format!("{prefix}_{kind}"))
            }
        }
    }
    list.push(descriptors(r.codec).0.to_owned());
    list
}
fn pixels(codec: *const AVCodec, kind: Kind, alpha: bool) -> Result<AVPixelFormat> {
    if kind == Kind::Gif {
        return Ok(AV_PIX_FMT_PAL8);
    }
    let mut configs = ptr::null();
    let mut n = 0;
    unsafe {
        check(
            avcodec_get_supported_config(
                ptr::null(),
                codec,
                AV_CODEC_CONFIG_PIX_FORMAT,
                0,
                &mut configs,
                &mut n,
            ),
            "Checking pixel formats",
        )?
    }
    let formats = if configs.is_null() || n <= 0 {
        &[AV_PIX_FMT_YUV420P][..]
    } else {
        unsafe { std::slice::from_raw_parts(configs.cast(), n as usize) }
    };
    let preferred: &[AVPixelFormat] = match (kind, alpha) {
        (Kind::ProRes, true) => &[AV_PIX_FMT_YUVA444P10LE],
        (Kind::ProRes, false) => &[AV_PIX_FMT_YUV422P10LE],
        (_, true) => &[AV_PIX_FMT_YUVA420P],
        _ => &[
            AV_PIX_FMT_YUV420P,
            AV_PIX_FMT_NV12,
            AV_PIX_FMT_YUV444P,
            AV_PIX_FMT_BGRA,
        ],
    };
    preferred
        .iter()
        .copied()
        .find(|v| formats.contains(v))
        .ok_or("Requires unsupported hardware-frame input".into())
}
pub(super) struct Opened {
    pub codec: Codec,
    pub name: String,
    pub direct: Option<Box<Direct>>,
}
fn configure(name: &str, r: &Request, w: u32, h: u32, header: bool) -> Result<Opened> {
    let codec = implementation(name)?;
    if unsafe { (*codec).id } != descriptors(r.codec).1 {
        return Err("Does not encode the selected codec".into());
    }
    let mut encoder = Codec::new(codec)?;
    let (coded_w, coded_h) = match name {
        "libkvazaar" | "libopenh264" if !w.is_multiple_of(2) || !h.is_multiple_of(2) => {
            return Err("Software H.264 and HEVC require even dimensions".into());
        }
        "libkvazaar" => (w.next_multiple_of(8), h.next_multiple_of(8)),
        "libopenh264" => (w.max(16), h.max(16)),
        _ => (w, h),
    };
    encoder.width = coded_w as i32;
    encoder.height = coded_h as i32;
    encoder.time_base = AVRational {
        num: r.fps.den,
        den: r.fps.num,
    };
    encoder.framerate = AVRational {
        num: r.fps.num,
        den: r.fps.den,
    };
    let direct = if name == "h264_vulkan" {
        Some(Box::new(Direct::new(
            &mut encoder,
            r.profile,
            r.decoder == "vulkan",
        )?))
    } else {
        encoder.pix_fmt = pixels(codec, r.codec, r.transparent)?;
        None
    };
    if let Some(rate) = r.bitrate {
        encoder.bit_rate = rate.into()
    }
    encoder.thread_count =
        std::thread::available_parallelism().map_or(1, |n| n.get().min(8) as i32);
    encoder.gop_size = ((r.fps.value() * 2.) as i32).max(1);
    encoder.max_b_frames = 0;
    encoder.color_range = AVCOL_RANGE_MPEG;
    encoder.color_primaries = AVCOL_PRI_BT709;
    encoder.color_trc = AVCOL_TRC_BT709;
    encoder.colorspace = AVCOL_SPC_BT709;
    if header {
        encoder.flags |= AV_CODEC_FLAG_GLOBAL_HEADER as i32
    }
    unsafe {
        let mut options = ptr::null_mut();
        let mut set = |k: &std::ffi::CStr, v: &std::ffi::CStr| {
            av_dict_set(&mut options, k.as_ptr(), v.as_ptr(), 0);
        };
        match name {
            "libopenh264" => {
                // A skipped packet would also lose the duration of a held frame.
                set(c"allow_skip_frames", c"0");
                set(c"profile", c"high");
                // OpenH264 encodes slices in parallel. Keep small frames whole.
                encoder.slices = (encoder.height / 180).clamp(1, encoder.thread_count);

                if r.bitrate.is_some() {
                    set(c"rc_mode", c"bitrate");
                } else {
                    set(c"rc_mode", c"quality");
                    encoder.qmin = 8;
                    encoder.qmax = 16;
                    encoder.bit_rate = (f64::from(w) * f64::from(h) * r.fps.value() * 0.16)
                        .clamp(256000., 100000000.) as i64;
                }
            }
            "libkvazaar" => {
                // Both structures use only past references so held frames keep
                // their authored timestamps. Preserve the bitrate controller's
                // original flat prediction structure for explicit targets.
                let prediction = if r.bitrate.is_some() {
                    "gop=0"
                } else {
                    "gop=lp-g8d4t1,ref=4"
                };
                let params = CString::new(format!(
                    "enable-logging=0,preset=fast,{prediction},period={},threads={},owf=2,qp=16",
                    encoder.gop_size, encoder.thread_count
                ))
                .unwrap();
                set(c"kvazaar-params", &params);
            }
            "prores_ks" => {
                set(c"profile", if r.transparent { c"4" } else { c"3" });
                if r.transparent {
                    set(c"alpha_bits", c"16")
                }
            }
            "libvpx-vp9" => {
                if r.transparent {
                    set(c"auto-alt-ref", c"0")
                }
                if r.bitrate.is_none() {
                    set(c"crf", c"30");
                    set(c"b", c"0")
                }
            }
            _ => {}
        }
        let rc = avcodec_open2(encoder.0, codec, &mut options);
        av_dict_free(&mut options);
        check(rc, "Configuring encoder")?;
    }
    Ok(Opened {
        codec: encoder,
        name: name.to_owned(),
        direct,
    })
}
pub(super) fn open(r: &Request, w: u32, h: u32, header: bool) -> Result<Opened> {
    let mut errors = vec![];
    for name in choices(r) {
        match configure(&name, r, w, h, header) {
            Ok(opened) => return Ok(opened),
            Err(e) => {
                if name == "h264_vulkan" && r.encoder == "auto" {
                    eprintln!(
                        "layercake-render: GPU-resident export unavailable; falling back to CPU images: {e}"
                    );
                }
                errors.push(format!("{name}: {e}"));
            }
        }
    }
    let which = if r.encoder == "auto" || r.encoder == "none" {
        format!("No usable native {} encoder", r.codec.name())
    } else {
        format!(
            "Requested hardware encoder {} could not be initialized",
            r.encoder
        )
    };
    Err(format!("{which}: {}", errors.join("; ")))
}

pub(super) struct Frames {
    scale: *mut SwsContext,
    frame: Frame,
    alpha: bool,
    upload: bool,
}
impl Drop for Frames {
    fn drop(&mut self) {
        unsafe { sws_freeContext(self.scale) }
    }
}
impl Frames {
    pub fn new(codec: &Codec, alpha: bool, w: u32, h: u32) -> Result<Self> {
        let mut frame = Frame::new()?;
        let upload = codec.pix_fmt == AV_PIX_FMT_VULKAN;
        frame.format = if upload {
            AV_PIX_FMT_NV12
        } else {
            codec.pix_fmt
        };
        frame.width = codec.width;
        frame.height = codec.height;
        let scale = unsafe {
            check(
                av_frame_get_buffer(frame.0, 32),
                "Allocating converted frame",
            )?;
            sws_getContext(
                w as i32,
                h as i32,
                if alpha {
                    AV_PIX_FMT_RGBA
                } else {
                    AV_PIX_FMT_BGRA
                },
                w as i32,
                h as i32,
                frame.format,
                SWS_BICUBIC as i32,
                ptr::null_mut(),
                ptr::null_mut(),
                ptr::null(),
            )
        };
        if scale.is_null() {
            return Err("Cannot create RGBA conversion pipeline".into());
        }
        Ok(Self {
            scale,
            frame,
            alpha,
            upload,
        })
    }
    pub fn write(
        &mut self,
        output: &mut Encoder,
        image: &Raster,
        pts: i64,
        duration: i64,
    ) -> Result<()> {
        let t = Instant::now();
        let rgba;
        let bytes = if self.alpha {
            rgba = image.rgba(false);
            &rgba[..]
        } else {
            image.bytes()
        };
        let source = [bytes.as_ptr(), ptr::null(), ptr::null(), ptr::null()];
        let stride = [image.w as i32 * 4, 0, 0, 0];
        let f = &mut self.frame;
        unsafe {
            check(av_frame_make_writable(f.0), "Reusing converted frame")?;
            let rows = sws_scale(
                self.scale,
                source.as_ptr(),
                stride.as_ptr(),
                0,
                image.h as i32,
                f.data.as_ptr(),
                f.linesize.as_ptr(),
            );
            if rows != image.h as i32 {
                return Err(format!("Converted only {rows} video rows"));
            }
        }
        if f.width != image.w as i32 || f.height != image.h as i32 {
            // Only the planar 4:2:0 software encoders need block padding.
            // Extend edge pixels instead of stretching the entire picture.
            for i in 0..3 {
                let shift = usize::from(i != 0);
                let (width, height) = (image.w as usize >> shift, image.h as usize >> shift);
                let stride = f.linesize[i] as usize;
                let coded_width = f.width as usize >> shift;
                for y in 0..(f.height as usize >> shift) {
                    // The writable AVFrame above owns all three padded planes.
                    unsafe {
                        let row = f.data[i].add(y * stride);
                        if y >= height {
                            std::ptr::copy_nonoverlapping(row.sub(stride), row, coded_width)
                        } else {
                            row.add(width)
                                .write_bytes(*row.add(width - 1), coded_width - width)
                        }
                    }
                }
            }
        }
        let mut gpu;
        let frame = if self.upload {
            gpu = Frame::new()?;
            unsafe {
                check(
                    av_hwframe_get_buffer(output.codec.hw_frames_ctx, gpu.0, 0),
                    "Acquiring Vulkan frame",
                )?;
                check(
                    av_hwframe_transfer_data(gpu.0, f.0, 0),
                    "Uploading NV12 pixels",
                )?;
            }
            &mut gpu
        } else {
            f
        };
        frame.pts = pts;
        frame.duration = duration;
        output.timings.conversion += elapsed(t);
        output.send(Some(frame))
    }
}
