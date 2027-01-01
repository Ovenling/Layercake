# Layercake

> [!NOTE]
> This project is made with AI.

> [!WARNING]
> This project is still in early development. Bugs, incomplete features, and
> breaking changes are likely before 1.0.

[Release downloads](docs/releases.md) · [Windows](docs/releases.md#windows-x64) · [NixOS](#install-on-nixos)

Layercake uses [FFmpeg](https://ffmpeg.org/) under the
[GNU LGPL version 3 or later](https://www.gnu.org/licenses/lgpl-3.0.html).
[FFmpeg source and rebuild instructions for the latest release](https://github.com/Ovenling/Layercake/releases/latest/download/ffmpeg-source.tar.gz) ·
[Windows dependency sources and notices](https://github.com/Ovenling/Layercake/releases/latest/download/windows-dependency-sources.tar.gz)

Layercake renders Lua motion graphics with a Rust engine and an egui desktop editor.
Preview supports playback, frame stepping, source reload and export. The renderer
supports software, Vulkan and desktop OpenGL. FFmpeg libraries handle media I/O.

![Layercake Preview showing a red and black animation above the playback timeline](docs/images/screenshot.webp)

On Windows 11 x64, install the setup executable and open **Layercake** from
Start to choose a Lua composition. On the final screen, **Add a shortcut to the desktop** is checked by default. The installer includes Preview, the command-line
renderer, render worker, Lua host, audio analyzer, FFmpeg libraries and shader compiler. See the
[Windows guide](docs/releases.md#windows-x64) for an export example.

## Install on NixOS

These steps assume an existing NixOS flake. While the repository is private,
Nix needs GitHub read access to `Ovenling/Layercake` even when using Cachix.

**Without Cachix**, go straight to the installation steps below. Nix uses
your configured caches and builds any missing packages locally.

**With Cachix**, [enable the Ovenling cache](#enable-cachix-on-nixos) first.
Then follow the same steps. On x86-64 Linux, Nix can download a matching
build. Keep the app’s pinned inputs to maximize cache hits.

Add this input at the top level of your system’s `flake.nix`.

```nix
inputs.layercake.url = "github:Ovenling/Layercake/v0.1.2";
```

Bind the inputs in your existing `outputs` function with
`outputs = inputs@{ nixpkgs, ... }: ...`. Add the following entries to
your host’s `nixpkgs.lib.nixosSystem` module list, keeping your other modules.

```nix
modules = [
  ./configuration.nix
  inputs.layercake.nixosModules.default
  { programs.layercake.enable = true; }
];
```

From the flake directory, replace `HOST` with the name under
`nixosConfigurations` and apply the configuration.

```sh
sudo nixos-rebuild switch --flake .#HOST
```

Keep the updated `flake.lock`. Run `layercake` to open Layercake Preview.

### Enable Cachix on NixOS

This optional step trusts Ovenling’s signing key system-wide. Do it once
for all Ovenling apps. Add these settings inside `configuration.nix`,
appending to existing lists if present. The cache is public and needs no token.

```nix
nix.settings.substituters = [ "https://ovenling.cachix.org" ];
nix.settings.trusted-public-keys = [
  "ovenling.cachix.org-1:vqCffyVwImYT90BabnmfjphNsqCeiFj7KHYtrf/by10="
];
```

Before adding the app, rebuild with your host name and check that both
the URL and the signing key appear in the output.

```sh
sudo nixos-rebuild switch --flake .#HOST
grep -F ovenling.cachix.org /etc/nix/nix.conf
```

## API and source organization

Core constructors are `Layercake.composition(...)`, `Layercake.edit(...)`,
and `Layercake.path()`. An [edit](docs/edits.md) arranges reusable scenes and
scene or video stingers in one array and calculates its duration.
Use [`Layercake.style(...)`](docs/styles.md) to combine reusable typography and
surface presets with node-specific properties.
Use [reusable components](docs/components.md) for themed windows, controls,
lists, story cards, charts, media, and diagrams, including a raised button
whose bottom and right edges shrink on click.
Define your own [reusable layout components](docs/custom-components.md) with typed props and named refs.
Use [text entrances](docs/text-entrances.md) for twenty-one reusable typography animations,
including clipped reveals, spring letters, perspective flips, a line-led title,
Sweep Relay's coordinated wipes, paired hinges, typing carets, and curved word motion.
Create them with `scene:text_entrance {text='Hello', style=Layercake.text_entrance.quiet_rise {}}`.
Use [Outline Resolve](docs/outline-resolve.md) for independently stretched outline
letters that tighten and fill.
Use [radar typography](docs/radar-text.md) for words that appear sharply when a
rotating scan reaches them, then blur and fade until the next pass.
Use [Orbit Rings](docs/orbit-rings.md) for concentric rotating phrases.
Use [Glint Text](docs/glint-text.md) for moving letter highlights and contour starbursts.
Use [Mirror Title](docs/mirror-title.md) for fading reflected headlines.
Use [Outline Tunnel](docs/outline-tunnel.md) for repeating expanding outline copies.
See [Ribbon Thread and Slash Split](docs/transitions.md#ribbon-thread-and-slash-split)
for scene transitions and [editorial typography](docs/components.md#editorial-typography)
for motion text components.
Use [element motion styles](docs/motion-styles.md) for entrances/exits, emphasis,
and continuous motion on visual nodes and groups. For example,
`card:motion {style=Layercake.motion.entrance.slide {y=40}}` and
`card:motion {style=Layercake.motion.loop.float {y=10}}`.
Use [presentation styles](docs/presentation-styles.md) for animated layouts, media cameras,
image sequences and vector annotations. Constructors live under `Layercake.motion.layout`,
`.media` and `.annotation`; create viewports with `scene:media` and annotations with
`scene:annotation`. Annotations use precise geometry by default; `hand_drawn=true`
adds repeatable seeded ink.
Use [construction styles](docs/construction-styles.md) for native shape/SVG morphs,
logo and diagram assembly, connecting paths, and seven particle presets plus
[custom particles](docs/particles.md). Constructors live under `Layercake.motion.morph`,
`Layercake.motion.assembly` and `Layercake.particles`; use `scene:vector`
for layered SVGs and `scene:particles {width=..., height=...}` for bounded preset fields.
Custom particle source geometry uses `Layercake.emitter.point`, `.line`, `.box`,
`.circle` and `.path` constructors.
Native helpers live in one-level categories; old top-level helper aliases are removed.
Node methods such as `scene:text{...}` and `node:set{...}` are unchanged.

| Category | Helpers |
|---|---|
| `Layercake.animation` | Progress, easing, loops, springs, transitions, following, shake, timelines |
| `Layercake.math` | Clamp, interpolation between two values, range mapping, random, noise |
| `Layercake.text` | Reveal, typewriter, caret, fitting, measurement, highlighting, number formatting |
| `Layercake.geometry` | Polylines, connectors, diagram shapes |
| `Layercake.layout` | Grid, stack, align, distribute, fit, anchor |
| `Layercake.emitter` | Point, line, box, circle and path source geometry |
| `Layercake.particles` | Particle presets, custom particles, native emitters |
| `Layercake.utils` | Truthiness conversion and array slicing |

The [Rust engine](docs/engine.md) in `src/engine` drives Lua sessions,
scene updates, layout, vector geometry, draw preparation, exports and media processing for
Preview and the CLI. The embedded Lua modules live in `src/lua/modules`.
The [retained scene graph](src/engine/src/scene) feeds the
[software renderer](src/engine/src/paint) and the
[Vulkan and OpenGL backends](src/engine/src/gpu).
The desktop app lives in [src/preview](src/preview). The other four
programs have [Rust entry points](src/engine/src/bin) in the engine crate.

## Build and test

```bash
devenv shell -- cmake -S . -B build-native -DCMAKE_BUILD_TYPE=Release
devenv shell -- cmake --build build-native -j4
devenv shell -- ctest --test-dir build-native --output-on-failure
```

Keep test compositions and reference data under `tests/fixtures/`. Generate
temporary media in the test's own working directory. The Nix package runs
CTest without demo compositions in its source tree.

The pinned development shell supplies CMake, Cargo, Rust, Python, a C compiler,
pkg-config, Clang and the native libraries. CMake builds both crates through Cargo
with the checked-in lockfile. For an offline build, run `cargo fetch --locked`
while online. Nix supplies the locked sources itself. To refresh an existing build
directory after changing toolchains, add `--fresh` to the configure command.

Run `devenv shell -- cmake --build build-native --target check-engine` for the
engine, scene and CLI tests. For device tests, configure with
`-DLAYERCAKE_ENABLE_GPU_TESTS=ON`. This exercises Vulkan, desktop OpenGL and
Vulkan Video H.264. Set `-DLAYERCAKE_ENABLE_VIDEO_TESTS=OFF` when the device
lacks H.264 encoding or decoding support. The default suite can run without a GPU.

Outside the shell, use CMake 3.25+, Rust and Cargo 1.88+, Python 3.9+, libclang,
pkg-config, Vulkan headers and loader and the FFmpeg development
libraries (avcodec, avformat, avutil, avfilter, swresample and swscale).
The build runs `layercake-render --check-ffmpeg` against the libraries it
loads. Use the [LGPL build configuration](docs/releases.md#ffmpeg-runtime)
with OpenH264, Kvazaar, Vulkan Video and libplacebo. On Linux
also install development files for ALSA, fontconfig, libcurl and zlib. See the
[Linux packages](docs/releases.md) for distribution-specific requirements.
Layercake's FFmpeg build compiles shared libraries only. For the full test
suite, put separately installed `ffmpeg` (with libopenh264) and `ffprobe`
on PATH. The pinned shell supplies both. Tests use them to generate fixtures
and inspect exports. Neither command is required to run Layercake.

Cargo embeds Lua 5.4, the Lua modules, shaders, icons, KaTeX fonts and sound bank.
No separate resource archive, Node.js installation or npm setup is needed.

## Rust Preview

Preview is a Rust and egui desktop application. The default build includes
the client and its workers. After configuring `build-native` you can also
build and test Preview on its own.

```bash
devenv shell -- cmake --build build-native -j4 --target layercake-preview
devenv shell -- ./build-native/layercake-preview demo.motion.lua
devenv shell -- cmake --build build-native -j4 --target check-preview
```

Omit the path to choose a file, click **Open composition…**, or drop a Lua
file onto Preview. Click **Layercake Preview** in the top left to open the
application menu. Select **Project** to search compositions.
A `.layercake-project` marker or `CMakeLists.txt` in an
ancestor enables recursive discovery. Otherwise the browser lists siblings.
Preview skips subdirectories containing a `.layercake-library` marker.
Layercake uses this marker to keep its embedded Lua modules out of the
composition picker.

- Space toggles playback, Left/Right steps one frame and J/K jumps one second.
  Home/End goes to the first/last frame. The frame counter starts at one.
  CLI frame numbers and export ranges start at zero.
- Select **Audio suggestions** to see beats and onsets. Alt+Left/Right visits
  adjacent suggestions. Right-click one to copy seconds or progress within
  its scene. At a cut, the incoming scene starts at zero.
- F fits the canvas, 1 shows the authored size, and F11 toggles fullscreen.
  The initial view shrinks large compositions to fit. Preview resolution starts
  at 50% and is independent of canvas zoom and export resolution.
- Compositions with inputs open the input panel on the right. Edits apply
  after a short pause or with Ctrl+Enter. Use **Apply** or **Cancel** in
  object and array editors. File inputs show thumbnails, video playback,
  waveforms or metadata. F5 reloads the source.
- In the application menu, **Inspector** switches between inputs, layers,
  frame timings and the log. Select a layer to see its properties and resources.
  **Layout** docks the inspector on either side or floats it. **Guides** toggles
  center lines, thirds and safe areas. **About Layercake** includes licenses.
- **Export** pauses playback. Choose a frame range, output and encoding options.
  During export, cancel the job before closing Preview. Completed export actions
  open the rendered file or its directory.

Keep the five executables together. Preview starts `layercake-lua-host`,
`layercake-render-worker`, `layercake-analyze-audio` and `layercake-render`
from its own directory. The client handles playback with CPAL, opens system
dialogs with rfd and launches completed exports through the desktop. Linux
uses ALSA, a desktop portal or Zenity and `xdg-open`. The worker uses the
same Rust renderers and media decoders as the export CLI.
The worker alternates two private, memory-mapped RGBA buffers. It publishes
a JSON header after each write and waits for another request before rendering.
If the worker cannot allocate a mapping it sends pixels after the header.
Set `LAYERCAKE_PREVIEW_PIPE=1` to exercise that fallback.

The CMake target checks the locked dependency licenses and writes
`layercake-rust-NOTICES.txt` alongside the executable. Distribute it
with Layercake's MIT license. Layercake selects MIT whenever a Rust
dependency offers it as an alternative, including Naga and Velato.
The notices cover Linux on x86-64 and ARM64,
Windows x64 with MSVC and GNU, the embedded fonts and syntax definitions,
and the Lua runtime. Layercake uses Naga for shader compilation, Velato for
Lottie and RaTeX for mathematical typesetting. The embedded KaTeX fonts
retain their SIL Open Font License. Layercake uses shared [FFmpeg](https://ffmpeg.org/) libraries
under the GNU Lesser General Public License. The [release notes](docs/releases.md#ffmpeg-runtime)
describe their source, licenses and replacement.
The Preview checks use the software renderer, FFmpeg and ffprobe. They cover
the render transports, audio analysis, hot reload, media previews, export
formats, overwrite confirmation and cancellation.

## Preview and export

On Linux, downloaded assets, fonts, and Preview audio analysis share
`$XDG_CACHE_HOME/ing.ovenl.layercake/` (usually `~/.cache/ing.ovenl.layercake/`).

Photos use their display orientation for both layout and decoding. AVIF
stills use the AV1 decoder in the linked FFmpeg libraries. The image reader
combines the color image with its labeled alpha plane when present.

Use JPEG XL (`.jxl`) stills with `scene:image` or select them in Preview's image
inputs. Use `scene:animated_image` to play animated JPEG XL. Both use the
bundled Rust decoder.

See [export formats](docs/export-formats.md) for H.265, ProRes, GIF, audio-only
output, and transparent VP9/ProRes workflows.

Save the first [Lua composition](#lua-compositions) as `demo.motion.lua`.
These commands use software rendering to preview the composition or export
its first two seconds at 60 fps without requiring a Vulkan device.

```bash
./build-native/layercake-preview demo.motion.lua --backend software --width 960 --height 540 --fps 60 --duration 120
./build-native/layercake-render --backend software --hardware-encoder none --lua demo.motion.lua --frames 0:119 --width 960 --height 540 --fps 60 --duration 120 --workers 1 --video-output demo.mp4
```

The **Preview** resolution menu starts at **50%**. It renders the entire frame
at half width and height. Authored 3D materials, lighting, shadows and
antialiasing remain enabled. Choose **100%** to inspect the authored
resolution. Exports use the resolution selected in the export dialog.
Rendering runs in a separate process, so GPU work and model loading do not block
the seek bar. Rapid seeks keep only the latest pending position; completed frames
can appear while the next position is rendering without moving the slider back.
The render worker retains 3D models, geometry, animation data and textures
within a **512 MiB estimated memory budget**. The least recently used
resources are evicted first. Oversized resources still render without being
retained. Current draws, temporary imports and GPU buffers can use additional
memory. Changes to model files or their external buffers, materials and
textures invalidate the cached import. See [3D scenes](docs/3d-scenes.md).

`--frame N --output frame.png` renders one frame. `--frames-dir DIR` exports PNGs.
`--hardware-encoder auto` can fall back when the GPU encoder is unavailable;
explicit `h264_vulkan` requires GPU-resident encoding. `--profile` reports frame
costs and process timings. Set `LAYERCAKE_PROFILE_PROCESS=1` to collect
just the process timings, including the export queue and encoder stages.
Set `--video-bitrate 3M` to target 3 Mbps for H.264, H.265 or VP9. In Preview,
choose **Export → Additional export settings → Video bitrate**. Leave it at
**Auto** to use the encoder defaults. See [video bitrate](docs/export-formats.md#video-bitrate)
for units and rate control.
The authored soundtrack is included automatically unless overridden with `--audio`.
See `layercake-render --help` for supported switches.

The renderer retains scene objects between frames, caches derived geometry in
memory, and supports deterministic arbitrary seeking. Fresh processes do not
reuse previously rendered frames. CPU video decoding retains source frames in a
256 MiB decoded-pixel LRU cache per renderer, keyed by source file and timestamp.
Sequential playback of local clips reuses up to four FFmpeg decoders per renderer.
Their working memory is separate from the pixel cache. The decoder selects the
video track and applies display rotation and mirroring in process.
Repeated filmstrip thumbnails and backward seeks reuse those pixels; changes to
the source file invalidate them. Oversized frames still render without retention.
`--profile` reports `cpuDecodedVideoFrames`, `cpuVideoFrameCacheHits`, and
`cpuVideoFrameCacheBytes`. Set `LAYERCAKE_DISABLE_VIDEO_RETENTION=1` to bypass both
the pixel cache and persistent decoders for comparisons.
For GPU decoding and the cases that require a transfer, see
[video composition](docs/video-composition.md#hardware-decoding).
Compare rendering paths and caches with
`LAYERCAKE_DISABLE_GPU_DIRECT_PATH`, `LAYERCAKE_DISABLE_GPU_PRIMITIVES`, and
`LAYERCAKE_DISABLE_GEOMETRY_CACHE`.

## Lua compositions

Opt in to cached Lua branch transport with `incremental = true`; see
[incremental scenes](docs/incremental-scenes.md) for the setter contract and diagnostics.

For 3D meshes, imported models, cameras, lighting, and animation, see
[3D scenes](docs/3d-scenes.md).

Lua 5.4 runs inside the renderer's frame-preparation thread and feeds the retained
scene, compositor and encoders. The entry point is
`--lua path.motion.lua`.

Use the global `Layercake` API (no import needed) to create nodes once in `setup`, then update
handles with `:set` in the returned frame function. There is no required props
schema: put copy, colors, and dimensions directly where they are used.

```lua
return Layercake.composition {
  setup = function(scene)
    scene:rectangle {width = 960, height = 540, fill = "#101525"}
    local card = scene:rectangle {
      x = 80, y = 190, width = 160, height = 160,
      radius = 24, fill = "#32dfba",
    }
    local title = scene:text {
      text = "Hello, Layercake", x = 80, y = 100,
      font_size = 48, color = "#ffffff",
    }

    return function(ctx)
      local eased = Layercake.animation.ease(ctx.frame, 0, 90)
      card:set {x = 80 + 640 * eased, rotation = 360 * eased}
      title:set {opacity = Layercake.animation.progress(ctx.frame, 0, 30)}
    end
  end,
}
```

Ordinary text renders with font ligatures disabled by default, including rich text
and automatic text layout. `scene:code` retains ligatures for code. Explicit
`font_ligatures` settings override the ordinary-text default.

Text nodes also support [joined line backgrounds](docs/text-backgrounds.md):
set `background_color` for a caption box that follows each line's width and
smoothly rounds both outer corners and inward joins. Customize it with
`background_padding_x`, `background_padding_y`, and `background_radius`.

[Text selectors](docs/text-selectors.md) animate individual characters, words,
or lines. Select by unit-count ranges, one-based `selector` shorthand, or direct
timestamp schedules, with
rounded selected-unit backgrounds that fade or move and resize between words.

The global `Layercake` is also available inside local modules. Math and animation
helpers are Rust functions called directly by Lua. Scene construction and
composition callbacks remain Lua. The helpers below work in any frame order.

| Helper | Behavior |
| --- | --- |
| `math.clamp(x, min=0, max=1)` | Restrict a number to a range. |
| `math.lerp(from, to, amount)` / `math.mix(...)` | Linear interpolation; allows extrapolation. |
| `animation.progress(time, start, finish)` | Clamped 0–1 progress; equal endpoints form a step. |
| `animation.between(time, start, finish)` | Start-inclusive, end-exclusive visibility interval. |
| `animation.ease(time, start, finish, curve="out_cubic")` | Eased 0–1 progress. |
| `animation.tween(time, start, duration, from, to, curve)` | Animate between two numeric values. |
| `math.map_range(x, inMin, inMax, outMin, outMax, clamp=true)` | Remap a number between ranges. |
| `animation.interpolate(time, times, values, curve="linear")` | Piecewise numeric keyframes with clamped endpoints. |
| `animation.spring(seconds, {mass=1, stiffness=100, damping=10})` | Damped spring from 0 toward 1, with natural overshoot. |
| `math.random(seed, key)` | Deterministic number in [0,1); independent of call order. |
| `animation.seconds(frames, fps)` / `animation.frames(seconds, fps)` | Time conversions; frames are not rounded. |

The table uses names relative to `Layercake`, for example `Layercake.math.lerp(0, 100, .5)`.
`Layercake.animation.easing` provides `linear`, `in_quad`, `out_quad`, `in_out_quad`,
`in_cubic`, `out_cubic`, `in_out_cubic`, `in_sine`, `out_sine`, `in_out_sine`, and
`smoothstep`. Pass a curve name or a custom function. Timing helpers accept either
frames or seconds provided all arguments use the same unit; `spring` uses seconds.
Standard trigonometry and other arithmetic remain available through Lua's `math`.

Lua's standard `math` table also exposes the following Rust scalar helpers.
`clamp`, `prog`, `lerp`, `expo`, `expin`, `cubic`, `quart`, `spring`, `snap`,
`soft`, `pulse`, `f32`, `mul`, `add`, `hash`, `fract`, `beat`, and `frame`.
The existing `Layercake.math` and `Layercake.animation` APIs remain available.

| Built-in helper | Behavior |
| --- | --- |
| `math.clamp`, `math.lerp`, `math.prog` | Share the native clamp, interpolation and progress implementations above. |
| `math.expo(t)`, `math.expin(t)` | Exponential out/in easing with clamped progress and exact endpoints. |
| `math.cubic(t)`, `math.quart(t)` | Cubic in/out and quartic out easing with clamped progress. |
| `math.spring(seconds, stiffness=100, damping=10)` | Scalar spring, using a critical-damping approximation when overdamped. Separate from the options-based `Layercake.animation.spring`. |
| `math.snap(beats, beatDuration=1)`, `math.soft(beats, beatDuration=1)` | Spring presets (stiffness/damping 320/22 and 170/15); beat duration is in seconds. |
| `math.pulse(beats, decay=1)` | Exponentially decaying pulse per beat. Separate from the square-wave `Layercake.animation.pulse`. |
| `math.f32(x)`, `math.mul(a,b)`, `math.add(a,b)` | Float32 rounding and arithmetic, computed natively without Lua string packing. |
| `math.hash(seed)`, `math.fract(x)` | Stable scalar noise and fractional part, including negative inputs. |
| `math.beat(seconds, beatDuration=1, downbeat=0)` | Beat position with float32 arithmetic; downbeat is in seconds. |
| `math.frame(beats, beatDuration=1, downbeat=0, fps=60)` | Nearest frame at a beat position, using `floor(frame + 0.5)`. |

The first input defaults to 0 for `spring`, `snap`, `soft`, `pulse`, `hash`,
`fract`, `beat`, and `frame` when omitted.
Beat durations, frame rates and stiffness must be positive; damping and pulse
decay must be nonnegative. Existing standard math functions, including `random`,
are retained. The Fframes intro supplies its own tempo and downbeat explicitly.

Render dimensions, frame rate, and duration are selected by the existing CLI or
Preview settings. `ctx` contains zero-based `frame`, `time` in seconds, `width`,
`height`, `fps`, and optional CLI `props`. Updates must derive animation from the
requested frame so backward seeking works. `setup` runs once per loaded session;
reloading the source or changing CLI props starts a new session.

Every container exposes bound constructors through `add`: `scene.add:text {}`,
`group.add.charts:bar_chart {}` and `sequence.add.math:formula_block {}` automatically supply
their parent. Use `container.add:with_theme {}` for themed builders and
`container.add:names()` to list default constructors, or
`container.add.charts:names()` (likewise `diagrams` and `math`) for a collection.
3D constructors use `container.add.three_d:scene {}` and `world.add.three_d:mesh {}`. See the
[component API](docs/components.md).

Containers also accept ordered `children` definitions from `Layercake.add`, with
named refs available through `container.children`. See [nested children](docs/nested-children.md)
and the [LuaLS addon and Zed setup](addons/luals/layercake/README.md).

Groups also offer the existing shortcuts: `:group`, `:rectangle`, `:ellipse`,
`:text`, `:path`, `:image`, `:shader`, `:mask`, `:boolean`, `:star`, `:clip`, and
`:rich_text`. Use the bound `add` namespace for the full native/component catalog.
Snake-case attributes such as `font_size` map to native `font-size`; `name` sets
the layer name. `:show(false)` excludes an inactive subtree from rendering while
keeping its Lua handles; `:show(true)` restores it. `:unset("property")` restores a property's default. `:import(tree)`
attaches a copy of a native vector tree and returns its root handle.

The original `render(frame, props, composition)` table API is still accepted for
low-level generators. Define all node properties inline; stylesheets, selectors,
classes, and inherited style variables are not supported.

Use sequences to give a scene a time window and animate in local seconds:

```lua
local intro = scene:sequence {start = 3, duration = 2}
for i = 1, 4 do
  local title = intro:text {text = "Hello", y = i * 40}
  intro:on_frame(function(ctx)
    local delay = Layercake.animation.stagger(i, 0.1)
    title:set {opacity = Layercake.animation.ease(ctx.time, delay, delay + 0.4)}
  end)
end
```

Sequences create retained groups and automatically show them during
`start <= time < start + duration`. Their callbacks run only during that window,
after the composition's frame callback, in sequence creation order (and callback
registration order within each sequence). Setup still runs
once. Callbacks should calculate state from the supplied time, so arbitrary and
backward seeks give the same result. Inactive sequences retain their handles.
Zero-duration sequences never show or run callbacks.

`ctx.time` and `ctx.frame` are local to the sequence; `ctx.global_time` and
`ctx.global_frame` refer to the composition. Local frame values can be fractional
when a start time falls between frames. The context also includes `duration`
(seconds), `fps`, `width`, `height`, and `props`.
Nested sequence starts are relative to their enclosing sequence, including through
ordinary groups, and are visible only while every enclosing sequence is active.
Sequences accept ordinary group attributes alongside `start` and `duration`.
Define sequences during setup; their time windows are fixed.

`Layercake.animation.stagger(index, interval, start=0)` returns
`start + (index-1)*interval` in seconds. Indices are one-based positive integers;
intervals must be non-negative. Use the result with `ease`, `tween`, or a sequence's
`start` for staggered animation. The scene scheduling glue is embedded Lua.

`Layercake.utils.truthy(value)` preserves the ad's explicit truth convention: nil, false,
numeric zero, and the empty string are false; everything else is true (including
NaN, tables, and the string `"0"`). This differs from Lua's built-in truth rules.
`Layercake.utils.slice(array, start, finish)` makes a shallow array copy using a zero-based
inclusive start and exclusive finish; finish defaults to the array length.
It reads Lua indices `start+1` through `finish`, skips nil entries, and retains
false values and shared object references. Negative bounds are literal indices,
not offsets from the end. Bounds must be integers; at most 100,000 indices may be
visited. Rust implements both helpers.

Ready-made [data components](docs/data-components.md) display animated state as
numbers, meters, charts, rankings, timers, pictograms, and heatmaps.

Native number formatting and counters use explicit settings, independent of the
machine's locale:

```lua
Layercake.text.format_number(12345.6, {decimals=2}) -- "12,345.60"
Layercake.text.format_number(.875, {percent=true, decimals=1}) -- "87.5%"
label:set {text=Layercake.text.counter(ctx.time, {
  start=1, duration=2, from=0, to=12345.6, decimals=2, prefix="$",
})}
```

`format_number(value, options)` rounds to `decimals=0` (0–12 supported), with
halfway values rounded away from zero. Values use ordinary floating-point precision.
`grouping=true`, `group_separator=","`, and `decimal_separator="."` control separators;
`prefix` and `suffix` accept arbitrary strings. `percent=true` multiplies by 100 and
defaults the suffix to `%`. Rounded negative zero displays as zero.
`counter(time, options)` adds `start=0`, `duration=1`, `from=0`, `to=100`, and
`easing="out_cubic"`, accepting the same named/function easing as transitions.
It holds endpoint values outside the interval; zero duration changes at start.

`Layercake.math.noise(time, options)` returns smooth seeded value noise in [-1,1].
Defaults are `seed="layercake"`, `frequency=1` lattice interval per second,
`octaves=1`, `lacunarity=2`, and `persistence=.5`. Quintic interpolation keeps motion
smooth through lattice boundaries; 1–8 octaves can add finer detail. Octaves are
normalized to keep the output bounded. Frequency must be positive, lacunarity at
least 1, and persistence between 0 and 1. Use different string seeds for independent axes.

```lua
dot:set {x=200 + Layercake.math.noise(ctx.time, {seed="drift", frequency=.4})*40}
cameraOffset:set(Layercake.animation.shake(ctx.time, {
  seed="impact", start=2, duration=.8, amplitude=12, rotation=3,
}))
```

`shake` returns `{x,y,rotation}` offsets from independent noise channels. Apply it
to an inner group to retain the parent's base position. It shares the noise options,
defaulting to frequency 20 and two octaves, plus `start=0`, `duration=1`,
`amplitude=10` scene units, `rotation=2` degrees, `decay=2`, and `fade_in=.05` seconds.
Its envelope is `min(1, elapsed/fade_in) * (1-progress)^decay`; zero fade-in disables
the attack. It returns zero offsets outside its interval. Both helpers run in Rust,
use no global RNG, and produce identical results on repeated or reverse seeks.

Native layout helpers arrange explicit rectangular sizes:

```lua
local boxes, bounds = Layercake.layout.grid({
  {width=100, height=40}, {width=80, height=60},
}, {columns=2, width=400, gap=16, padding=12, align_y="center"})

-- Apply a layout directly to a group's immediate children, in authored order.
group:layout("stack", {direction="row", gap=16, align="center"})
group:layout("distribute", {direction="row", width=600})
```

`Layercake.layout.grid`, `.stack`, `.align`, and `.distribute` return a fresh array
of `{x,y,width,height}` boxes and a container bounds table without changing inputs.
Items supply non-negative `width` and `height` (missing sizes default to zero).
Options share `x=0`, `y=0`, uniform `padding=0`, and optional `width`/`height`;
omitted container dimensions fit the content and padding.

- `grid`: equal cells, `columns=1`, `gap=0` (or separate `gap_x`/`gap_y`),
  and `align_x`/`align_y` defaulting to `"start"`. Requested columns are retained
  even when some cells are empty.
- `stack`: `direction="column"` (or `"row"`), `gap=0`, cross-axis `align="start"`,
  and main-axis `justify="start"`.
- `align`: independently positions each item within the same container using
  `align_x` and `align_y`; items can overlap.
- `distribute`: like stack, with `justify="space_between"`; requires an explicit
  main-axis extent (`width` for a row, `height` for a column).

Alignment accepts `"start"`, `"center"`, `"end"`, or `"stretch"`. Justification
accepts `"start"`, `"center"`, `"end"`, `"space_between"`, `"space_around"`, or
`"space_evenly"`. Gaps remain minimum gaps when content exceeds the container;
children are not automatically shrunk. Grid gaps must fit the container.

`group:layout(kind, options)` applies those boxes and returns the group and bounds.
It includes hidden children, does not resize the parent, and does not recursively
lay out descendants. Coordinates are local to the group. Sizes are explicit,
untransformed boxes: text is not intrinsically measured, and rotation/scale do not
affect layout. Stretch writes new child dimensions. Call during setup or in a frame
callback to animate the container; the calculation has no time-dependent state.

For content-driven sizes, use `group:layout("stack", {auto=true, gap=16})`.
This persistent mode measures text, recursively arranges nested automatic
containers, and sizes their backgrounds after each frame's updates. See
[automatic layout](docs/automatic-layout.md) for a card that resizes with its text.

`Layercake.text.fit_text(text, options)` uses the renderer’s text shaper to measure plain text and
returns ready-to-use Text properties plus measurement metadata:

```lua
local props, metrics = Layercake.text.fit_text("Your next action is closer than you think.", {
  width=480, height=180, font_family="Inter", font_weight=600,
  min_font_size=16, max_font_size=64, max_lines=3,
})
props.x, props.y, props.color = 40, 80, "#ffffff"
scene:text(props)
```

It chooses the largest fitting whole-pixel size within the inclusive range
(defaults 12–72). Required `width` and `height` must be positive. `wrap="word"`
(default) wraps at word boundaries, splitting long words when necessary;
`wrap="none"` only honors explicit newlines. Wrapped edge whitespace is trimmed.
If the full text cannot fit at the minimum size, it limits the lines to the box
height and `max_lines`, then truncates at grapheme boundaries. `ellipsis=true`
adds `…` where space permits; disable it for plain truncation. A box too small
for a line returns empty text. Empty input measures zero by zero.

The returned properties preserve font settings and contain explicit line breaks
with `wrap="none"`, so the renderer uses the measured layout. Metadata includes
`width`, `height`, `font_size`, `line_height`, `lines`, `fits` (whether all original
text fit), and `truncated`. It measures logical text advances, not decorative
effects or glyph overhangs. Use it with plain Text, not RichText/HTML.

`Layercake.text.measure_text(text, options)` returns metadata without resizing or
truncating, using `font_size=32` by default and a required positive `width`.
Both helpers support `font_family`, `font_weight`, `font_style`, `font_ligatures`,
`letter_spacing`, and `line_height` (default: font metrics height × 1.15).
Layercake shapes text with Rustybuzz and resolves fallback fonts on the host. To use a custom font or a
Google Fonts family, declare it at composition level:

```lua
return Layercake.composition {
  assets = {
    {type = 'font', src = 'fonts/Inter-Regular.ttf'},
    {type = 'font', src = 'https://fonts.googleapis.com/css2?family=Roboto:wght@400;700'},
  },
  setup = function(scene)
    scene:text {text = 'Hello', font_family = 'Roboto', font_size = 48}
  end,
}
```

Local font paths are relative to the composition file. Direct HTTP(S) TrueType,
OpenType, TrueType collection, WOFF and WOFF2 URLs are supported. Stylesheet URLs ending in `.css`, or using a `/css` or
`/css2` endpoint, are also accepted; Layercake loads one supported source from
each `@font-face`. Use the font file’s internal
family name for `font_family`. Declared fonts download and register before
`setup`, so text measurement and the first Preview frame use them.
When a family has separate files for different writing systems, Layercake
checks the matching style and weight across those files before using a system
fallback. Preview watches local font files during playback. If a replacement
fails to load, the last working composition keeps its fonts.
Remote files are cached under the user's shared Layercake cache and reused on
later Preview starts and exports, including when offline. Missing or unsupported
declared fonts stop the render with an error. Undeclared families use system
fonts and fallbacks, which can differ between machines. Joined emoji use the
system color emoji font when available. Layercake can paint PNG glyphs and
solid color palette layers. For consistent output, install the same fonts on
the render machine.

Declare remote images, videos, and other files in the same `assets` list. Layercake
downloads them before `setup`, caches them across Preview and export processes,
and replaces matching image/video node `src` URLs with local cache paths. Use
`Layercake.assets.path(src)` to read a declared regular file during setup or to
pass its local path to another API:

```lua
local image = 'https://example.org/cover.png'
local video = 'https://example.org/clip.mp4'
local data = 'https://example.org/data.txt'
return Layercake.composition {
  assets = {
    {type = 'image', src = image},
    {type = 'video', src = video},
    {type = 'file', src = data},
  },
  setup = function(scene)
    local file = assert(io.open(Layercake.assets.path(data), 'rb'))
    local contents = file:read('*a')
    file:close()
    scene:image {src = image, width = 320, height = 180}
    scene:video {src = video, x = 320, width = 320, height = 180}
  end,
}
```

Local `image`, `video`, and `file` declarations are also accepted and checked
before setup. A declared remote URL must be used verbatim in `src` or
`Layercake.assets.path`. Undeclared remote media fails with an error. Cached
downloads retain the source URL's extension when present. Downloads stream to
disk with limits of 256 MiB for images, 4 GiB for videos, and 1 GiB for files;
cached copies are reused offline.

Input is limited to 65,536 UTF-8 bytes, font sizes to
1–4096 pixels, and `max_lines` to 1–10,000 (default 10,000).
Call during setup when text and bounds are static to avoid per-frame shaping.

### Data and HTTP in Lua

`Layercake.data.load(source[, format])` reads a local path relative to the
composition file or fetches an HTTP(S) URL. It infers `json`, `yaml`/`yml`,
`toml`, `csv`, and `txt` from the path, or accepts `"text"`, `"json"`, `"yaml"`,
`"toml"`, or `"csv"` explicitly. Text returns a Lua string (including arbitrary
bytes); structured formats return Lua tables. An options table supports `src`,
`type` (or `format`), `headers`, and `timeout_ms`:

```lua
local settings = Layercake.data.load('data/settings.toml')
local feed = Layercake.data.load {
  src = 'https://example.org/feed', type = 'json',
  headers = {Authorization = 'Bearer example'}, timeout_ms = 10000,
}
```

Use `Layercake.data.from_json`, `from_yaml`, `from_toml`, or `from_csv` to parse a string,
and `to_json`, `to_yaml`, `to_toml`, or `to_csv` to serialize a Lua value. For example,
`Layercake.data.from_json(response.body)` parses an HTTP response. Parsed null
values use `Layercake.data.null`; parsed empty arrays stay arrays when
serialized, and `Layercake.data.array()` creates an empty array explicitly.
TOML's root must be a table and TOML cannot represent null. Lua tables used as
arrays must have contiguous integer keys starting at 1. Parser errors raise a
Lua error. Date/time values in TOML become strings in Lua.

CSV parses as an array of rows, each an array of strings. The first row stays
in the result, so headers remain in their original order and values such as
`0012` remain strings. Quoted commas, double quotes, and line breaks are
supported. `to_csv` accepts an array of nonempty row arrays with scalar cells;
it writes CRLF line endings and quotes fields when needed. Empty CSV input
becomes an empty array.

When CSV is explicitly selected in an options table, `data.load` returns an
array of objects. By default it uses the first row as the keys and skips that
row. A `columns` table maps object keys to one-based column numbers; with
explicit columns, all rows are included unless `skip_first_row = true`.
`from_csv(text, options)` accepts the same mapping options. The plain
`from_csv(text)` and `load("people.csv")` calls keep row arrays.

```lua
local people = Layercake.data.load("people.csv", {format = "csv"})
-- {{name = "Ada", id = "0012"}, {name = "Milo", id = "0042"}}

local renamed = Layercake.data.load("people.csv", {
  format = "csv",
  columns = {person = 1, identifier = 2},
  skip_first_row = true,
})
```

For direct requests, use `Layercake.http.request{url, method, headers, body,
query, timeout_ms, max_bytes, follow_redirects}` or the `get`, `post`, `put`,
`patch`, `delete`, and `head` shortcuts. Each shortcut accepts a URL string or
an options table; `post(url, body)` also accepts a raw string body. Requests
return `{status, reason, url, ok, body, headers, raw_headers}`. `body` is a raw
Lua string, `headers` has lowercase keys, and `raw_headers` preserves each
name/value pair. HTTP error statuses return a response with `ok = false`;
transport failures and timeouts raise a Lua error. The default timeout is 30
seconds and the default response limit is 64 MiB. `data.load` raises on HTTP
error statuses. Requests run synchronously, so fetch static data during setup
rather than on every frame. For offline reuse, declare a remote `file` asset and
read `Layercake.assets.path(url)` during setup.

Native fitting and anchoring preserve authored source geometry:

```lua
local transform, crop = Layercake.layout.fit(
  {width=1920, height=1080}, {width=400, height=300},
  {mode="cover", align_x=.5, align_y=.5})
local viewport = scene:clip {x=100, y=100, width=400, height=300}
local content = viewport:group(transform) -- author children in 1920×1080 coordinates
local position = Layercake.layout.anchor({width=120,height=40},
  {width=400,height=300}, {align_x=1,align_y=1,offset_x=-16,offset_y=-16})
```

`fit(source, target, options)` accepts positive `width`/`height`, and optional
target `x`/`y`. It returns a transform (`x`, `y`, uniform `scale`, original
`width`/`height`, and zero anchors), plus the visible source crop rectangle.
`mode="contain"` retains the whole source; `"cover"` fills the target. Cover
requires a clip at the target bounds to hide overflow; the helper itself does not
create scene nodes or crop media. Put the transform on a group around an image,
video, or other artwork sized to the source rectangle. Inside a positioned clip,
use a local target starting at zero, as above, to avoid applying its offset twice.
`align_x`/`align_y` range from 0 (start) to 1 (end), defaulting to .5 (center).

`anchor(size, target, options)` returns an unscaled `{x,y,width,height}` box using
the same alignment options, plus `offset_x=0`/`offset_y=0`. It allows zero sizes
and oversized content; both helpers use logical rectangles, ignoring existing
transforms, and leave inputs unchanged.

Named timeline cues collect scene timing in one place:

```lua
local timing = Layercake.animation.timeline({
  {name="intro", duration=3},
  {name="features", duration=5},
  {name="closing", duration=2},
}, {start=0})
local cue = timing:cue("features")
local features = scene:sequence {start=cue.start, duration=cue.duration}
features:on_frame(function(ctx)
  -- Sequence callbacks already receive local time.
  title:set {opacity=Layercake.animation.fade(ctx.time, {duration=.5})}
end)
-- In a composition callback, sample with composition time instead:
local state = timing:cue("features", time)
-- state.time, state.progress, state.active
```

`timeline` snapshots an ordered array of uniquely named cues with non-negative
durations in seconds. Omitted starts follow the previous cue's end; an explicit
`start` is absolute in the caller's time coordinate system and allows gaps or
overlaps. Changing an earlier duration in the definitions and rebuilding the
timeline shifts subsequent implicit starts. Explicit starts remain fixed.
`timeline.finish` is the latest end (or the initial start for an empty timeline).
`cue(name)` returns a fresh `{start,duration,finish}` table. Supplying a time also
returns unclamped local `time`, clamped `progress`, and half-open `active`
(`start <= time < finish`). Zero-duration cues are never active and have progress
0 before their start and 1 at/after it. Unknown names and invalid/non-finite values
raise errors. Sampling is stateless and supports arbitrary forward/reverse seeks.

Reusable entrance and exit presets combine transform and visibility changes:

```lua
-- In a frame callback; i is a one-based item index.
if ctx.time < 3 then
  card:entrance(ctx.time, {preset="soft", start=.2, duration=.6, index=i, stagger=.1})
else
  card:exit(ctx.time, {preset="soft", start=3, duration=.6, index=i, stagger=.1,
    offset_y=-40})
end
```

`Layercake.animation.entrance(time, options)` and `Layercake.animation.exit(time, options)` return
`{x,y,scale,opacity,blur}` properties. Presets are `"fade"`, `"slide"` (fade plus
40-pixel vertical offset), `"zoom"` (fade plus .92 scale), and `"soft"` (default:
fade, slide, .92 scale, and 8-pixel blur). Customize them with `offset_x`,
`offset_y`, `hidden_scale` (multiplier), and `hidden_blur` (added blur).
Resting properties default to `x=0,y=0,scale=1,opacity=1,blur=0` and can be
overridden. Entrance moves from hidden to resting; exit reverses those endpoints.

Timing defaults to `start=0,duration=.6,index=1,stagger=0`. Each item's effective
start is `start + (index-1)*stagger`. Easing defaults to `out_cubic` for entrance
and `in_cubic` for exit; named or custom functions are accepted, with results
clamped to 0–1. Values hold outside the interval; zero duration jumps at the start.

`node:entrance(...)` and `node:exit(...)` apply the native calculation and return
the node. They share a snapshot of its resting properties captured at the first
call; explicit options override that snapshot. For a moving base, pass its current
position explicitly or animate a parent group. Choose one method per frame;
calling both makes the last call win. Sampling supports arbitrary reverse seeks.
These methods do not remove nodes or alter sequence visibility. Inside a sequence
callback, use its local time.

Native smooth tracking follows scalar or 2D keyframed targets with a controlled lag:

```lua
local follower = Layercake.animation.follow({
  {time = 0, value = {x = 40, y = 100}},
  {time = 1, value = {x = 400, y = 250}},
  {time = 3, value = {x = 80, y = 100}},
}, {half_life = .18})
-- In a frame callback:
dot:set(follower:sample(ctx.time))
```

`follow` copies its keyframes at construction. Times must be finite and strictly
increasing; values must all be numbers or all `{x, y}` points. Targets interpolate
linearly between keys and hold their final value afterward. The follower uses
first-order exponential damping: `half_life` is how long it takes to halve the
remaining distance to a stationary target (default .15 seconds, strictly positive).
Optional `initial` sets its initial value; otherwise it starts at the first target.
Before the first key it holds that initial value. Rust computes the closed-form response to
each linear segment and caches the knot values, so seeking is independent of frame
rate and playback history. This is smooth tracking without spring overshoot.

Native transitions share `{start=0, duration=1, easing="in_out_cubic"}` timing:

```lua
card:set {opacity = Layercake.animation.fade(ctx.time, {start=1, duration=.5})}
card:set(Layercake.animation.slide(ctx.time, {
  start=1, duration=.5, from_x=-200, from_y=0, to_x=0, to_y=0,
}))
local outgoing, incoming = Layercake.animation.crossfade(ctx.time, {start=2, duration=.6})
oldScene:set {opacity=outgoing}
newScene:set {opacity=incoming}

-- Create a clip and a content group inside it during setup.
local bounds, offset = Layercake.animation.wipe(ctx.time, {
  start=1, duration=.8, width=640, height=360, direction="left",
})
clip:set(bounds)
content:set(offset)
```

`fade` returns opacity interpolated between `from=0` and `to=1`; swap them to fade
out. `slide` returns `{x,y}` from `(from_x=0, from_y=40)` to `(to_x=0, to_y=0)`.
`crossfade` returns complementary outgoing/incoming opacity weights. These weights
use ordinary scene alpha compositing when applied to overlapping nodes.
`wipe` returns clip bounds and a counter-translation for its child content, keeping
that content stationary as the edge moves. Direction is `right` (default), `left`,
`down`, or `up`; `reverse=true` hides instead of reveals. Width and height are required
and non-negative. Put the clip inside a positioned group if the effect needs an
offset; reserve the inner content group's translation for the returned offset.

All transitions clamp time before/after their interval; zero duration changes at
start. Easing accepts a name from `Layercake.animation.easing` or a function. Fade, crossfade,
and wipe clamp eased progress to 0–1; slide allows easing overshoot. Use sequence-local
`ctx.time` inside sequence callbacks. No transition depends on previously sampled frames.

Native looping helpers accept time and a positive period in seconds. Optional
phase offsets are fractions of a cycle, and wrap in either direction:

| Helper | Behavior |
| --- | --- |
| `repeat_progress(time, period=1, phase=0)` | Repeats from 0 up to (excluding) 1; resets at each period. |
| `ping_pong(time, period=1, phase=0)` | Goes 0 → 1 → 0 over one full period. |
| `oscillate(time, period=1, from=0, to=1, phase=0)` | Sine wave; starts at the midpoint moving toward `to`. |
| `pulse(time, period=1, duty=.5, phase=0)` | Returns 1 during the first duty fraction of each cycle, otherwise 0. |

For example, `Layercake.animation.oscillate(ctx.time, 2, -10, 10)` moves smoothly between
-10 and 10 every two seconds. Duty must be between 0 and 1; all arguments must
be finite. Negative times wrap consistently, and results do not depend on prior
frames or playback direction. These functions run in Rust.

Native text reveal helpers keep combining marks, emoji sequences, and flags intact:

```lua
label:set {text = Layercake.text.typewriter("Hello 👩‍💻", ctx.time, {
  start = 1, stagger = .08, cursor = "▌", cursor_period = .8,
})}
-- Reveal complete words over two seconds instead:
label:set {text = Layercake.text.typewriter("One word at a time.", ctx.time, {
  start = 1, duration = 2, mode = "word",
})}
```

`Layercake.text.text_reveal(text, progress, mode="character")` returns a prefix at
clamped progress 0–1. Character mode uses Unicode grapheme clusters; word mode
uses Unicode word boundaries and includes punctuation/spacing after each word.
Punctuation-only text is a single word-mode unit. Inputs must be valid UTF-8.

`Layercake.text.typewriter(text, time, options)` uses seconds, with `start=0` and
`duration=1` by default. Alternatively, `stagger` sets a positive delay per unit;
the first unit appears after one delay. Do not combine duration and stagger.
Zero duration reveals everything at start. `cursor=true` uses `|`, or supply a
custom UTF-8 string. The cursor starts at the reveal start and continues blinking
after completion, with `cursor_period=1` and `cursor_duty=.5` by default.
`Layercake.text.cursor_blink(time, period=1, duty=.5)` returns a boolean for independently
animated cursors. Rust evaluates timing, cursor visibility and Unicode
text boundaries. All three helpers are deterministic on reverse seeks.

For ready-made confetti, sparks, dust, snow, trails, bursts and smoke, use the
[particle motion presets](docs/construction-styles.md#particle-presets).

```lua
scene:particles {
  width=640, height=360, duration=Layercake.seconds(8),
  style=Layercake.particles.smoke {count=80, seed=7},
}
```

The initial preset can live directly in the builder. Its `count` determines the
pool size; set a larger `capacity` when later `:motion` presets need extra slots.

Custom particle emitters create a fixed pool of retained ellipses and evaluate movement,
rotation, scale, color, gravity, and fading in one Rust call per frame.

```lua
local closing = scene:sequence {start = 31.5, duration = 4.5}
closing:particle_emitter {
  seed = "confetti", rate = 22, lifetime = 2,
  x = 640, y = 340, spread_x = 380, spread_y = 160,
  direction = -90, spread = 40, speed = {12, 45},
  spin = {-90, 90}, scale = {.6, 1.2}, end_scale = .1,
  fade_in = .2, fade_out = .6,
  colors = {"#d7b46b", "#82beb0", "#f4f0e6"},
}
```

`node:particle_emitter(options, groupAttributes)` returns an ordinary group handle.
Create emitters during setup. Time is in seconds relative to the enclosing
sequence (composition time otherwise). `start` defaults to zero; optional
`duration` stops emission but lets existing particles finish their lifetimes.
Both emission and lifetime end boundaries are exclusive. Seeking directly or
backward produces the same state without simulating intermediate frames.

`rate` is particles per second (default 20), and `lifetime` defaults to 2 seconds.
`capacity` defaults to `ceil(rate*lifetime)+1`, capped by validation at 10,000;
an explicitly smaller pool keeps the newest emissions. The first particle is
born at `start`. The string `seed` defaults to `"layercake"` and never changes
Lua's global random state.

`x`/`y` are the emission center; `spread_x`/`spread_y` are uniform half-widths.
`direction` is degrees (default -90, upward), and `spread` is the angular
half-width. `speed`, `rotation`, `spin`, `scale`, and `opacity` accept a number or
`{minimum, maximum}`. Speed uses scene units per second, spin degrees per second,
and `gravity_x`/`gravity_y` units per second squared. Defaults are speed `{20,40}`,
rotation `{0,360}`, spin 0, scale 1, and opacity 1. `end_scale` multiplies initial
scale at the end of life (default 1). `fade_in`/`fade_out` are fractions of the
lifetime (defaults .1/.3); zero disables that fade. `size` is the ellipse diameter
(default 3), and `colors` is a non-empty array (default white). Settings are copied
at construction; use the returned group for animated transforms.

For custom rendering, `Layercake.particles.particle_emitter(options):sample(time)` returns
an independent snapshot of the bounded pool. Entries contain `id`, `active`,
`x`, `y`, `rotation`, `scale`, `opacity`, and `fill`. Inactive slots have zero
opacity. Sampling and the scene adapter share the same native evaluator.

Lua can build [Rust paths](docs/engine.md#vector-geometry) directly without
generating or parsing SVG text.

```lua
local geometry = Layercake.path()
geometry:move_to(10, 20):line_to(80, 20)
  :quad_to(110, 40, 80, 60)
  :cubic_to(60, 80, 30, 80, 10, 20):close()
local shape = scene:path {data = geometry, stroke = "#ffffff", stroke_width = 2}

local triangle = Layercake.geometry.polyline({10, 10, 90, 10, 50, 80}, true)
scene:path {data = triangle, fill = "#d7b46b"}
```

`Layercake.path()` returns a mutable native builder. `move_to`, `line_to`,
`quad_to`, `cubic_to`, `close`, and `clear` return the builder for chaining.
Coordinates are absolute, finite numbers in local scene units. `polyline` takes
a flat list of x/y pairs and an optional `closed` boolean (default false).
Empty builders represent empty geometry. Fill uses the odd-even rule.
Reuse a builder by calling `clear()` and rebuilding it during a frame callback;
nodes referencing it pick up the new geometry automatically. A shared builder
updates every referencing node; use separate builders for independent shapes.
Frame snapshots retain their own geometry, so later mutation does not alter
earlier snapshots. Unchanged builders reuse their numeric representation.

`clone()`, `united(other)`, `subtracted(other)`, `clip_rect(x,y,width,height)`,
and `transformed {x,y,rotation,scale_x,scale_y,anchor_x,anchor_y}` return new
geometry without changing their sources. Transform anchors are local pixels.
`bounds()` returns `{x,y,width,height}`; `contains_rect(x,y,width,height)` checks
the entire rectangle against the filled shape, including holes and concavities.
`rotate_x(angle,cx,cy,perspective,plane_depth,hinge_depth)` projects a new path
around a horizontal hinge. Perspective defaults to 1024; both depth offsets
default to zero. The optional offsets let opposite faces of a solid flap share
one hinge while retaining visible thickness.

Path motion uses the same native geometry:

```lua
local route = Layercake.path():move_to(20, 100):cubic_to(100, 0, 300, 0, 400, 100)
-- Progress is clamped to 0–1. Position and tangent rotation can go straight into set.
arrow:set(route:sample(Layercake.animation.progress(ctx.time, 0, 3)))
local distance = route:length()
```

`path:sample(progress, options)` returns `{x,y,rotation}`. Constant speed is enabled
by default, using the Rust engine's cached arc lengths. Set `constant_speed=false`
to use the path's native curve parameter instead. `rotate=false` omits rotation;
`rotation_offset` adds degrees to the screen-space tangent angle. Empty paths sample
at `(0,0)`; zero-length paths sample at their current point with zero tangent rotation.
Geometry edits invalidate length caches automatically. Separate subpaths jump at
their joins—use a continuous path for continuous motion.

The Lua host transports numeric path elements and the fill rule. The renderer
can also read SVG path strings. Both use the same Rust parser for absolute
and relative moves, lines, quadratic and cubic curves, smooth curves, elliptical
arcs and closed contours.

The Rust engine highlights code with syntect’s built-in grammars and Layercake’s
bundled themes. The same syntax rules apply in Preview and export. Some language
names share a grammar. For example, TypeScript uses the JavaScript parser, so
type annotations can have different colors from those in a TypeScript editor.

```lua
local code = scene:code {
  code = "local answer = 42",
  language = "lua", theme = "dark",
  width = 600, height = 200, font_size = 20, line_height = 30,
}
code.lines[1]:set {opacity = 0.5}
code:set {code = "local answer = 43"}
```

`:code` accepts position/transform attributes plus `code`, `language`, `theme`,
`tab_size`, `width`, `height`, `font_family`, `font_size`, `font_weight`,
`line_height`, `padding_x`, `padding_y`, `radius`, and `background_opacity`.
Its `lines` are retained group handles for animation. Highlighting runs only when
source, language, theme, or tab size changes; position and opacity updates reuse it.
Content is clipped to the block's size. Blank lines and indentation are preserved.

`Layercake.text.code_languages()` and `Layercake.text.code_themes()` list available names.
Languages also accept file extensions such as `tsx`; `text` disables highlighting.
Themes accept their names or `dark`/`light`. Unknown names report an error.
For custom layouts, `Layercake.text.highlight_code(source, {language="lua", theme="dark"})`
returns `language`, `theme`, `foreground`, `background`, and `lines`. Each line has
`text`, escaped rich-text `html`, and `tokens` with text, style `type`, color,
bold/italic/underline/strike flags, and zero-based UTF-8 byte `offset`/`length`.
Multiline language state is preserved within a call; CRLF is normalized to LF.

Local Lua modules resolve relative to the composition. Preview accepts `.lua`
files, supports seeking, playback, export and source reload. Lua is trusted local
code; it is not a security sandbox.
An instruction limit catches runaway entry/render functions, and unsupported or
cyclic scene values return diagnostics. Retained properties are updated only when
changed; a topology change currently rebuilds the tree.

Optional metadata:

### Parameterized compositions

Declare inputs with `Layercake.inputs` and pass overrides through Preview or
`layercake-render --props '{"count":3}'`. Layercake validates resolved values
before setup: numbers and integers must match their type and `min`/`max` bounds,
enums must match a declared choice, and arrays and strings honor their length
bounds. Nested objects and arrays report the failing input path.

`calculate_metadata(inputs)` runs after defaults and prop overrides are resolved.
It can return `duration_in_frames` to set the composition length from inputs:

```lua
return Layercake.composition {
  inputs = {count = Layercake.inputs.integer {default = 2, min = 1, max = 10}},
  calculate_metadata = function(inputs)
    return {duration_in_frames = inputs.count * 30}
  end,
  setup = function(scene, inputs)
    scene:text {text = tostring(inputs.count)}
  end,
}
```

Preview updates its timeline when the inputs change. Export the full duration
with `layercake-render --lua composition.lua --frames all --frames-dir frames`.
An explicit `--duration` overrides the calculated duration. A fixed composition
can set `duration_in_frames` directly without a function.

For Lottie, GIF, animated WebP, APNG, and animated JPEG XL imports, see
[animated assets](docs/animated-assets.md).

For shutter-based animation sampling, see [temporal motion blur](docs/temporal-motion-blur.md).
It is available in the Export dialog and through `--motion-blur-samples`.
Nodes and groups can opt in with `motion_blur = true` while global blur stays off;
children inherit the setting and can opt out with `motion_blur = false`.

Caption subtitles and timed word highlighting are available through
`Layercake.captions` and `scene:captions`. See [captions](docs/captions.md) for
SRT import/export, grouping and optional local transcription.

Use `scene:video {src="footage.mp4", from=60, duration=300, loop=true}` for
timed video with embedded audio. See [video composition](docs/video-composition.md).

- `audio` accepts a soundtrack or an array of independently timed tracks, with
  source trimming, looping, pitch-preserving speed, volume callbacks and fades.
  Preview and export share the same mix; CLI `--audio` overrides it.
  See [audio composition](docs/audio-composition.md) for fields and examples.
  `scene.sfx:whoosh {0.5}` places built-in whoosh, click, key press, pop and impact
  effects during setup, using scene-local seconds and chainable table calls.
  Cues automatically join the Preview/export mix. Whoosh, click
  and key press are bundled recordings; playback needs no Python or runtime
  downloads. `scene.sfx:key_press {2.5, variant="linear"}` selects among `clicky`
  (default, A), `linear` (B) and `light` (C).
  The library also includes 20 CC0 presets for notifications, status cues, foley,
  sparkles and transitions.
- `shaders = {"./effect.frag"}` compiles declared GLSL with Naga
  at startup. Shader nodes refer to the declared source names. Reserved Layercake
  frame/time/resolution uniforms are provided by the renderer.
- `Layercake.state` binds timeline or derived values directly to properties, including
  shader parameters. For example, `width = 100 * Layercake.state.bounce(0.8, 1.6, 0.2)`
  repeats a full outward-and-return cycle every 20% of its creation scene’s duration.
  Local state belongs to its setup scene; `Layercake.state.global(value)` shares
  timeline data across scenes. All state changes are declared during setup through
  `count:set {200, at=Layercake.seconds(5)}` (or `value=200`), with zero duration
  by default and optional animation duration/easing. Every seek samples directly.
  Shared `scene:cue {at=Layercake.seconds(2)}` references synchronize element `:motion`
  and state `:set` changes without replay.
  Use `oscillate`, `tween`, `progress`, `ramp`, and other helpers to avoid
  frame callbacks for common motion. See [reactive values](docs/reactive-values.md).
- `Layercake.bg` provides packaged procedural backgrounds, used as the
  source of a `scene:shader` node. Animate their named parameters with
  `shader:set_params {glow=value}`. See [built-in backgrounds](docs/built-in-shaders.md).
- Apply [surface treatments](docs/surface-filters.md) and [motion filters](docs/motion-filters.md)
  to existing nodes with `effects={Layercake.fx.linocut {}, Layercake.fx.accordion {}}`.
  Effects run in array order. Group effects process the combined result of the
  children and their effects. See [built-in effects](docs/built-in-effects.md).
- Choose a [scenic](docs/scenic-backgrounds.md) or
  [graphic background](docs/built-in-shaders.md#graphic-backgrounds).
  Add [animated objects](docs/animated-objects.md) or
  [interface components](docs/ui-components.md) on top.
- `scene:shadertoy {code = [=[...]=], width = 1280, height = 720}` runs pasted
  ShaderToy Image GLSL with its standard clock and resolution inputs. Use
  `code_file` and `common_file` for composition-relative GLSL files. Named
  `uniforms` can be animated from Lua and read as `iParams.name`. Optional
  local `channels` provide `iChannel0` through `iChannel3`. See
  [ShaderToy Image shaders](docs/shadertoy.md) for the example and supported inputs.
- `stillRanges` accepts the existing `{from = 0, to = 59}` frame-range metadata.

CTest includes Lua integration, audio analysis, and Preview playback/export checks.
Export's Resolution menu supports 25%, 50%, 100% (default), 200%, and 400%,
independently of Preview resolution. The equivalent renderer option is
`--render-scale 50`: a 1920 × 1080 composition produces a 960 × 540 video or PNG
sequence while retaining its authored coordinates and layout.

Configure with `-DLAYERCAKE_ENABLE_VIDEO_TESTS=ON` to check encoding on a
Vulkan Video device. After building, run

```sh
devenv shell -- ctest --test-dir build-native -R '^render-gpu-video$' --output-on-failure
```

## Audio analysis

```bash
devenv shell -- ./build-native/layercake-analyze-audio soundtrack.wav \
  --output soundtrack.analysis.json --fps 60 --sample-rate 48000 --fft-size 2048
```

The analyzer decodes audio with FFmpeg libraries and writes per-frame RMS, peak, and
normalized low/mid/high frequency bands. The JSON includes timing metadata and a
SHA-256 hash of the decoded mono PCM. Failed analysis leaves existing output intact.

Preview discovers compositions from the nearest `.layercake-project` marker or
`CMakeLists.txt`; without a marker it uses the composition's own directory.

### Native connectors

`Layercake.geometry.connector(from, to, options)` returns three native Path objects: the
shaft, arrowheads, and optional animation overlay. Assign each to a Path node's `data`.

```lua
local shaft, heads = Layercake.geometry.connector(
  {x=40,y=100,width=160,height=80,anchor_x=1,anchor_y=.5},
  {x=600,y=200,width=160,height=80,anchor_x=0,anchor_y=.5},
  {kind="curve",progress=Layercake.animation.progress(time,0,1),arrowheads="end"})
line:set {data=shaft}
arrow:set {data=heads}
```

Anchors accept points (`x`,`y`) or rectangles (`width`,`height` default to zero).
Rectangle `anchor_x`/`anchor_y` are fractions from 0 to 1, defaulting to the center.
All coordinates share the receiving path's local coordinate system; transformed
scene nodes are not resolved automatically.

Options:

- `kind="straight"`: also `"elbow"` (three orthogonal segments) or `"curve"`
  (cubic Bézier).
- `axis="horizontal"`: or `"vertical"`; controls elbow routing and curve tangents.
- `bend=.5`: 0–1; sets the elbow's intermediate position or curve control offsets.
- `progress=1`: clamped to 0–1, drawing by path length; the end arrow follows the
  visible tip. Zero progress and coincident endpoints return empty paths.
- `arrowheads="end"`: also `"start"`, `"both"`, or `"none"`.
- `head_length=12`, `head_width=10`: non-negative scene units. Heads shrink when
  the visible shaft is shorter than the requested head length; zero disables them.

Use transparent fill and the same stroke on both paths. Heads are open V shapes,
so stroke width, cap, join, and color remain ordinary Path properties. Inputs are
unchanged; sampling supports reverse seeks. Coordinate magnitudes, rectangle sizes,
and head sizes are limited to one billion scene units. Elbows do not route around
obstacles; curves use endpoint-axis control points rather than automatic routing.

Optional flow animation uses the same route, including curved and elbow connectors:

```lua
local shaft, heads, flow = Layercake.geometry.connector(from, to, {
  kind="curve", animation="circle", direction="center-out",
  time=ctx.time, period=2, size=12,
})
line:set {data=shaft}
arrow:set {data=heads}
marker:set {data=flow}
```

- `animation="none"` (default), `"dashes"`, `"circle"`, `"rectangle"`, or `"rhombus"`.
- `direction="forward"` (default), `"reverse"`, `"center-out"`, or `"center-in"`.
  Center directions produce two branches from/to the path's length midpoint.
- `time=0`, `period=2`: seconds. Markers traverse their branch once per period;
  dashes advance one spacing per period. Motion loops, including negative times.
- `size=10`: marker diameter/side/diagonal in scene units. Rectangles and rhombuses
  turn with the path tangent. Use a filled overlay for markers.
- `spacing=40`, `dash_length=16`: positive scene units, with dash length no greater
  than spacing. Use transparent fill and a stroke for the dashed overlay.

The base shaft and arrowheads remain unchanged. Hide the base shaft if only moving
dashes are wanted. Flow follows the visible shaft when `progress` is below one;
zero-length connectors produce an empty overlay. At each loop boundary markers
restart at their origin. Sampling is deterministic and independent of previous frames.
Dash output is limited to 4096 segments per branch. Rust constructs the visible
shaft, arrowheads and moving overlay from the same sampled path.
`tests/fixtures/lua/connector_flow.lua` demonstrates all animations and directions.

### Native diagram shapes

`Layercake.geometry.diagram_shape(kind, options)` returns a closed native Path for the
body and a second Path for interior strokes (currently the cylinder lid; empty
for other shapes). Create these once during setup when dimensions are static:

```lua
local body, details = Layercake.geometry.diagram_shape("cylinder", {width=180,height=120})
scene:path {x=100,y=100,width=180,height=120,data=body,
  fill="#7bb2ff",stroke="#ffffff",stroke_width=2}
scene:path {x=100,y=100,width=180,height=120,data=details,
  fill="#00000000",stroke="#ffffff",stroke_width=2}
```

Available shapes are `rounded_rectangle` (process), `capsule` (start/end),
`diamond` (decision), `parallelogram` (input/output), `trapezoid`, `hexagon`
(preparation), `cylinder` (database), `document`, `cloud`, `callout`, `arrow`,
and `chevron`. Existing Rectangle and Ellipse nodes cover plain boxes and circles.

All geometry is local to the requested `width=160` and `height=100`; stroke may
extend beyond that box. Position, rotation, scale, fill, and stroke remain ordinary
Path properties. Shapes do not create labels or automatically attach connectors.
Cloud and document curves occupy the box but need not touch every box edge.

Options use scene units unless stated otherwise:

- `radius=12` (clamped by default to half the shorter dimension): rounded rectangle.
- `inset=width*.2`: slanted sides, hexagon tips, arrowhead length, chevron notch,
  and callout tail base width. Range: 0–width/2.
- `depth=height*.2`: cylinder end-cap control depth, document wave, and callout
  tail height. Range: 0–height/2.
- `shaft=.4`: arrow shaft thickness as a fraction of height, in (0,1].
- `tail=.3`: callout tail tip position as a fraction of width, in [0,1].

Explicit radius must be between zero and half the shorter dimension. Dimensions
must be positive and at most one billion. Options are validated even when unused
by the selected shape. Inputs remain unchanged.

### Experimental SVG morphing

`Layercake.geometry.morph(from, to, options)` prepares a Rust morph between
SVG XML strings, SVG files, native Paths, or dense `{data=nativePath, fill=color}`
layer arrays. Native contours must be closed and keep their coordinates; SVGs
fit the requested box. Relative filenames resolve beside the composition.
For scheduled morphs, use [morph motion styles](docs/construction-styles.md#shape-and-svg-morphs).
For manual sampling, prepare once in `setup`, then call `morph:sample(progress)` during animation:

```lua
local morph = Layercake.geometry.morph("from.svg", "to.svg", {
  width=256, height=256, samples=128,
})
local nodes = {}
for i, properties in ipairs(morph:sample(0)) do
  nodes[i] = scene:path {
    width=256, height=256, data=properties.data, fill=properties.fill,
  }
end
return function(ctx)
  for i, properties in ipairs(morph:sample(Layercake.animation.ping_pong(ctx.time, 4))) do
    nodes[i]:set(properties)
  end
end
```

The returned array has a stable length and contains native `data` paths and `fill`
colors. Progress clamps to 0–1. Sampling is independent of frame order. Each input
is fitted into the same box with its aspect ratio preserved. Defaults are 256×256;
`samples` is the number of points per contour (16–512, default 128).

For full SVG documents, usvg resolves basic shapes, path commands, transforms,
internal references and text outlines. It retains solid fills and opacity and
converts strokes to filled outlines. Rust pairs painted layers in drawing order
to preserve stacking at both endpoints. Within a layer, it matches contours by
position and area, samples them by distance and aligns their starting points
and directions. Unmatched contours collapse to or grow from their bounding-box
center. Unmatched layers also fade. Endpoints use the original geometry.
Intermediate frames use resampled polygons and interpolated colors.

This is an experiment, not universal SVG compatibility or semantic shape matching.
Different contour topology can produce pinching or crossings. Gradients, patterns,
masks, explicit clipping paths, filters, raster images, external references, animated
SVGs, and cosmetic strokes are rejected. Text depends on locally available fonts.
Convert unsupported effects to ordinary filled vector paths before importing.
Inputs are limited to 4 MiB, 128 painted layers, and 256 total paired contours;
output dimensions are capped at 16384. SVG painting uses resvg.
Ordinary `DOCTYPE svg` declarations (including PUBLIC and SYSTEM identifiers) are
accepted and stripped internally before rendering. External DTDs are not loaded;
internal DTD subsets and custom entity definitions remain unsupported.

See `tests/fixtures/lua/morph.lua` and `tests/fixtures/svg/` for the ring-to-star demo,
including a disappearing hole, changing colors, and an appearing outlined stroke.

- [Component collection](docs/component-collection.md): 14 comparison charts, instruments, profiling and presentation panels.
- [Motion graphic components](docs/motion-graphic-components.md): seven typography, scrolling, and mechanical builders.
- [Motion Toolkit](docs/motion-toolkit.md): 17 price, communication, chart, animation, graphic and social-media components.
- [Social Studio](docs/social-studio.md): 24 story, post, discovery, livestream, insights and planning components.
- [Motion props](docs/motion-props.md): seven input, paper, tabletop, and simulation components.
- [Motion extras](docs/motion-extras.md): four play and signal components.
- [Motion Workshop](docs/motion-workshop.md): three counting and ignition components.
- [Animated Props](docs/animated-props.md): poker chips, balloons and megaphones.
- [Instruments and outlines](docs/instrument-props.md): configurable speed dials, flowing hourglasses, and animated dashed outlines around child silhouettes.
- [YouTube controls](docs/youtube-controls.md): individual Subscribe, Like, and Notifications overlays plus a combined Like/Dislike/Subscribe/Notifications action bar with one cursor and a configurable click schedule. Silent by default with optional native click sound.
- [Component Studio](docs/component-studio.md): 10 typography, statistical, mechanical, design-control and paper components.
- [Motion graphics collection](docs/motion-graphics-expansion.md): Eight social graphics, presentation props and charts.
- [Frayed Fabric](docs/edge-stories.md): animated threads along opacity contours.
- [Living borders](docs/living-borders.md): six animated opacity-edge effects: Shoreline, Arc Weld, Chase Lights, Chain Drive, Contour Sonar, and Sand Erosion.
- [Extended component API](docs/extended-components.md): waterfall, funnel, scatter/bubble, histogram, media carousel, audio visualizer, measurements, formulas, and reactive tables.
- [Advanced component API](docs/advanced-components.md): Sankey diagrams, Gantt charts, treemaps, Venn diagrams, radar charts, box plots, and filmstrips.
- [Timed component API](docs/timed-components.md): captions with speaker labels and word highlighting; sequence diagrams with messages, activation bars, loops, and notes.
- [Analytical component API](docs/analytical-components.md): swimlanes, sunburst charts, and candlesticks with volume and indicators.
- [Explainer component API](docs/explainer-components.md): math derivations, chord diagrams, and calendar heatmaps.
- [Catalog refinements](docs/catalog-refinements.md): item animations, spacing, device frames, Lucide icons, QR styling, and runnable API examples.
- [LaTeX math](docs/extended-components.md#formula-block): offline vector equations, matrices, integrals, reactive expressions, and named term highlights and cancellation.
- [Teaching component API](docs/teaching-components.md): term-aware equation transitions, number lines, and geometry constructions.
