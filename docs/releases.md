# Layercake releases

[Download Layercake](https://github.com/Ovenling/Layercake/releases/latest).
Layercake uses [FFmpeg](https://ffmpeg.org/) under the
[GNU LGPL version 3 or later](https://www.gnu.org/licenses/lgpl-3.0.html).
[Download the latest FFmpeg source and rebuild instructions](https://github.com/Ovenling/Layercake/releases/latest/download/ffmpeg-source.tar.gz).
For older builds, use the source link in **About** in Preview or choose
`ffmpeg-source.tar.gz` from the matching release.

Layercake ships a [Windows x64 installer](#windows-x64), native x86-64 packages
for Debian 13, Ubuntu 26.04 and Fedora 44, and a [Nix package](#install-with-nix).
To install a downloaded DEB, run `sudo apt install ./<file>.deb` with the actual
filename. For an RPM, use `sudo dnf install ./<file>.rpm`. The release manifest
identifies each target, source commit and package checksum. The SPDX SBOM
describes the release source.

Open **Layercake Preview** from the desktop menu or run
`layercake-preview demo.motion.lua`. Launching without a path opens a file
picker. The egui window runs on Wayland or X11. Linux uses OpenGL for the
window, ALSA for playback, a desktop portal or Zenity for file selection
and `xdg-open` for finished exports. Install a portal backend for your desktop.
The composition renderer has its own `--backend` setting.

To check an X11 launch and screenshot on a private display, install Xvfb,
xwininfo and Mesa software OpenGL drivers, then run
`bash packaging/check-x11.sh build-native/layercake-preview tests/fixtures/lua/auto_layout.lua`.

You can verify a downloaded package using `gh release verify-asset TAG FILE -R
OWNER/layercake` or check all downloaded files against `SHA256SUMS`.

## Windows x64

[Download the latest Windows dependency sources and notices](https://github.com/Ovenling/Layercake/releases/latest/download/windows-dependency-sources.tar.gz).
For a specific version, use **Windows dependency sources** in Preview's
About dialog or select `windows-dependency-sources.tar.gz` on that release.
Windows uses libplacebo, [LAME](https://lame.sourceforge.io/) and mpg123
under the LGPL. See `licenses/windows/inventory.json` in the installation
for exact DLL versions, license files and SHA-256 hashes. Keep both source
downloads available at no extra charge alongside each installer. Include
both archives alongside offline copies.

Run `Layercake-VERSION-x64-setup.exe`. The per-user installer puts all five
programs under `%LOCALAPPDATA%\Programs\Layercake` and adds **Layercake** to
Start. Close Preview and finish exports before upgrading or uninstalling.
Remove it through Windows Settings → Apps → Installed apps. The uninstaller
keeps the cache by default. Checking **Also permanently delete all Layercake
app data** clears cached assets, fonts and audio analysis in
`%LOCALAPPDATA%\cache\ing.ovenl.layercake`. Projects, source files and exports
stored elsewhere are kept. Upgrades and silent uninstalls keep the cache.

When upgrading a registered installation that used the old rendering
runtime, setup runs the previous version's uninstaller in the same directory
to remove its runtime files. It preserves unrelated files. If setup cannot
verify that installation or the previous uninstaller cannot finish, close
Layercake, remove the old version through Windows Settings and run setup
again.

To open a composition or export it from PowerShell, use the installed programs
directly. Save the [README composition](../README.md#lua-compositions) as
`demo.motion.lua` in the current directory. Setup leaves PATH unchanged.

```powershell
$bin = Join-Path $env:LOCALAPPDATA 'Programs\Layercake'
& "$bin\layercake-preview.exe" '.\demo.motion.lua'
& "$bin\layercake-render.exe" --lua '.\demo.motion.lua' --frames 0:59 --workers 1 --video-output '.\demo.mp4'
```

On Windows, egui uses Direct3D 12 for its window. Preview and the export CLI
choose Vulkan when available and otherwise use software rendering. Preview
initializes Vulkan in its render worker while the Lua host loads the scene.
If device startup stalls for ten seconds, Preview retries once with a fresh
worker. This timeout applies only to device startup. The Lua session stays
open and there is no time limit on rendering a frame.

Use `--backend software` for basic 2D work or `--backend vulkan` to require
Vulkan for 3D, custom shaders and GPU effects. An explicit backend selection
disables automatic fallback. The `opengl` backend uses desktop OpenGL 4.4
through the Windows display driver. Export workers pass frames through bounded
in-memory queues. Use `--hardware-encoder none` for CPU encoding.

### Build the installer

Use a current MSYS2 UCRT64 shell with the following packages.
The build fetches the locked crates and checksum-pinned media sources.

```bash
pacman -S --needed make diffutils zstd mingw-w64-ucrt-x86_64-{gcc,rust,cmake,ninja,pkgconf,clang,clang-libs,nasm,dav1d,lame,libplacebo,fast_float,xxhash,glslang,spirv-tools,spirv-headers,libvpl,libvpx,opus,amf-headers,ffnvcodec-headers,vulkan-headers,vulkan-loader,nsis,python}
bash packaging/windows/build.sh
# Install the reference commands after building the installer.
pacman -S --needed mingw-w64-ucrt-x86_64-ffmpeg
python packaging/windows/check.py build-windows/installer/Layercake-0.1.1-x64-setup.exe
```

Run the check in a disposable account with no existing Layercake installation.
It installs twice into a temporary directory, exercises the installed programs
with MSYS2 removed from PATH and uninstalls them. The check uses the build
environment's `ffmpeg` and `ffprobe` to prepare and verify media independently.
The Windows build uses
NSIS and makes an unsigned installer. Keep the Windows dependency archive
beside the installer for the clean installation and upgrade tests.

### Review Windows runtime updates

The bundler follows DLL imports from all five executables. For the private
media build, it verifies the DLLs against the build output and the notices
against the pinned upstream licenses. For MSYS2 it accepts only DLLs matching
`packaging/windows/runtime-lock.json`. A rolling MSYS2 update can stop a
build until the changed binaries and notices are reviewed.

For an update, collect one verified UCRT64 binary package for each entry in
`packaging/windows/review_packages.py` and the matching MSYS2 source packages
for LGPL libraries, GCC and libvpx. Use the package base and exact version
including the release number for split packages. Verify MSYS2 signatures,
inspect PKGBUILD, patches, source completeness, DLL imports and license
changes, then update the policy if necessary. Generate a candidate lock
with Python 3.11+ and zstd, review the diff and replace the lock only after
review.

```bash
python3 packaging/windows/review_packages.py "$package_directory" > "$candidate"
diff -u packaging/windows/runtime-lock.json "$candidate"
python3 tests/release_windows.py
```

Rerun the Windows build and installer checks after updating. The release
workflow compares installed DLLs and notices with the archive, verifies
the source package checksums during assembly and checks both download
links and asset digests before publishing.

## Install with Nix

The same flake provides Layercake on `x86_64-linux` and `aarch64-linux`. Its
`packages` and `apps` outputs are available as both `default` and `layercake`
under each system. Run `nix run .` from the checkout to choose a composition
or `nix run .#layercake -- demo.motion.lua` to open the [README composition](../README.md#lua-compositions) saved as `demo.motion.lua`.

To install for all users, import the NixOS module in your system configuration.

```nix
{ inputs, ... }:
{
  imports = [ inputs.layercake.nixosModules.default ];
  programs.layercake.enable = true;
}
```

For one user, import `inputs.layercake.homeManagerModules.default` in Home Manager
and set the same option. Both modules also have the name `layercake`. Pass
`inputs` through `specialArgs` or `extraSpecialArgs` when using these examples.
Set `programs.layercake.package` to override the package from the input.

Enabling the module installs the Layercake Preview menu entry, the `layercake`
launcher, `layercake-preview`, `layercake-render-worker`, `layercake-render`,
`layercake-lua-host` and `layercake-analyze-audio`. Layercake starts on demand and requires no service.

Replace `OWNER` and `TAG` with the GitHub owner and version tag.

```sh
nix profile add github:OWNER/layercake/TAG#layercake
```

For a declarative setup, add the release flake as an input and use
`inputs.layercake.packages.${pkgs.stdenv.hostPlatform.system}.layercake` in
`environment.systemPackages` or `home.packages`. Commit your configuration's
`flake.lock` to record the exact revision and locked dependencies.

Cachix is optional. If the publisher advertises a Cachix cache, you can add its
URL and signing key to Nix's trusted substituters and public keys to download
matching builds. A `nixpkgs` input override can change the derivation and require
a local build.

## Layercake runtime requirements

Keep all five Layercake executables together. The editor uses egui and the
render worker uses the same Rust engine as `layercake-render`. The Linux
packages declare the shared library dependencies. The Windows installer
includes the required runtime DLLs. Vulkan and OpenGL need working graphics
drivers. The software backend runs without a GPU.

The DEB jobs use Rust 1.97.1 in `debian:13` and `ubuntu:26.04`. Both install
the `layercake` package. Choose the file marked `debian13` or `ubuntu2604`
for your distribution. The installed programs use the FFmpeg
libraries directly and run without the `ffmpeg` and `ffprobe` commands.
Hardware encoding also needs a compatible GPU and driver.

## FFmpeg runtime

Layercake's code is MIT licensed. It dynamically links to
[FFmpeg](https://ffmpeg.org/) under the GNU Lesser General Public License
version 3 or later. The shipped profile disables GPL and nonfree components.
OpenH264 and Kvazaar are built from source under their own BSD terms.
Codec patents and other third-party rights need separate review in the
markets where the program is distributed.

All targets build the same unmodified FFmpeg 9.0.1 release archive and
verify its SHA-256 digest. Vulkan-Headers 1.4.363 is pinned for compilation.
Windows bundles the Vulkan loader when a DLL imports it. Linux uses the
system loader. The graphics driver always comes from the host.

The media build disables the FFmpeg command-line programs on every target.
The Nix check phase and development shell put a separate nixpkgs
`ffmpeg-full` package on PATH for tests. Its headers and libraries stay
out of Layercake's build inputs. On Windows, the installer is assembled
before CI installs the MSYS2 reference tools. DEB and RPM installation
checks run without either command.

- The pinned shell and the Nix package share [nix/ffmpeg.nix](../nix/ffmpeg.nix).
  Rebuild the package with an ABI-compatible override to replace that dependency.
  The installed FFmpeg directory includes the upstream archive, build recipe
  and locked dependency revision. See [rebuild instructions](../packaging/FFmpeg-BUILD.md).
- DEB, RPM and Windows builds use [build-ffmpeg.sh](../packaging/build-ffmpeg.sh).
  The build recipe, configuration, license texts
  and codec notices accompany those packages in `share/licenses/layercake/ffmpeg`
  on Linux and `licenses/ffmpeg` on Windows. Download `ffmpeg-source.tar.gz`
  from the same release, extract it and follow the instructions in
  `ffmpeg-source/ffmpeg/FFmpeg-BUILD.md`.
  The script downloads missing archives and checks their SHA-256 hashes.
  Replace the corresponding shared libraries in `/usr/lib/layercake` or
  alongside the installed Windows programs, keeping the same library ABI.
  Layercake permits modification and reverse engineering for debugging changes
  to these libraries under the LGPL.

The [FFmpeg notice](../packaging/FFmpeg-NOTICE.txt) is installed in
`share/licenses/layercake` on Linux and `licenses` on Windows. Preview's
**Layercake Preview → About Layercake** menu item opens a dialog
with the full notice, license and source links, and **Open licenses folder**.
Each release includes a checksummed `ffmpeg-source.tar.gz` covering both
build variants. Keep the source available at no extra charge for as long
as the binaries are offered. When mirroring downloads, provide a clear link
to the matching archive beside each installer. For offline distribution,
provide the matching source alongside the installers.

Run `layercake-render --check-ffmpeg` on a build or installation to inspect
the six libraries loaded by the process. This release check rejects GPL,
nonfree and unknown licenses. It also checks required encoders, metadata
filters, Vulkan decoder registrations and libplacebo. No GPU is needed for
the registry check. Run the GPU tests on a supported device to exercise
both NV12 paths and confirm hardware video stays on the device.

## Build and publish

The workflow builds the Nix package, tests the DEB and RPMs in fresh
distribution containers, and runs the Windows installer check. Each package
includes the MIT license and `layercake-rust-NOTICES.txt` for the locked
Rust dependencies and fonts. Linux installs these in `share/licenses/layercake`.
On Windows the license is in the installation directory and the notices are
in `licenses`.

1. Enable **Immutable releases** in the repository's GitHub settings.
   Restrict `v*` tags to trusted maintainers with a tag ruleset where available.
   The workflow uses the built-in `GITHUB_TOKEN` and checks immutability
   after publication.
2. Set the project and package versions consistently. Push a `vMAJOR.MINOR.PATCH`
   tag from a release-ready commit. The workflow verifies the tag and all draft
   assets before publication. GitHub then locks the tag and assets and creates
   a release attestation. Publish any fixes under a new version.
3. Cachix is optional. Set the Actions variable `CACHIX_CACHE` to the cache
   name to use it before the Nix flake check and build. For a private cache,
   set the Actions secret `CACHIX_READ_TOKEN` to a read-only token. Set
   `CACHIX_AUTH_TOKEN` to a write token to upload and pin the Nix
   outputs after the tag build. Cache failures do not block the release.

The Windows job passes its SHA-256 digest separately from the installer.
Assembly checks the Windows installer, native packages and Nix outputs
against the pinned commit and version, then adds the source archive, SPDX
inventory, manifest and `SHA256SUMS`. Only the publish job has `contents: write`. It checks
the checksum list against the digest from assembly, verifies the exact
file set and checks every uploaded digest before publishing. It uses
`attestations: read` to verify the published release with `gh release verify`.

The publisher retries draft lookup and attestation verification if GitHub
needs time to show them. Each check allows up to two minutes of backoff.
It never retries release creation, uploads or publication automatically.

If an upload stops, rerun the failed publish job from the same run to reuse
the original files. The publisher fills in missing assets on a matching
draft. It refuses conflicting assets, prereleases, changed tags and already
published releases. If a final check fails after publication, verify the
existing release before preparing a new version.

## Check a native build locally

For a local packaging check, start with two clean copies of the release
source in separate disposable containers using the same image. Run the
following from their respective source roots with a shared output directory.

```bash
# Build container (debian:13)
bash packaging/build-native.sh deb 0.1.1 debian13 /out
# Fresh install container (debian:13)
bash packaging/check-native.sh deb 0.1.1 debian13 /out
```

Use the version in `CMakeLists.txt`. For Ubuntu, use `deb` and
`ubuntu2604` in `ubuntu:26.04`. For Fedora, use `rpm` and `fedora44` in
`fedora:44`. The build runs
the engine and Preview unit tests, the Preview worker cache test, the Lua
host protocol check and the LuaLS generation check. The install check compiles a shader,
renders a frame with the software backend, verifies its PNG header and dimensions,
analyzes the sample audio, captures an X11 Preview screenshot and removes the package.
Hardware encoding requires a separate test on a suitable GPU.
