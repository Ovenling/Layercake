# Run nix-build rebuild.nix beside the FFmpeg release archive.
let
  pin = (builtins.fromJSON (builtins.readFile ./flake.lock)).nodes.nixpkgs.locked;
  pkgs = import (builtins.fetchTarball {
    url = "https://github.com/${pin.owner}/${pin.repo}/archive/${pin.rev}.tar.gz";
    sha256 = pin.narHash;
  }) {};
in
((import ./ffmpeg.nix pkgs).overrideAttrs {
  src = ./ffmpeg-9.0.1.tar.xz;
}).lib
