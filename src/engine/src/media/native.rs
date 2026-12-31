//! Narrow ownership boundary for the media libraries. No borrowed packet,
//! filter output or frame references may escape their owner's next read.
use super::{av::*, input::check};
use std::{
    ffi::{CStr, CString},
    ops::{Deref, DerefMut},
    ptr,
};
pub(super) const EOF: i32 = -0x20464f45;
pub(super) const AGAIN: i32 = -11;
pub(super) type Result<T> = std::result::Result<T, String>;

macro_rules! owned {
    ($name:ident,$target:ty,$make:ident,$free:ident) => {
        pub(crate) struct $name(pub *mut $target);
        impl $name {
            pub fn new() -> Result<Self> {
                let p = unsafe { $make() };
                if p.is_null() {
                    Err(concat!("Cannot allocate ", stringify!($target)).into())
                } else {
                    Ok(Self(p))
                }
            }
        }
        impl Drop for $name {
            fn drop(&mut self) {
                unsafe { $free(&mut self.0) }
            }
        }
        impl Deref for $name {
            type Target = $target;
            fn deref(&self) -> &$target {
                unsafe { &*self.0 }
            }
        }
        impl DerefMut for $name {
            fn deref_mut(&mut self) -> &mut $target {
                unsafe { &mut *self.0 }
            }
        }
    };
}
owned!(Frame, AVFrame, av_frame_alloc, av_frame_free);
owned!(Packet, AVPacket, av_packet_alloc, av_packet_free);
owned!(
    Graph,
    AVFilterGraph,
    avfilter_graph_alloc,
    avfilter_graph_free
);
impl Frame {
    pub fn reset(&mut self) {
        unsafe { av_frame_unref(self.0) }
    }
    pub fn stereo(&mut self, samples: usize, pts: i64) -> Result<&mut [[f32; 2]]> {
        self.reset();
        self.format = AV_SAMPLE_FMT_FLT;
        self.sample_rate = 48000;
        self.nb_samples = samples.try_into().map_err(|_| "Oversized PCM buffer")?;
        self.pts = pts;
        unsafe {
            av_channel_layout_default(&mut self.ch_layout, 2);
            check(
                av_frame_get_buffer(self.0, 0),
                "Cannot allocate audio samples",
            )?;
            let p = self.data[0].cast::<[f32; 2]>();
            // The frame has just been allocated and is exclusively held.
            p.write_bytes(0, samples);
            Ok(std::slice::from_raw_parts_mut(p, samples))
        }
    }
}
pub(crate) struct Codec(pub *mut AVCodecContext);
impl Codec {
    pub fn new(implementation: *const AVCodec) -> Result<Self> {
        let p = unsafe { avcodec_alloc_context3(implementation) };
        if p.is_null() {
            Err("Cannot allocate codec".into())
        } else {
            Ok(Self(p))
        }
    }
}
impl Drop for Codec {
    fn drop(&mut self) {
        unsafe { avcodec_free_context(&mut self.0) }
    }
}
impl Deref for Codec {
    type Target = AVCodecContext;
    fn deref(&self) -> &Self::Target {
        unsafe { &*self.0 }
    }
}
impl DerefMut for Codec {
    fn deref_mut(&mut self) -> &mut Self::Target {
        unsafe { &mut *self.0 }
    }
}

