//! Headless EGL. Use a platform device when available, so the CLI never
//! needs an X server, window manager or a dummy desktop window.
use super::Result;
use libloading::Library;
use std::{
    collections::HashMap,
    ffi::{CStr, c_char, c_void},
    ptr,
    sync::{LazyLock, Mutex},
};

type Handle = *mut c_void;
type Proc = unsafe extern "system" fn(*const c_char) -> *const c_void;
type Platform = unsafe extern "system" fn(u32, Handle, *const i32) -> Handle;
type Devices = unsafe extern "system" fn(i32, *mut Handle, *mut i32) -> u32;
type Current = unsafe extern "system" fn(Handle, Handle, Handle, Handle) -> u32;
type Release = unsafe extern "system" fn(Handle, Handle) -> u32;
type Terminate = unsafe extern "system" fn(Handle) -> u32;

static DISPLAYS: LazyLock<Mutex<HashMap<usize, usize>>> =
    LazyLock::new(|| Mutex::new(HashMap::new()));
const NONE: i32 = 0x3038;

pub(super) struct Context {
    display: Handle,
    context: Handle,
    surface: Handle,
    current: Current,
    destroy: Release,
    free: Release,
    terminate: Terminate,
    get: Proc,
    _lib: Library,
}
impl Context {
    pub fn new() -> Result<Self> {
        let library = "libEGL.so.1";
        // SAFETY: all entry points have the EGL ABI and are used only while
        // the library is retained by this owner. The context is thread-local.
        unsafe {
            let lib = Library::new(library).map_err(|e| format!("Cannot load EGL: {e}"))?;
            macro_rules! symbol {
                ($name:literal,$ty:ty) => {
                    *lib.get::<$ty>(concat!($name, "\0").as_bytes())
                        .map_err(|e| e.to_string())?
                };
            }
            let get = symbol!("eglGetProcAddress", Proc);
            let default_display =
                symbol!("eglGetDisplay", unsafe extern "system" fn(Handle) -> Handle);
            let init = symbol!(
                "eglInitialize",
                unsafe extern "system" fn(Handle, *mut i32, *mut i32) -> u32
            );
            let choose = symbol!(
                "eglChooseConfig",
                unsafe extern "system" fn(Handle, *const i32, *mut Handle, i32, *mut i32) -> u32
            );
            let bind = symbol!("eglBindAPI", unsafe extern "system" fn(u32) -> u32);
            let create = symbol!(
                "eglCreateContext",
                unsafe extern "system" fn(Handle, Handle, Handle, *const i32) -> Handle
            );
            let pbuffer = symbol!(
                "eglCreatePbufferSurface",
                unsafe extern "system" fn(Handle, Handle, *const i32) -> Handle
            );
            let current = symbol!("eglMakeCurrent", Current);
            let destroy = symbol!("eglDestroyContext", Release);
            let free = symbol!("eglDestroySurface", Release);
            let terminate = symbol!("eglTerminate", Terminate);
            let mut choices = Vec::new();
            let null = ptr::null_mut();
            let platform = get(c"eglGetPlatformDisplayEXT".as_ptr());
            if !platform.is_null() {
                let platform: Platform = std::mem::transmute(platform);
                let query = get(c"eglQueryDevicesEXT".as_ptr());
                if !query.is_null() && std::env::var("LIBGL_ALWAYS_SOFTWARE").as_deref() != Ok("1")
                {
                    let query: Devices = std::mem::transmute(query);
                    let mut devices = [null; 16];
                    let mut found = 0;
                    if query(devices.len() as i32, devices.as_mut_ptr(), &mut found) != 0 {
                        for device in devices.into_iter().take(found as usize) {
                            choices.push(platform(0x313f, device, ptr::null()));
                        }
                    }
                }
                choices.push(platform(0x31dd, null, ptr::null()));
            }
            choices.push(default_display(null));
            for display in choices {
                if display.is_null() {
                    continue;
                }
                let mut displays = DISPLAYS.lock().unwrap_or_else(|e| e.into_inner());
                if init(display, ptr::null_mut(), ptr::null_mut()) == 0 {
                    continue;
                }
                let mut config = null;
                let mut count = 0;
                let attrs = [0x3033, 1, 0x3040, 8, 0x3024, 8, 0x3023, 8, 0x3022, 8, NONE];
                if bind(0x30a2) != 0
                    && choose(display, attrs.as_ptr(), &mut config, 1, &mut count) != 0
                    && count > 0
                {
                    let settings = [0x3098, 4, 0x30fb, 4, 0x30fd, 1, NONE];
                    let context = create(display, config, null, settings.as_ptr());
                    if !context.is_null() {
                        let mut surface = null;
                        if current(display, null, null, context) == 0 {
                            surface =
                                pbuffer(display, config, [0x3057, 1, 0x3056, 1, NONE].as_ptr());
                        }
                        if current(display, surface, surface, context) != 0 {
                            *displays.entry(display as usize).or_default() += 1;
                            return Ok(Self {
                                display,
                                context,
                                surface,
                                current,
                                destroy,
                                free,
                                terminate,
                                get,
                                _lib: lib,
                            });
                        }
                        if !surface.is_null() {
                            free(display, surface);
                        }
                        destroy(display, context);
                    }
                }
                if !displays.contains_key(&(display as usize)) {
                    terminate(display);
                }
            }
        }
        Err("Cannot create an EGL desktop OpenGL 4.4 context".into())
    }
    pub fn address(&self, name: &CStr) -> *const c_void {
        unsafe { (self.get)(name.as_ptr()) }
    }
    pub fn activate(&self) -> Result<()> {
        let rc = unsafe { (self.current)(self.display, self.surface, self.surface, self.context) };
        if rc != 0 {
            Ok(())
        } else {
            Err("Cannot make the OpenGL context current".into())
        }
    }
}
impl Drop for Context {
    fn drop(&mut self) {
        let mut displays = DISPLAYS.lock().unwrap_or_else(|e| e.into_inner());
        unsafe {
            let null = ptr::null_mut();
            (self.current)(self.display, null, null, null);
            (self.destroy)(self.display, self.context);
            if !self.surface.is_null() {
                (self.free)(self.display, self.surface);
            }
            // Concurrent render workers may share the display. Do not
            // terminate it while another context still owns a reference.
            let key = self.display as usize;
            if let Some(count) = displays.get_mut(&key) {
                *count -= 1;
                if *count == 0 {
                    displays.remove(&key);
                    (self.terminate)(self.display);
                }
            }
        }
    }
}
