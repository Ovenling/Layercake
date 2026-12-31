//! Native file pickers and launch services belong to the desktop client.
//! The render worker never opens a window, a URL, or an audio device.
use rfd::FileDialog;
use std::{
    io,
    path::{Path, PathBuf},
};

fn filter(kind: &str) -> Option<(&'static str, &'static [&'static str])> {
    match kind {
        "lua" => Some(("Lua compositions", &["lua"])),
        "image" => Some((
            "Images",
            &[
                "png", "jpg", "jpeg", "jxl", "webp", "avif", "svg", "gif", "bmp", "tiff",
            ],
        )),
        "video" => Some(("Videos", &["mp4", "mkv", "mov", "webm", "avi"])),
        "audio" => Some((
            "Audio",
            &["wav", "mp3", "flac", "ogg", "opus", "m4a", "aac"],
        )),
        "font" => Some(("Fonts", &["ttf", "otf", "ttc"])),
        _ => None,
    }
}

pub fn dialog(kind: &str) -> Option<PathBuf> {
    let title = if kind == "lua" {
        "Open motion composition"
    } else {
        "Open file"
    };
    let mut picker = FileDialog::new().set_title(title);
    if let Some((label, extensions)) = filter(kind) {
        picker = picker.add_filter(label, extensions);
    }
    picker.add_filter("All files", &["*"]).pick_file()
}

pub fn destination(path: &Path, folder: bool) -> Option<PathBuf> {
    let mut picker = FileDialog::new();
    if let Some(directory) = path.parent().filter(|p| p.is_dir()) {
        picker = picker.set_directory(directory);
    }
    if folder {
        return picker
            .set_title("Choose an empty frame directory")
            .pick_folder();
    }
    if let Some(name) = path.file_name() {
        picker = picker.set_file_name(name.to_string_lossy());
    }
    picker.set_title("Export composition").save_file()
}

/// Only open absolute filesystem paths. Do not pass file names through a shell.
pub fn open(path: &Path) -> io::Result<()> {
    let path = std::path::absolute(path)?;
    path.metadata()?;
    open_path(&path)
}

#[cfg(not(windows))]
fn open_path(path: &Path) -> io::Result<()> {
    use std::process::{Command, Stdio};
    let program = if cfg!(target_os = "macos") {
        "open"
    } else {
        "xdg-open"
    };
    let status = Command::new(program)
        .arg(path)
        .stdin(Stdio::null())
        .status()?;
    if status.success() {
        Ok(())
    } else {
        Err(io::Error::other(format!("{program} exited with {status}")))
    }
}

#[cfg(windows)]
fn open_path(path: &Path) -> io::Result<()> {
    use std::{os::windows::ffi::OsStrExt, ptr};
    use windows_sys::Win32::UI::{Shell::ShellExecuteW, WindowsAndMessaging::SW_SHOWNORMAL};
    let file: Vec<u16> = path.as_os_str().encode_wide().chain([0]).collect();
    // SAFETY: the path is NUL terminated and remains valid for the whole
    // call. Null optional arguments select the registered default handler.
    let result = unsafe {
        ShellExecuteW(
            ptr::null_mut(),
            ptr::null(),
            file.as_ptr(),
            ptr::null(),
            ptr::null(),
            SW_SHOWNORMAL,
        )
    };
    if result as isize > 32 {
        Ok(())
    } else {
        Err(io::Error::other(format!(
            "Windows could not open the file (code {})",
            result as isize
        )))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn picker_types_and_missing_exports() {
        assert_eq!(filter("lua").unwrap().1, ["lua"]);
        for (kind, extension) in [
            ("image", "jxl"),
            ("video", "webm"),
            ("audio", "opus"),
            ("font", "otf"),
        ] {
            assert!(filter(kind).unwrap().1.contains(&extension));
        }
        let dir = tempfile::tempdir().unwrap();
        assert_eq!(
            open(&dir.path().join("missing.mp4")).unwrap_err().kind(),
            io::ErrorKind::NotFound
        );
    }
}
