//! Desktop OpenGL implementation of the shared dispatch list.
#[cfg(not(windows))]
#[path = "opengl/egl.rs"]
mod platform;
#[cfg(windows)]
#[path = "opengl/wgl.rs"]
mod platform;
use super::*;
use glow::{
    self as gl, Context, HasContext, NativeBuffer, NativeFramebuffer, NativeProgram, NativeTexture,
    NativeVertexArray,
};

enum Surface {
    Image(NativeTexture, u32, u32, Format),
    Store(NativeBuffer),
}
impl Surface {
    fn matches(&self, w: u32, h: u32, format: Format) -> bool {
        match *self {
            Self::Image(_, x, y, f) => x == w && y == h && f == format,
            Self::Store(_) => format == Format::Buffer,
        }
    }
    fn free(self, gl: &Context) {
        unsafe {
            match self {
                Self::Image(t, ..) => gl.delete_texture(t),
                Self::Store(b) => gl.delete_buffer(b),
            }
        }
    }
}
pub(super) struct Device {
    gl: Context,
    surface: platform::Context,
    vao: NativeVertexArray,
    fbo: NativeFramebuffer,
    ubo: NativeBuffer,
    programs: HashMap<u64, Compiled<NativeProgram>>,
    resources: Vec<Surface>,
    uploaded: HashMap<usize, std::sync::Weak<Vec<u32>>>,
}
fn internal(format: Format) -> u32 {
    match format {
        Format::Bgra => gl::RGBA8,
        Format::Half => gl::RGBA16F,
        Format::Float => gl::RGBA32F,
        Format::Uint => gl::RGBA32UI,
        Format::Head => gl::R32UI,
        Format::Buffer => unreachable!(),
    }
}
fn check(gl: &Context, what: &str) -> Result<()> {
    let error = unsafe { gl.get_error() };
    if error != gl::NO_ERROR {
        Err(format!("OpenGL error 0x{error:04x} while {what}"))
    } else {
        Ok(())
    }
}
fn allocate(gl: &Context, w: u32, h: u32, format: Format) -> Result<Surface> {
    if format == Format::Buffer {
        return Ok(Surface::Store(unsafe { gl.create_buffer()? }));
    }
    let filter = if format == Format::Bgra {
        gl::LINEAR
    } else {
        gl::NEAREST
    };
    unsafe {
        let t = gl.create_texture()?;
        gl.bind_texture(gl::TEXTURE_2D, Some(t));
        gl.tex_storage_2d(gl::TEXTURE_2D, 1, internal(format), w as i32, h as i32);
        for key in [gl::TEXTURE_MIN_FILTER, gl::TEXTURE_MAG_FILTER] {
            gl.tex_parameter_i32(gl::TEXTURE_2D, key, filter as i32)
        }
        for key in [gl::TEXTURE_WRAP_S, gl::TEXTURE_WRAP_T] {
            gl.tex_parameter_i32(gl::TEXTURE_2D, key, gl::CLAMP_TO_EDGE as i32)
        }
        if let Err(e) = check(gl, "allocating texture") {
            gl.delete_texture(t);
            return Err(e);
        }
        Ok(Surface::Image(t, w, h, format))
    }
}
fn program(gl: &Context, shader: &Program) -> Result<NativeProgram> {
    unsafe {
        let p = gl.create_program()?;
        let compile = |kind, src: &str| -> Result<()> {
            let s = gl.create_shader(kind)?;
            gl.shader_source(s, src);
            gl.compile_shader(s);
            if !gl.get_shader_compile_status(s) {
                let log = gl.get_shader_info_log(s);
                gl.delete_shader(s);
                return Err(format!("OpenGL failed to compile {}: {log}", shader.name));
            }
            gl.attach_shader(p, s);
            gl.delete_shader(s);
            Ok(())
        };
        let built = if shader.compute {
            compile(gl::COMPUTE_SHADER, &shader.source)
        } else {
            compile(
                gl::VERTEX_SHADER,
                &VERTEX.replace("gl_VertexIndex", "gl_VertexID"),
            )
            .and_then(|_| compile(gl::FRAGMENT_SHADER, &shader.source))
        };
        if let Err(e) = built {
            gl.delete_program(p);
            return Err(e);
        }
        gl.link_program(p);
        if !gl.get_program_link_status(p) {
            let log = gl.get_program_info_log(p);
            gl.delete_program(p);
            return Err(format!("OpenGL failed to link {}: {log}", shader.name));
        }
        Ok(p)
    }
}

