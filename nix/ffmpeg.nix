# Shared by the development shell and both Nix release architectures.
pkgs:
let
  headers = pkgs.vulkan-headers.overrideAttrs {
    version = "1.4.363";
    src = pkgs.fetchurl {
      name = "Vulkan-Headers-1.4.363.tar.gz";
      url = "https://codeload.github.com/KhronosGroup/Vulkan-Headers/tar.gz/refs/tags/v1.4.363";
      sha256 = "cbaf687d3c59b9666fe080e7f8396b6b4f4d344a768ee6b337c59852f4526b68";
    };
  };
in
(pkgs.ffmpeg-full.override {
  vulkan-headers = headers;
  # Keep the Whisper filter, without the server's dependency on the FFmpeg CLI.
  whisper-cpp = pkgs.whisper-cpp.override { withFFmpegSupport = false; };
  buildFfmpeg = false;
  buildFfprobe = false;
  buildFfplay = false;
  buildQtFaststart = false;
  # Without the command-line programs FFmpeg emits no manual outputs.
  withHtmlDoc = false;
  withManPages = false;
  withPodDoc = false;
  withTxtDoc = false;
  withGPL = false;
  withAvisynth = false;
  withUnfree = false;
  withVersion3 = true;
  # FDK AAC defaults on in non-GPL builds.
  withFdkAac = false;
  withOpenh264 = true;
  withKvazaar = true;
  withVulkan = true;
  withPlacebo = true;
}).overrideAttrs {
  version = "9.0.1";
  src = pkgs.fetchurl {
    url = "https://ffmpeg.org/releases/ffmpeg-9.0.1.tar.xz";
    sha256 = "cf38e0e28c7e5605942c4a77755349b0145804a397af37eb1fb4c77cb237f635";
  };
  patches = [];
  postPatch = "";
  dontPatch = true;
  dontPatchShebangsInConfigure = true;
  preBuild = ''
    grep -Fx '#define CONFIG_FFMPEG 0' config.h
    grep -Fx '#define CONFIG_FFPROBE 0' config.h
  '';
  preInstall = ''
    for program in ffmpeg ffprobe; do
      test ! -e "$program" && test ! -e "''${program}_g" || exit 1
    done
  '';
}
