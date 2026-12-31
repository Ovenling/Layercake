//! Two-pass GIF encoding with a global palette. Store each unique source
//! once using lossless QOI and stream both passes with bounded memory.
use super::*;
pub(super) struct Frames {
    palette: Filters,
    frame: Frame,
    dir: tempfile::TempDir,
    holds: Vec<(i64, i64)>,
}
impl Frames {
    pub fn new(codec: &Codec) -> Result<Self> {
        let mut frame = Frame::new()?;
        frame.width = codec.width;
        frame.height = codec.height;
        frame.format = AV_PIX_FMT_BGRA;
        unsafe { check(av_frame_get_buffer(frame.0, 0), "Allocating GIF frame")? }
        let mut palette = Filters::new()?;
        palette.video_input(&frame, codec.time_base)?;
        palette.connect(c"buffersink", "palettegen=reserve_transparent=1")?;
        let dir = tempfile::tempdir().map_err(|e| e.to_string())?;
        stage("Building GIF palette", 0);
        Ok(Self {
            palette,
            frame,
            dir,
            holds: vec![],
        })
    }
    fn copy(frame: &mut Frame, pixels: &[u8]) -> Result<()> {
        unsafe {
            check(
                av_frame_make_writable(frame.0),
                "Allocating GIF source pixels",
            )?
        }
        let stride = frame.linesize[0] as usize;
        let width = frame.width as usize * 4;
        if pixels.len() != width * frame.height as usize || stride < width {
            return Err("Invalid GIF frame size".into());
        }
        for (y, row) in pixels.chunks_exact(width).enumerate() {
            unsafe { ptr::copy_nonoverlapping(row.as_ptr(), frame.data[0].add(y * stride), width) }
        }
        Ok(())
    }
    pub fn store(&mut self, image: &Raster, pts: i64, duration: i64) -> Result<()> {
        let mut bytes = image.rgba(false);
        for pixel in bytes.chunks_exact_mut(4) {
            pixel.swap(0, 2)
        }
        image::save_buffer_with_format(
            self.dir.path().join(format!("{pts}.qoi")),
            &bytes,
            image.w,
            image.h,
            image::ColorType::Rgba8,
            image::ImageFormat::Qoi,
        )
        .map_err(|e| e.to_string())?;
        self.holds.push((pts, duration));
        for n in pts..pts + duration {
            if n == pts {
                Self::copy(&mut self.frame, &bytes)?
            }
            self.frame.pts = n;
            self.frame.duration = 1;
            self.palette.write(&self.frame)?;
            let rc = self.palette.pull();
            if rc != AGAIN {
                return Err("GIF palette generation did not consume the source".into());
            }
        }
        Ok(())
    }
    pub fn encode(mut self, output: &mut Encoder) -> Result<()> {
        self.palette.push(None)?;
        check(self.palette.pull(), "Producing GIF palette")?;
        self.palette.output.pts = 0;
        stage("Building GIF palette", 100);
        let mut dither = Filters::new()?;
        dither.video_input(&self.frame, output.codec.time_base)?;
        dither.palette(
            "[in][palette]paletteuse=dither=sierra2_4a:alpha_threshold=128",
            &self.palette.output,
            output.codec.time_base,
        )?;
        let mut clock = Instant::now();
        let total = self.holds.last().map_or(0, |(n, d)| n + d);
        stage("Encoding GIF", 0);
        for (pts, duration) in self.holds {
            let input = image::open(self.dir.path().join(format!("{pts}.qoi")))
                .map_err(|e| e.to_string())?
                .into_rgba8();
            Self::copy(&mut self.frame, &input)?;
            for n in pts..pts + duration {
                self.frame.pts = n;
                self.frame.duration = 1;
                dither.write(&self.frame)?;
                check(dither.pull(), "Applying GIF palette")?;
                dither.output.duration = 1;
                output.send(Some(&dither.output))?;
                if elapsed(clock) > 200. || n + 1 == total {
                    stage(
                        "Encoding GIF",
                        ((n + 1) as f64 / total as f64 * 100.) as i32,
                    );
                    clock = Instant::now()
                }
            }
        }
        Ok(())
    }
}
