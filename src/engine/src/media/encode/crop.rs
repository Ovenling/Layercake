//! Encoders may require larger coded dimensions than the authored frame.
//! Signal the visible window in both global headers and in-band SPS units.
use super::*;

pub(super) struct Crop {
    filter: *mut AVBSFContext,
    width: i32,
    height: i32,
}

impl Drop for Crop {
    fn drop(&mut self) {
        unsafe { av_bsf_free(&mut self.filter) }
    }
}

impl Crop {
    pub fn new(codec: &Codec, w: u32, h: u32) -> Result<Option<Self>> {
        let width = w as i32;
        let height = h as i32;
        if (width, height) == (codec.width, codec.height) {
            return Ok(None);
        }
        let name = match codec.codec_id {
            AV_CODEC_ID_HEVC => c"hevc_metadata",
            AV_CODEC_ID_H264 => c"h264_metadata",
            _ => return Err("Unexpected padded video format".into()),
        };
        // SAFETY: the filter owns its parameter copies. Both metadata filters
        // are synchronous, with one output packet per input packet.
        unsafe {
            let definition = av_bsf_get_by_name(name.as_ptr());
            if definition.is_null() {
                return Err(format!("Missing FFmpeg filter {name:?}"));
            }
            let mut filter = ptr::null_mut();
            check(
                av_bsf_alloc(definition, &mut filter),
                "Creating video crop filter",
            )?;
            let crop = Self {
                filter,
                width,
                height,
            };
            (*filter).time_base_in = codec.time_base;
            check(
                avcodec_parameters_from_context((*filter).par_in, codec.0),
                "Copying coded video parameters",
            )?;
            for (key, amount) in [
                (c"crop_right", codec.width - width),
                (c"crop_bottom", codec.height - height),
            ] {
                check(
                    av_opt_set_int((*filter).priv_data, key.as_ptr(), amount.into(), 0),
                    "Setting visible video region",
                )?;
            }
            check(av_bsf_init(filter), "Configuring video crop filter")?;
            Ok(Some(crop))
        }
    }
    pub fn configure_stream(&self, params: *mut AVCodecParameters) -> Result<()> {
        unsafe {
            check(
                avcodec_parameters_copy(params, (*self.filter).par_out),
                "Copying cropped video parameters",
            )?;
            (*params).width = self.width;
            (*params).height = self.height;
        }
        Ok(())
    }
    pub fn apply(&self, packet: &mut Packet) -> Result<()> {
        unsafe {
            check(
                av_bsf_send_packet(self.filter, packet.0),
                "Sending coded video for cropping",
            )?;
            check(
                av_bsf_receive_packet(self.filter, packet.0),
                "Cropping video packet",
            )
        }
    }
}
