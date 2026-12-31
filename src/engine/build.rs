//! Bind to the exact FFmpeg headers that go with the linked libraries. This
//! keeps library layout and version differences out of the Rust sources.
#[cfg(feature = "native")]
fn main() {
    use std::{env, path::PathBuf};
    println!("cargo:rerun-if-changed=build.rs");
    if env::var("CARGO_CFG_TARGET_OS").unwrap() == "linux" {
        pkg_config::Config::new()
            .probe("fontconfig")
            .expect("fontconfig");
    }
    // Queue flags and buffer-source metadata vary across FFmpeg releases.
    // Inspect the actual fields so distribution backports work too.
    #[derive(Debug)]
    struct NativeFields;
    impl bindgen::callbacks::ParseCallbacks for NativeFields {
        fn field_visibility(
            &self,
            field: bindgen::callbacks::FieldInfo<'_>,
        ) -> Option<bindgen::FieldVisibilityKind> {
            match (field.type_name, field.field_name) {
                ("AVVulkanDeviceContext", "queue_flags") => {
                    println!("cargo:rustc-cfg=av_vulkan_queue_flags")
                }
                ("AVBufferSrcParameters", "chroma_location") => {
                    println!("cargo:rustc-cfg=av_src_chroma_location")
                }
                ("AVBufferSrcParameters", "alpha_mode") => {
                    println!("cargo:rustc-cfg=av_src_alpha_mode")
                }
                _ => {}
            }
            None
        }
    }
    println!("cargo:rustc-check-cfg=cfg(av_vulkan_queue_flags)");
    println!("cargo:rustc-check-cfg=cfg(av_src_chroma_location)");
    println!("cargo:rustc-check-cfg=cfg(av_src_alpha_mode)");
    let mut av = bindgen::Builder::default()
        .parse_callbacks(Box::new(NativeFields))
        .header_contents(
            "av.h",
            "
#include <libavcodec/avcodec.h>
#include <libavcodec/bsf.h>
#include <libavformat/avformat.h>
#include <libavutil/avutil.h>
#include <libavutil/channel_layout.h>
#include <libavutil/error.h>
#include <libavutil/display.h>
#include <libavutil/avstring.h>
#include <libavutil/pixdesc.h>
#include <libavutil/audio_fifo.h>
#include <libavutil/imgutils.h>
#include <libavutil/opt.h>
#include <libavutil/hwcontext.h>
#include <libavutil/hwcontext_vulkan.h>
#include <libswresample/swresample.h>
#include <libswscale/swscale.h>
#include <libavfilter/avfilter.h>
#include <libavfilter/buffersrc.h>
#include <libavfilter/buffersink.h>
",
        )
        .allowlist_type("AV.*|Sws.*|Swr.*")
        .allowlist_var("AV.*|SWS_.*|FF_.*")
        .allowlist_function("av.*|sws_.*|swr_.*|sw(scale|resample)_(configuration|license)")
        .layout_tests(false)
        .generate_comments(false)
        .prepend_enum_name(false)
        .derive_debug(false)
        .formatter(bindgen::Formatter::None);
    // Native UCRT64 libclang does not always discover its built-in headers
    // when loaded as a DLL. Ask the matching compiler for their location.
    if cfg!(windows) && env::var("CARGO_CFG_TARGET_OS").unwrap() == "windows" {
        println!("cargo:rerun-if-env-changed=CLANG_PATH");
        let compiler = env::var_os("CLANG_PATH").unwrap_or_else(|| "clang".into());
        let resource = std::process::Command::new(compiler)
            .arg("--print-resource-dir")
            .output()
            .expect("UCRT64 clang is required for bindgen");
        assert!(
            resource.status.success(),
            "Could not find the Clang resource directory"
        );
        let resource = String::from_utf8(resource.stdout).expect("Clang resource path");
        let headers = PathBuf::from(resource.trim()).join("include");
        av = av
            .clang_arg("-isystem")
            .clang_arg(headers.to_string_lossy());
    }
    for lib in [
        "libavfilter",
        "libavformat",
        "libavcodec",
        "libswresample",
        "libswscale",
        "libavutil",
    ] {
        let library = pkg_config::Config::new()
            .probe(lib)
            .unwrap_or_else(|err| panic!("Cannot locate {lib}: {err}"));
        for dir in library.include_paths {
            av = av.clang_arg(format!("-I{}", dir.display()));
        }
    }
    if let Ok(vulkan) = pkg_config::Config::new()
        .cargo_metadata(false)
        .probe("vulkan")
    {
        for dir in vulkan.include_paths {
            av = av.clang_arg(format!("-I{}", dir.display()));
        }
    }
    let out = PathBuf::from(env::var_os("OUT_DIR").unwrap());
    bundle(&out);
    av.generate()
        .expect("FFmpeg headers")
        .write_to_file(out.join("av.rs"))
        .unwrap();
}
#[cfg(not(feature = "native"))]
fn main() {}

#[cfg(feature = "native")]
fn bundle(out: &std::path::Path) {
    use std::{fmt::Write, fs};
    let mut source = String::new();
    for (name, dir, ext) in [
        ("icon", "../../assets/icons/lucide-full", &["svg"][..]),
        ("sound", "../../assets/sounds", &["f32le"]),
        ("shader", "../shaders", &["frag", "glsl", "comp"]),
        ("effect", "../effects", &["frag", "glsl", "comp"]),
        ("direct", "../direct", &["frag", "glsl", "comp"]),
        ("temporal", "../temporal", &["frag", "glsl", "comp"]),
    ] {
        println!("cargo:rerun-if-changed={dir}");
        let mut files = fs::read_dir(dir)
            .expect("source assets")
            .map(|f| f.unwrap().file_name().into_string().unwrap())
            .filter(|f| f.rsplit_once('.').is_some_and(|(_, e)| ext.contains(&e)))
            .collect::<Vec<_>>();
        files.sort();
        // Sorted tables give deterministic builds and bounded lookup. Keep
        // the sound bank separate so the linker can strip it from other tools.
        writeln!(
            source,
            "pub(crate) fn {name}(key:&str)->Option<&'static [u8]>{{"
        )
        .unwrap();
        writeln!(source, "static FILES:&[(&str,&[u8])]=&[").unwrap();
        for file in files {
            writeln!(
                source,
                r#"({file:?},include_bytes!(concat!(env!("CARGO_MANIFEST_DIR"),"/{dir}/{file}"))),"#
            )
            .unwrap()
        }
        writeln!(
            source,
            " ]; FILES.binary_search_by_key(&key,|row|row.0).ok().map(|i|FILES[i].1) }}"
        )
        .unwrap();
    }
    fs::write(out.join("bundle.rs"), source).unwrap();
}