impl Device {
    pub fn new() -> Result<Self> {
        let surface = platform::Context::new()?;
        unsafe {
            let gl = Context::from_loader_function_cstr(|name| surface.address(name));
            let vao = gl.create_vertex_array()?;
            let fbo = gl.create_framebuffer()?;
            let ubo = gl.create_buffer()?;
            gl.disable(gl::DITHER);
            gl.disable(gl::BLEND);
            gl.bind_vertex_array(Some(vao));
            gl.bind_framebuffer(gl::FRAMEBUFFER, Some(fbo));
            check(&gl, "creating offscreen renderer")?;
            Ok(Self {
                gl,
                surface,
                vao,
                fbo,
                ubo,
                programs: HashMap::new(),
                resources: vec![],
                uploaded: HashMap::new(),
            })
        }
    }
    fn reserve(&mut self, slot: usize, w: u32, h: u32, format: Format) -> Result<()> {
        if self
            .resources
            .get(slot)
            .is_some_and(|s| s.matches(w, h, format))
        {
            return Ok(());
        }
        let next = allocate(&self.gl, w, h, format)?;
        self.uploaded.remove(&slot);
        if let Some(resource) = self.resources.get_mut(slot) {
            std::mem::replace(resource, next).free(&self.gl)
        } else {
            self.resources.push(next)
        }
        Ok(())
    }

    fn upload(&mut self, slot: usize, plane: &Plane) -> Result<()> {
        self.reserve(slot, plane.w, plane.h, plane.format)?;
        let gl = &self.gl;
        // SAFETY: the current context owns this surface. Every plane was
        // sized before its corresponding raster or storage vector was built.
        unsafe {
            match self.resources[slot] {
                Surface::Image(texture, w, h, _) => {
                    if let Some(data) = &plane.pixels {
                        let key = data.identity();
                        if self.uploaded.get(&slot).is_some_and(|old| old.ptr_eq(&key)) {
                            return Ok(());
                        }
                        gl.bind_texture(gl::TEXTURE_2D, Some(texture));
                        gl.tex_sub_image_2d(
                            gl::TEXTURE_2D,
                            0,
                            0,
                            0,
                            w as i32,
                            h as i32,
                            gl::BGRA,
                            gl::UNSIGNED_BYTE,
                            gl::PixelUnpackData::Slice(Some(data.bytes())),
                        );
                        check(gl, "uploading pixels")?;
                        self.uploaded.insert(slot, key);
                    } else {
                        self.uploaded.remove(&slot);
                    }
                }
                Surface::Store(buffer) => {
                    gl.bind_buffer(gl::SHADER_STORAGE_BUFFER, Some(buffer));
                    gl.buffer_data_u8_slice(
                        gl::SHADER_STORAGE_BUFFER,
                        bytemuck::cast_slice(&plane.buffer),
                        gl::DYNAMIC_DRAW,
                    );
                }
            }
        }
        check(gl, "preparing shader inputs")
    }

