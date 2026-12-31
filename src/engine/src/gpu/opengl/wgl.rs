//! The Windows display driver provides desktop OpenGL through WGL. Use an
//! invisible window only to select the pixel format. Every draw targets an FBO.
use super::Result;
use std::{
    ffi::{CStr, c_void},
    ptr::{null, null_mut},
};
use windows_sys::{
    Win32::{
        Foundation::{HMODULE, HWND},
        Graphics::{
            Gdi::{GetDC, HDC, ReleaseDC},
            OpenGL::{
                ChoosePixelFormat, HGLRC, PFD_DRAW_TO_WINDOW, PFD_SUPPORT_OPENGL, PFD_TYPE_RGBA,
                PIXELFORMATDESCRIPTOR, SetPixelFormat, wglCreateContext, wglDeleteContext,
                wglGetCurrentContext, wglGetProcAddress, wglMakeCurrent,
            },
        },
        System::LibraryLoader::{GetModuleHandleW, GetProcAddress},
        UI::WindowsAndMessaging::{CreateWindowExW, DestroyWindow, WS_POPUP},
    },
    core::w,
};

type CreateContext = unsafe extern "system" fn(HDC, HGLRC, *const i32) -> HGLRC;

pub(super) struct Context {
    window: HWND,
    dc: HDC,
    context: HGLRC,
    library: HMODULE,
}

impl Context {
    pub fn new() -> Result<Self> {
        // SAFETY: The window is private to this thread. The handles are
        // released in reverse order on every return, including partial setup.
        unsafe {
            let window = CreateWindowExW(
                0,
                w!("STATIC"),
                null(),
                WS_POPUP,
                0,
                0,
                1,
                1,
                null_mut(),
                null_mut(),
                null_mut(),
                null(),
            );
            if window.is_null() {
                return Err("Cannot create an offscreen OpenGL window".into());
            }
            let mut surface = Self {
                window,
                dc: GetDC(window),
                context: null_mut(),
                // Already loaded by the statically imported WGL functions.
                library: GetModuleHandleW(w!("opengl32.dll")),
            };
            if surface.dc.is_null() || surface.library.is_null() {
                return Err("Cannot initialize the Windows OpenGL driver".into());
            }
            let format = PIXELFORMATDESCRIPTOR {
                nSize: size_of::<PIXELFORMATDESCRIPTOR>() as u16,
                nVersion: 1,
                dwFlags: PFD_DRAW_TO_WINDOW | PFD_SUPPORT_OPENGL,
                iPixelType: PFD_TYPE_RGBA,
                cColorBits: 32,
                cAlphaBits: 8,
                ..Default::default()
            };
            let index = ChoosePixelFormat(surface.dc, &format);
            if index == 0 || SetPixelFormat(surface.dc, index, &format) == 0 {
                return Err("Cannot select an OpenGL pixel format".into());
            }
            // One temporary context is needed to load the versioned constructor.
            surface.context = wglCreateContext(surface.dc);
            if surface.context.is_null() {
                return Err("Cannot create the initial OpenGL context".into());
            }
            surface.activate()?;
            let create = surface.address(c"wglCreateContextAttribsARB");
            if create.is_null() {
                return Err("This Windows display driver does not support OpenGL 4.4".into());
            }
            let create: CreateContext = std::mem::transmute(create);
            // WGL_CONTEXT_MAJOR_VERSION_ARB, MINOR_VERSION_ARB, PROFILE_MASK_ARB.
            let attrs = [0x2091, 4, 0x2092, 4, 0x9126, 1, 0];
            let core = create(surface.dc, null_mut(), attrs.as_ptr());
            if core.is_null() {
                return Err("Cannot create a desktop OpenGL 4.4 core context".into());
            }
            wglMakeCurrent(null_mut(), null_mut());
            wglDeleteContext(surface.context);
            surface.context = core;
            surface.activate()?;
            Ok(surface)
        }
    }

    pub fn address(&self, name: &CStr) -> *const c_void {
        // SAFETY: The driver and opengl32 stay loaded for the context's lifetime.
        // Some drivers return small sentinel values for unrecognized symbols.
        unsafe {
            let name = name.as_ptr().cast();
            if let Some(proc) = wglGetProcAddress(name) {
                let ptr = proc as *const c_void;
                if !matches!(ptr as usize, 0..=3 | usize::MAX) {
                    return ptr;
                }
            }
            // OpenGL 1.1 entry points are exported by the system DLL.
            GetProcAddress(self.library, name).map_or(null(), |p| p as *const c_void)
        }
    }

    pub fn activate(&self) -> Result<()> {
        // SAFETY: Both handles are owned by this context on the calling thread.
        if unsafe { wglMakeCurrent(self.dc, self.context) } == 0 {
            return Err("Cannot make the OpenGL context current".into());
        }
        Ok(())
    }
}

impl Drop for Context {
    fn drop(&mut self) {
        // SAFETY: Only release the initialized handles owned by this surface.
        unsafe {
            if !self.context.is_null() {
                if wglGetCurrentContext() == self.context {
                    wglMakeCurrent(null_mut(), null_mut());
                }
                wglDeleteContext(self.context);
            }
            if !self.dc.is_null() {
                ReleaseDC(self.window, self.dc);
            }
            DestroyWindow(self.window);
        }
    }
}
