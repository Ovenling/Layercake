{ pkgs, ... }:
{
  packages = with pkgs; [
    cmake
    ninja
    python3
    rustc
    cargo
    rustfmt
    clippy
    rustPlatform.bindgenHook
    pkg-config
    alsa-lib
    xdg-utils
    zenity
    libxkbcommon
    wayland
    libglvnd
    fontconfig
    curl
    vulkan-headers
    vulkan-loader
    (import ./nix/ffmpeg.nix pkgs)
  ];

  enterShell = ''
    # Add only the reference commands. Keep their headers and libraries out
    # of pkg-config, bindgen and the linker search path.
    export PATH="${pkgs.ffmpeg-full.bin}/bin:$PATH"
    export LD_LIBRARY_PATH="${pkgs.lib.makeLibraryPath (with pkgs; [
      libxkbcommon wayland libglvnd vulkan-loader libx11 libxcursor libxi libxrandr libxcb
    ])}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    export LAYERCAKE_MESA_LIB="${pkgs.mesa}/lib"
    # Headless Wayland sessions may need Mesa for the window while Vulkan
    # renders on a discrete GPU. Keep both driver searches available.
    export LD_LIBRARY_PATH="$LD_LIBRARY_PATH:$LAYERCAKE_MESA_LIB:/run/opengl-driver/lib"
    export __EGL_VENDOR_LIBRARY_DIRS="''${__EGL_VENDOR_LIBRARY_DIRS:-/run/opengl-driver/share/glvnd/egl_vendor.d:/etc/glvnd/egl_vendor.d:/usr/share/glvnd/egl_vendor.d:${pkgs.mesa}/share/glvnd/egl_vendor.d}"
  '';

  enterTest = ''
    cmake --version
    ninja --version
    python3 --version
    rustc --version
    cargo --version
    rustfmt --version
    cargo clippy --version
    pkg-config --exists alsa fontconfig libcurl vulkan
    pkg-config --exists libavcodec libavformat libavutil libavfilter libswresample libswscale
    ffmpeg -hide_banner -encoders 2>/dev/null | grep libopenh264 >/dev/null
    ffprobe -version >/dev/null
  '';
}
