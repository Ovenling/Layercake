{
  description = "Layercake native programmatic video engine";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      packages = forAllSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          ffmpeg = import ./nix/ffmpeg.nix pkgs;
        in
        {
          default = self.packages.${system}.layercake;
          layercake = pkgs.stdenv.mkDerivation {
            meta = {
              mainProgram = "layercake";
              license = pkgs.lib.licenses.mit;
              platforms = systems;
            };
            pname = "layercake";
            version = "0.1.0";
            # Run the package tests without any demo compositions or media.
            src = pkgs.lib.cleanSourceWith {
              src = ./.;
              filter = path: type:
                let name = baseNameOf path;
                in !(type == "directory" && pkgs.lib.hasPrefix "build-" name) && !(builtins.elem name [
                  ".git"
                  ".jj"
                  ".devenv"
                  ".direnv"
                  "devenv.local.nix"
                  "devenv.local.yaml"
                  "build"
                  "target"
                  "examples"
                  "showcases"
                  "result"
                ]);
            };

            cargoDeps = pkgs.rustPlatform.importCargoLock {
              lockFile = ./Cargo.lock;
              outputHashes."ovenling-ui-0.1.0" = "sha256-7pMTu7QgDqytSXZW42qZS3yO9aRPcrQ9jozoZPfFd7k=";
            };
            nativeBuildInputs = with pkgs; [
              cmake
              ninja
              rustc
              cargo
              rustPlatform.cargoSetupHook
              rustPlatform.bindgenHook
              python3
              pkg-config
              makeWrapper
            ];

            buildInputs = with pkgs; [
              alsa-lib
              curl
              fontconfig
              vulkan-headers
              vulkan-loader
              ffmpeg
            ];

            cmakeFlags = [
              "-DCMAKE_BUILD_TYPE=Release"
              "-DBUILD_TESTING=ON"
            ];

            doCheck = true;
            # The reference tools may be GPL builds. Neither their binaries nor
            # their shared libraries belong in the installed application.
            disallowedReferences = [ pkgs.ffmpeg-full.bin pkgs.ffmpeg-full.lib ];
            disallowedRequisites = [ pkgs.ffmpeg.bin pkgs.ffmpeg-full.bin ];
            checkPhase = ''
              export PATH="${pkgs.ffmpeg-full.bin}/bin:$PATH"
              # The audio analyzer and fontconfig need a writable cache.
              export HOME="$TMPDIR/home"
              export XDG_CACHE_HOME="$HOME/.cache"
              mkdir -p "$XDG_CACHE_HOME"
              export CARGO_NET_OFFLINE=true
              # Use fixed glyph metrics and Fontconfig's generic family mappings
              # even when the sandbox has no /etc/fonts configuration.
              export FONTCONFIG_FILE="${pkgs.makeFontsConf {
                fontDirectories = [ pkgs.dejavu_fonts ];
                includes = [ "${pkgs.fontconfig.out}/etc/fonts/conf.d" ];
                impureFontDirectories = [ ];
              }}"
              ctest --output-on-failure --no-tests=error
            '';

            postInstall = ''
              # Ship the very same upstream archive that the derivation built.
              media="$out/share/licenses/layercake/ffmpeg"
              mkdir -p "$media/nixpkgs-recipe"
              cp ${ffmpeg.src} "$media/ffmpeg-${ffmpeg.version}.tar.xz"
              tar -xJf ${ffmpeg.src} -C "$media" --strip-components=1 \
                ffmpeg-${ffmpeg.version}/{COPYING.GPLv3,COPYING.LGPLv3,LICENSE.md}
              cp ../flake.lock ../nix/ffmpeg.nix ../packaging/{rebuild.nix,FFmpeg-BUILD.md} "$media/"
              cp ${nixpkgs}/pkgs/development/libraries/ffmpeg/*.nix "$media/nixpkgs-recipe/"
              # Keep the desktop entry and command-line launcher in sync.
              desktop="$out/share/applications/ing.ovenl.layercake.desktop"
              substituteInPlace "$desktop" \
                --replace-fail 'Exec=layercake-preview %f' 'Exec=layercake %f' \
                --replace-fail 'Categories=Graphics;AudioVideo;Video;' 'Categories=AudioVideo;Video;'
            '';

            postFixup = ''
              for bin in layercake-preview layercake-render layercake-render-worker; do
                args=(
                  --prefix LD_LIBRARY_PATH : ${pkgs.lib.makeLibraryPath (with pkgs; [
                    libxkbcommon wayland libglvnd mesa vulkan-loader libx11 libxcursor libxi libxrandr libxcb
                  ])}
                  --suffix LD_LIBRARY_PATH : /run/opengl-driver/lib
                  --set-default __EGL_VENDOR_LIBRARY_DIRS "/run/opengl-driver/share/glvnd/egl_vendor.d:/etc/glvnd/egl_vendor.d:/usr/share/glvnd/egl_vendor.d:${pkgs.mesa}/share/glvnd/egl_vendor.d"
                )
                if [[ $bin == layercake-preview ]]; then
                  args+=(--prefix PATH : ${pkgs.lib.makeBinPath [ pkgs.xdg-utils pkgs.zenity ]})
                fi
                wrapProgram "$out/bin/$bin" "''${args[@]}"
              done
              makeWrapper "$out/bin/layercake-preview" "$out/bin/layercake" \
                --add-flags --choose-composition
            '';

            doInstallCheck = true;
            nativeInstallCheckInputs = [ pkgs.glibc.bin pkgs.xorg-server pkgs.xwininfo ];
            installCheckPhase = ''
              runHook preInstallCheck
              # Verify the installed wrappers without the build's search paths.
              unset LD_LIBRARY_PATH LAYERCAKE_MESA_LIB
              export LC_ALL=C.UTF-8
              bash ../packaging/check-runtime.sh "$out"
              "$out/bin/layercake-render" --backend software --lua ../tests/fixtures/lua/auto_layout.lua \
                --width 1280 --height 720 --frame 0 --output "$TMPDIR/frame.png"
              test -s "$TMPDIR/frame.png"
              test "$("$out/bin/layercake" --version)" = "layercake-preview $version"
              bash ../packaging/check-x11.sh "$out/bin/layercake" \
                ../tests/fixtures/lua/auto_layout.lua
              runHook postInstallCheck
            '';
          };
        });

      apps = forAllSystems (system: {
        layercake = {
          type = "app";
          program = nixpkgs.lib.getExe self.packages.${system}.layercake;
          meta.description = "Open a composition in Layercake Preview";
        };
        default = self.apps.${system}.layercake;
      });

      nixosModules = {
        layercake = import ./nix/module.nix { inherit self; homeManager = false; };
        default = self.nixosModules.layercake;
      };
      homeManagerModules = {
        layercake = import ./nix/module.nix { inherit self; homeManager = true; };
        default = self.homeManagerModules.layercake;
      };
      checks = forAllSystems (system: {
        module-evaluation = import ./tests/nix/modules.nix { inherit self nixpkgs system; };
      });
    };
}