    fn execute(&mut self, job: &Job, inputs: &[usize], target: usize) -> Result<()> {
        let wide = job.passes.first().is_some_and(|p| p.shader.additive());
        self.reserve(
            target,
            job.w,
            job.h,
            if wide { Format::Half } else { Format::Bgra },
        )?;
        self.uploaded.remove(&target);
        let gl = &self.gl;
        // SAFETY: the target is distinct from every input to this job. The
        // framebuffer remains bound to this private context until readback.
        unsafe {
            let Surface::Image(texture, ..) = self.resources[target] else {
                unreachable!()
            };
            gl.framebuffer_texture_2d(
                gl::FRAMEBUFFER,
                gl::COLOR_ATTACHMENT0,
                gl::TEXTURE_2D,
                Some(texture),
                0,
            );
            if gl.check_framebuffer_status(gl::FRAMEBUFFER) != gl::FRAMEBUFFER_COMPLETE {
                return Err("Incomplete OpenGL framebuffer".into());
            }
            gl.viewport(0, 0, job.w as i32, job.h as i32);
            gl.disable(gl::SCISSOR_TEST);
            gl.clear_color(0., 0., 0., if job.opaque { 1. } else { 0. });
            gl.clear(gl::COLOR_BUFFER_BIT);
        }
        for pass in &job.passes {
            let key = pass.shader.id;
            if let std::collections::hash_map::Entry::Vacant(next) = self.programs.entry(key) {
                next.insert(Compiled::new(&pass.shader, program(gl, &pass.shader)?));
            }
            unsafe {
                gl.use_program(Some(self.programs[&key].object));
                for (&id, &kind) in &pass.shader.layout.bindings {
                    if kind == Kind::Uniform {
                        gl.bind_buffer(gl::UNIFORM_BUFFER, Some(self.ubo));
                        gl.buffer_data_u8_slice(gl::UNIFORM_BUFFER, &pass.uniform, gl::STREAM_DRAW);
                        gl.bind_buffer_base(gl::UNIFORM_BUFFER, id, Some(self.ubo));
                        continue;
                    }
                    match (kind, &self.resources[inputs[pass.bindings[&id]]]) {
                        (Kind::Storage, Surface::Store(buffer)) => {
                            gl.bind_buffer_base(gl::SHADER_STORAGE_BUFFER, id, Some(*buffer))
                        }
                        (Kind::Image, Surface::Image(t, _, _, format)) => gl.bind_image_texture(
                            id,
                            Some(*t),
                            0,
                            false,
                            0,
                            gl::READ_WRITE,
                            internal(*format),
                        ),
                        (Kind::Sampled, Surface::Image(t, ..)) => {
                            gl.active_texture(gl::TEXTURE0 + id);
                            gl.bind_texture(gl::TEXTURE_2D, Some(*t));
                        }
                        _ => return Err("Unsupported OpenGL resource binding".into()),
                    }
                }
                if pass.shader.compute {
                    gl.dispatch_compute(pass.groups[0], pass.groups[1], 1);
                    gl.memory_barrier(
                        gl::SHADER_IMAGE_ACCESS_BARRIER_BIT
                            | gl::TEXTURE_FETCH_BARRIER_BIT
                            | gl::SHADER_STORAGE_BARRIER_BIT,
                    );
                } else {
                    if pass.shader.additive() || pass.shader.source_over() {
                        gl.enable(gl::BLEND);
                        gl.blend_func(
                            gl::ONE,
                            if pass.shader.additive() {
                                gl::ONE
                            } else {
                                gl::ONE_MINUS_SRC_ALPHA
                            },
                        );
                    } else {
                        gl.disable(gl::BLEND)
                    }
                    if let Some([x, y, w, h]) = pass.scissor {
                        gl.enable(gl::SCISSOR_TEST);
                        gl.scissor(x as i32, y as i32, w as i32, h as i32);
                    } else {
                        gl.disable(gl::SCISSOR_TEST)
                    }
                    gl.draw_arrays(gl::TRIANGLES, 0, 3)
                }
            }
            check(gl, &pass.shader.name)?;
        }
        Ok(())
    }
    pub fn render(&mut self, job: &Job) -> Result<Raster> {
        self.pixels(std::slice::from_ref(job))
    }
    pub fn render_batch(&mut self, batch: &Batch) -> Result<Raster> {
        self.pixels(&batch.jobs)
    }
    pub(super) fn program_count(&self) -> usize {
        self.programs.len()
    }
    fn draw(&mut self, jobs: &[Job]) -> Result<(u32, u32)> {
        self.surface.activate()?;
        self.programs.retain(|_, compiled| {
            if compiled.live() {
                return true;
            }
            // SAFETY: the owning context is current. GL defers destruction
            // until the last outstanding command using this program finishes.
            unsafe { self.gl.delete_program(compiled.object) }
            false
        });
        let mut targets = Vec::with_capacity(jobs.len());
        let mut next = 0;
        for job in jobs {
            let mut inputs = Vec::with_capacity(job.planes.len());
            for plane in &job.planes {
                if let Some(index) = plane.input {
                    inputs.push(*targets.get(index).ok_or("Invalid shader input order")?);
                } else {
                    self.upload(next, plane)?;
                    inputs.push(next);
                    next += 1;
                }
            }
            self.execute(job, &inputs, next)?;
            targets.push(next);
            next += 1;
        }
        self.uploaded.retain(|slot, _| *slot < next);
        for old in self.resources.drain(next..) {
            old.free(&self.gl)
        }
        let job = jobs.last().ok_or("Empty OpenGL batch")?;
        Ok((job.w, job.h))
    }
    fn pixels(&mut self, jobs: &[Job]) -> Result<Raster> {
        let (w, h) = self.draw(jobs)?;
        let gl = &self.gl;
        let mut output = Raster::new(w, h);
        // Both the first input row and the first framebuffer row are y=0.
        // The GL lower-left origin therefore requires no CPU vertical flip.
        unsafe {
            gl.read_pixels(
                0,
                0,
                w as i32,
                h as i32,
                gl::BGRA,
                gl::UNSIGNED_BYTE,
                gl::PixelPackData::Slice(Some(output.bytes_mut())),
            )
        }
        check(gl, "reading pixels")?;
        Ok(output)
    }
}
impl Drop for Device {
    fn drop(&mut self) {
        if self.surface.activate().is_err() {
            return;
        }
        unsafe {
            self.gl.use_program(None);
            for (_, program) in self.programs.drain() {
                self.gl.delete_program(program.object)
            }
            self.gl.delete_buffer(self.ubo);
            self.gl.delete_vertex_array(self.vao);
            self.gl.delete_framebuffer(self.fbo);
            for resource in self.resources.drain(..) {
                resource.free(&self.gl)
            }
        }
    }
}