/// A graph owns all its filters. Only names from the application are used in
/// the graph expression. Media paths are always set as separate options.
pub(super) struct Filters {
    graph: Graph,
    source: *mut AVFilterContext,
    sink: *mut AVFilterContext,
    pub output: Frame,
}
fn definition(name: &CStr) -> Result<*const AVFilter> {
    let filter = unsafe { avfilter_get_by_name(name.as_ptr()) };
    if filter.is_null() {
        return Err(format!(
            "FFmpeg lacks the {} filter",
            name.to_string_lossy()
        ));
    }
    Ok(filter)
}
impl Filters {
    pub fn new() -> Result<Self> {
        let mut graph = Graph::new()?;
        graph.nb_threads = 1;
        Ok(Self {
            graph,
            source: ptr::null_mut(),
            sink: ptr::null_mut(),
            output: Frame::new()?,
        })
    }
    pub fn buffer(&mut self, name: &CStr, args: &str) -> Result<()> {
        let args = CString::new(args).map_err(|_| "Invalid filter arguments")?;
        unsafe {
            check(
                avfilter_graph_create_filter(
                    &mut self.source,
                    definition(name)?,
                    c"frames".as_ptr(),
                    args.as_ptr(),
                    ptr::null_mut(),
                    self.graph.0,
                ),
                "Cannot initialize source filter",
            )
        }
    }
    pub fn audio_file(&mut self, path: &std::path::Path) -> Result<()> {
        let name =
            CString::new(path.to_string_lossy().as_bytes()).map_err(|_| "Invalid audio path")?;
        let flags = AV_OPT_SEARCH_CHILDREN as i32;
        unsafe {
            self.source = avfilter_graph_alloc_filter(
                self.graph.0,
                definition(c"amovie")?,
                c"track".as_ptr(),
            );
            if self.source.is_null() {
                return Err("Cannot allocate audio source".into());
            }
            let p = self.source.cast();
            check(
                av_opt_set(p, c"filename".as_ptr(), name.as_ptr(), flags),
                "Cannot set audio source",
            )?;
            check(
                av_opt_set(p, c"streams".as_ptr(), c"a:0".as_ptr(), flags),
                "Cannot select audio track",
            )?;
            check(
                av_opt_set_int(p, c"dec_threads".as_ptr(), 1, flags),
                "Cannot set decoder threads",
            )?;
            check(
                avfilter_init_str(self.source, ptr::null()),
                "Cannot decode audio track",
            )
        }
    }
    pub fn connect(&mut self, sink: &CStr, chain: &str) -> Result<()> {
        self.connect_inputs(sink, chain, None)
    }
    pub fn palette(&mut self, chain: &str, frame: &Frame, base: AVRational) -> Result<()> {
        let source = self.add_video(c"palette", frame, base)?;
        self.connect_inputs(c"buffersink", chain, Some(source))?;
        unsafe {
            check(av_buffersrc_write_frame(source, frame.0), "Sending palette")?;
            check(av_buffersrc_close(source, i64::MIN, 0), "Closing palette")
        }
    }
    fn connect_inputs(
        &mut self,
        sink: &CStr,
        chain: &str,
        second: Option<*mut AVFilterContext>,
    ) -> Result<()> {
        if self.source.is_null() {
            return Err("Missing source filter".into());
        }
        let chain = CString::new(chain).map_err(|_| "Invalid filter chain")?;
        unsafe {
            check(
                avfilter_graph_create_filter(
                    &mut self.sink,
                    definition(sink)?,
                    c"samples".as_ptr(),
                    ptr::null(),
                    ptr::null_mut(),
                    self.graph.0,
                ),
                "Cannot create filter sink",
            )?;
            let mut inputs = avfilter_inout_alloc();
            let mut outputs = avfilter_inout_alloc();
            let mut rc = -12;
            if !inputs.is_null() && !outputs.is_null() {
                (*outputs).name = av_strdup(c"in".as_ptr());
                (*outputs).filter_ctx = self.source;
                (*inputs).name = av_strdup(c"out".as_ptr());
                (*inputs).filter_ctx = self.sink;
                let mut ready = !(*outputs).name.is_null() && !(*inputs).name.is_null();
                if let Some(palette) = second {
                    let pin = avfilter_inout_alloc();
                    (*outputs).next = pin;
                    if pin.is_null() {
                        ready = false
                    } else {
                        (*pin).name = av_strdup(c"palette".as_ptr());
                        (*pin).filter_ctx = palette;
                        ready &= !(*pin).name.is_null();
                    }
                }
                if ready {
                    rc = avfilter_graph_parse_ptr(
                        self.graph.0,
                        chain.as_ptr(),
                        &mut inputs,
                        &mut outputs,
                        ptr::null_mut(),
                    );
                }
            }
            avfilter_inout_free(&mut inputs);
            avfilter_inout_free(&mut outputs);
            check(rc, "Cannot parse media filters")?;
            check(
                avfilter_graph_config(self.graph.0, ptr::null_mut()),
                "Cannot configure media filters",
            )
        }
    }
    pub fn push(&mut self, frame: Option<&mut Frame>) -> Result<()> {
        let input = frame.map_or(ptr::null_mut(), |f| f.0);
        unsafe {
            check(
                av_buffersrc_add_frame(self.source, input),
                "Cannot supply media to filter",
            )
        }
    }
    pub fn output_time_base(&self) -> AVRational {
        unsafe { av_buffersink_get_time_base(self.sink) }
    }
    pub fn pull(&mut self) -> i32 {
        self.output.reset();
        unsafe { av_buffersink_get_frame(self.sink, self.output.0) }
    }
}

impl Filters {
    pub fn video_input(&mut self, frame: &Frame, time: AVRational) -> Result<()> {
        self.source = self.add_video(c"video", frame, time)?;
        Ok(())
    }
    fn add_video(
        &mut self,
        name: &CStr,
        frame: &Frame,
        time: AVRational,
    ) -> Result<*mut AVFilterContext> {
        unsafe {
            let input =
                avfilter_graph_alloc_filter(self.graph.0, definition(c"buffer")?, name.as_ptr());
            if input.is_null() {
                return Err("Cannot allocate video source".into());
            }
            let parameters = av_buffersrc_parameters_alloc();
            if parameters.is_null() {
                return Err("Cannot allocate video parameters".into());
            }
            let p = &mut *parameters;
            p.format = frame.format;
            p.width = frame.width;
            p.height = frame.height;
            p.time_base = time;
            p.sample_aspect_ratio = frame.sample_aspect_ratio;
            p.color_space = frame.colorspace;
            p.color_range = frame.color_range;
            #[cfg(av_src_chroma_location)]
            {
                p.chroma_location = frame.chroma_location;
            }
            #[cfg(av_src_alpha_mode)]
            {
                p.alpha_mode = frame.alpha_mode;
            }
            if !frame.hw_frames_ctx.is_null() {
                // av_buffersrc_parameters_set takes its own buffer reference.
                p.hw_frames_ctx = frame.hw_frames_ctx;
                if frame.colorspace == AVCOL_SPC_RGB {
                    p.frame_rate = AVRational {
                        num: time.den,
                        den: time.num,
                    };
                }
            }
            let rc = av_buffersrc_parameters_set(input, parameters);
            av_free(parameters.cast());
            check(rc, "Cannot set video parameters")?;
            check(
                avfilter_init_str(input, ptr::null()),
                "Cannot configure video source",
            )?;
            Ok(input)
        }
    }
    pub fn write(&mut self, frame: &Frame) -> Result<()> {
        unsafe {
            check(
                av_buffersrc_write_frame(self.source, frame.0),
                "Cannot write video frame",
            )
        }
    }
}