/// The framebuffer can be reused as soon as GL has recorded a transfer to
/// a pixel pack buffer. Delay the blocking host copy until its turn in the
/// presentation order. All GL calls stay on the owning thread.
pub(super) struct Readbacks {
    device: Device,
    buffers: Vec<NativeBuffer>,
    idle: Vec<NativeBuffer>,
    pending: std::collections::VecDeque<(NativeBuffer, u32, u32)>,
}
impl Readbacks {
    pub(super) fn new() -> Result<Self> {
        Ok(Self {
            device: Device::new()?,
            buffers: vec![],
            idle: vec![],
            pending: Default::default(),
        })
    }
    pub(super) fn submit(&mut self, batch: &Batch) -> Result<()> {
        let (w, h) = self.device.draw(&batch.jobs)?;
        let gl = &self.device.gl;
        // SAFETY: draw made the owning context and framebuffer current.
        // The validated surface fits into a signed GL buffer size. No buffer
        // returns to the idle list until its full contents have been copied.
        unsafe {
            let pack = match self.idle.pop() {
                Some(pack) => pack,
                None => {
                    let pack = gl.create_buffer()?;
                    self.buffers.push(pack);
                    pack
                }
            };
            gl.bind_buffer(gl::PIXEL_PACK_BUFFER, Some(pack));
            gl.buffer_data_size(gl::PIXEL_PACK_BUFFER, (w * h * 4) as i32, gl::STREAM_READ);
            gl.read_pixels(
                0,
                0,
                w as i32,
                h as i32,
                gl::BGRA,
                gl::UNSIGNED_BYTE,
                gl::PixelPackData::BufferOffset(0),
            );
            gl.bind_buffer(gl::PIXEL_PACK_BUFFER, None);
            gl.flush();
            check(gl, "queueing pixel readback")?;
            self.pending.push_back((pack, w, h));
        }
        Ok(())
    }
    pub(super) fn read(&mut self) -> Result<Raster> {
        self.device.surface.activate()?;
        let (pack, w, h) = self
            .pending
            .pop_front()
            .ok_or("Missing OpenGL submission")?;
        let mut out = Raster::new(w, h);
        let gl = &self.device.gl;
        // SAFETY: buffer, format and dimensions come from the same draw.
        // GL synchronizes this copy with the pending pixel transfer.
        unsafe {
            gl.bind_buffer(gl::PIXEL_PACK_BUFFER, Some(pack));
            gl.get_buffer_sub_data(gl::PIXEL_PACK_BUFFER, 0, out.bytes_mut());
            gl.bind_buffer(gl::PIXEL_PACK_BUFFER, None);
            check(gl, "reading a pixel pack buffer")?;
        }
        self.idle.push(pack);
        Ok(out)
    }
}
impl Drop for Readbacks {
    fn drop(&mut self) {
        if self.device.surface.activate().is_ok() {
            // SAFETY: the registry owns every buffer exactly once, including
            // buffers in pending transfers when a render is cancelled.
            for buffer in self.buffers.drain(..) {
                unsafe { self.device.gl.delete_buffer(buffer) }
            }
        }
    }
}