pub(super) struct Scaler(*mut SwsContext);
impl Drop for Scaler {
    fn drop(&mut self) {
        unsafe { sws_freeContext(self.0) }
    }
}
impl Scaler {
    pub fn new() -> Result<Self> {
        let p = unsafe { sws_alloc_context() };
        if p.is_null() {
            return Err("Cannot allocate pixel converter".into());
        }
        Ok(Self(p))
    }
    pub fn scale(&mut self, output: &mut Frame, input: &Frame) -> Result<()> {
        unsafe {
            check(
                sws_scale_frame(self.0, output.0, input.0),
                "Cannot convert pixels",
            )
        }
    }
}

impl Filters {
    /// Connect the input frames to a single device-local filter. The codec and
    /// the graph keep independent references to the negotiated output pool.
    pub(super) fn vulkan_nv12(frame: &Frame, codec: &mut Codec) -> Result<Self> {
        let filters = Self::convert_vulkan(frame, codec.time_base, AV_PIX_FMT_NV12)?;
        // SAFETY: The configured sink owns a valid pool. The codec keeps a
        // second reference for as long as the encoder may process packets.
        unsafe {
            codec.hw_frames_ctx = av_buffer_ref(av_buffersink_get_hw_frames_ctx(filters.sink));
            if codec.hw_frames_ctx.is_null() {
                return Err("Cannot retain the NV12 conversion pool".into());
            }
        }
        Ok(filters)
    }

    pub(super) fn convert_vulkan(
        frame: &Frame,
        time: AVRational,
        format: AVPixelFormat,
    ) -> Result<Self> {
        if frame.format != AV_PIX_FMT_VULKAN || frame.hw_frames_ctx.is_null() {
            return Err("Expected a GPU video frame".into());
        }
        let settings=match format {
            AV_PIX_FMT_NV12=>c"format=nv12:colorspace=bt709:color_primaries=bt709:color_trc=bt709:range=tv:dithering=none",
            AV_PIX_FMT_RGBA=>c"format=rgba:colorspace=gbr:range=pc:dithering=none",
            _=>return Err("Invalid video conversion format".into()),
        };
        let mut filters = Self::new()?;
        filters.video_input(frame, time)?;
        // SAFETY: All nodes belong to the graph, including on initialization
        // failure. The input and output pools must use the same Vulkan device.
        unsafe {
            let graph = filters.graph.0;
            let convert =
                avfilter_graph_alloc_filter(graph, definition(c"libplacebo")?, c"colors".as_ptr());
            if convert.is_null() {
                return Err("Cannot allocate libplacebo conversion".into());
            }
            let source = &*(*frame.hw_frames_ctx).data.cast::<AVHWFramesContext>();
            (*convert).hw_device_ctx = av_buffer_ref(source.device_ref);
            if (*convert).hw_device_ctx.is_null() {
                return Err("Cannot retain the video device".into());
            }
            check(
                avfilter_init_str(convert, settings.as_ptr()),
                "Initializing Vulkan color conversion",
            )?;
            check(
                avfilter_graph_create_filter(
                    &mut filters.sink,
                    definition(c"buffersink")?,
                    c"output".as_ptr(),
                    ptr::null(),
                    ptr::null_mut(),
                    graph,
                ),
                "Creating conversion sink",
            )?;
            check(
                avfilter_link(filters.source, 0, convert, 0),
                "Connecting Vulkan input",
            )?;
            check(
                avfilter_link(convert, 0, filters.sink, 0),
                "Connecting Vulkan output",
            )?;
            check(
                avfilter_graph_config(graph, ptr::null_mut()),
                "Configuring Vulkan converter",
            )?;
            let output = av_buffersink_get_hw_frames_ctx(filters.sink);
            if output.is_null() {
                return Err("Conversion did not produce hardware frames".into());
            }
            let pool = &*(*output).data.cast::<AVHWFramesContext>();
            if pool.format != AV_PIX_FMT_VULKAN
                || pool.sw_format != format
                || pool.width != frame.width
                || pool.height != frame.height
                || pool.device_ctx != source.device_ctx
            {
                return Err("Incompatible Vulkan video conversion pool".into());
            }
        }
        Ok(filters)
    }
}
