# Layercake engine

Layercake is a Cargo workspace with two crates. The [engine](../src/engine)
provides the Lua host, render worker, export CLI and audio analyzer. The
[egui editor](../src/preview) shares the engine’s request types and runs
rendering and media work in separate processes.

| Program | Role |
| --- | --- |
| `layercake-preview` | Playback, editing inputs, inspecting layers and starting exports |
| `layercake-lua-host` | Evaluate a composition for Preview, watch its sources and mix audio |
| `layercake-render-worker` | Maintain a render stream or decode media for the editor |
| `layercake-render` | Render a frame, a sequence, a movie or a soundtrack |
| `layercake-analyze-audio` | Compute timing suggestions and write the analysis cache |

## Building

Follow [Build and test](../README.md#build-and-test) for the pinned toolchain.
[CMake](../CMakeLists.txt) runs [Cargo](../packaging/cargo_build.py), stages
its executable artifacts and defines installation and CTest targets. Cargo
owns the Rust dependency graph. The `native` engine feature enables the
renderer, Lua and media libraries. Preview also builds independently with
the engine’s default features disabled.

The [build script](../src/engine/build.rs) generates bindings against the
installed FFmpeg headers. It embeds sorted asset tables for shaders, icons
and sounds. The [notice generator](../packaging/notices.py) checks every
locked package and writes the desktop license inventory shipped alongside
Layercake’s MIT license.

## Retained scenes

The [Lua collector](../src/engine/src/lua/delta) reads each frame on the
session thread. A managed branch supplies its identity, topology and dirty
keys through the Lua journal. The collector compares ordinary nodes by
value and uses the changed keys for managed nodes. It commits only after
the frame, marker and timeline callbacks succeed. A failed acknowledgement
forces a fresh snapshot because some Lua keys may have already been cleared.

The worker and the in-process export session use the same
[Rust graph](../src/engine/src/scene/graph). A batch stages links and
properties against the last committed snapshot. Nodes have a stable
authored ID and a slot generation, so replacing a node cannot accidentally
reuse its previous draw. A rejected batch leaves the renderer's view
unchanged. The graph checks for cycles and repeated children. It limits
paths to 128 levels below the root because the inspector and 3D renderer
also consume nested trees. Lua keeps its existing 64-level limit.

Each composition retains its own validated shader definitions.
The [schema](../src/engine/src/scene/schema) defines primitive properties,
aliases, inspector metadata and the revisions affected by an edit.

The [planner](../src/engine/src/scene/graph/prepare) resolves layout and
inherited context, orders draws and decides which cached subtrees are still
usable. A text color edit can preserve font layout. Changing a group's
opacity can reuse the children's local paint. When a sibling edit changes
which text or rectangle receives group layout, the planner updates both
the old and new items. Isolated shader inputs and group effects start a
separate drawing context.

Prepared layers hold the geometry, paint, clips and transforms that both
renderers consume. See [incremental scenes](incremental-scenes.md) for
the setter protocol and profiling counters.

## Vector geometry

The [Rust geometry module](../src/engine/src/geometry) owns paths for Lua,
Preview and export. It converts SVG path data and native builders to the
same sequence of moves, lines and cubic Béziers. Each path carries an
odd-even or winding fill rule. A close returns to the contour's origin,
and a later drawing command begins another contour. The scene protocol
keeps its numeric `elements` triples and `fillRule` field. The in-process
adapter borrows the scene value directly.

Clones share geometry, bounds, cumulative lengths and encoded values until
edited. Sampling looks up the active segment by distance and evaluates
its tangent in screen coordinates. Trimming splits the original curves.
Connector labels cut the visible centerline after the reveal, preserving
pen lifts and joining the surviving ends at a closed contour's seam.

Rust constructs rectangles, ellipses, polygons, stars, diagram shapes,
QR cells and particle outlines. It also matches and resamples contours
for vector morphs. Sampling either endpoint returns the original path.

[Filled regions](../src/engine/src/geometry/region.rs) use Clipper2 in Rust.
The [path renderer](gpu-path-geometry.md) shares the fill and stroke geometry
between software paint and the two GPU backends.

## Applying a frame

[Frame preparation](../src/engine/src/export/sequence.rs) evaluates the Lua
timeline and applies its changes to the retained scene. It resolves layout,
captures the active layer list and chooses motion blur samples at their
authored times. A direct seek and a sequential render use the same frame
coordinates. Each worker owns its timeline and render caches.

The [software renderer](../src/engine/src/paint/renderer.rs) paints into a
premultiplied BGRA surface. It rasterizes paths with tiny-skia, uses resvg
for SVGs and applies effects to image rows. The [text engine](../src/engine/src/paint/text)
selects fonts, segments bidirectional text, shapes runs with Rustybuzz and
obtains outlines from the same glyphs used for measurement. Declared fonts
are scoped to the rendering session. WOFF and WOFF2 are decompressed before
registration. Replacing the active fonts invalidates cached shaping results.
When no system family is available the renderer can use the fonts bundled
with Preview. Emoji sequences use a color face when available. The renderer
supports PNG bitmap strikes and solid COLR palette layers. Complex COLR
gradients and clipping fall back to the base outline. The [image reader](../src/engine/src/media/assets.rs) uses
the same display orientation when reporting dimensions and decoding pixels.

The [GPU planner](../src/engine/src/paint/renderer/hardware.rs) groups draws
into offscreen passes. A draw can use an analytic shape, a path coverage
buffer, a texture uploaded from the CPU or an earlier GPU result. Both
[Vulkan](../src/engine/src/gpu/vulkan.rs) and
[desktop OpenGL](../src/engine/src/gpu/opengl.rs) execute these passes.
See [mixed rendering](vulkan-mixed-rendering.md) for ordering, transfer
and synchronization details.

## Effects and compositing

The [capture planner](../src/engine/src/scene/capture.rs) resolves matte
sources, including references to later layers. It tracks hidden sources
separately from their contribution as mattes. Software and GPU composition
use the same layer order. A transition consumes two images and the settings
for the requested time. A group effect can consume all its children.

[Shader declarations](../src/engine/src/lua/shader.rs) accept GLSL.
The host validates each distinct source with Naga and stores the GLSL in
a session directory keyed by content. The renderer compiles it for the
selected backend and reads the reflected
uniform offsets and sampler bindings. For Vulkan, the compiler splits
a combined GLSL sampler into a texture at the original binding and a
sampler at that binding plus 32. OpenGL receives the original GLSL.
Custom fragment shaders must use syntax supported by Naga’s GLSL frontend.
Built-in shaders use
`layercake://shaders/name.frag` and are embedded in the executable.
Preview keeps these immutable programs between reloads. Reloading drops
cached file sources and channel images. The graphics backend retires a
replaced program after the last batch using it finishes. The worker's
`gpuPrograms` metric counts the live device programs.
For older shader packages that include desktop GLSL, the renderer can
recover that source, restore the standard bindings and compile it again.
Binary-only packages require the original GLSL file.
See [built-in shaders](built-in-shaders.md) and [ShaderToy](shadertoy.md).

The [3D renderer](../src/engine/src/world) evaluates transform hierarchies,
clips, skinning and morph targets at the requested time. It builds spatial
bounds and material tables for a GPU shader that traces primary and shadow
rays. A viewport produces a texture for subsequent composition passes.
The [resource cache](../src/engine/src/world/retention.rs) tracks the byte
costs of geometry, clip data and textures. It checks file versions for the
model and its external dependencies before reusing a cached import.
See [3D scenes](3d-scenes.md).

## Preview and its worker

The [client](../src/preview/src/backend.rs) starts the
[worker](../src/engine/src/worker.rs) with `--render-stream`.
Each line of JSON includes the retained scene changes, frame, backend,
dimensions and preview scale. Preview forwards every mutation in order and
coalesces seeks while a request is in flight. The response header identifies
the completed frame, its dimensions and timings. On request it also contains
the layer tree, selected properties and resources.

The worker writes premultiplied RGBA pixels to alternating files in a private
directory created by the client. It replaces a mapping when its size changes.
The next render request acknowledges the previous copy. If mapping fails,
the header is followed by exactly `bytes` bytes on the same pipe.
`LAYERCAKE_PREVIEW_PIPE=1` forces the inline transport.

Short-lived workers handle image and video thumbnails, streaming video and
PCM decoding. Bounded queues limit read-ahead. The client presents frames
using source timestamps and stops the child when the input changes.

## Export and media

The export dialog and CLI use [the same request type](../src/engine/src/export/options.rs).
Frame ranges are inclusive. [Worker threads](../src/engine/src/export/workers.rs)
pass ordered frames through bounded channels. The scheduler keeps a still
range on one worker. Encoder errors close the channels and stop outstanding
producers. The output thread commits the file only after it receives an
explicit end marker and verifies that the full frame range was written.
Direct H.264 export submits the final Vulkan texture for NV12 conversion
on the encoding device. The compute shader handles the normal path.
FFmpeg's libplacebo filter provides the alternative conversion path.

The [media engine](../src/engine/src/media) selects tracks, feeds packets
to FFmpeg, drains delayed frames and chooses presentation timestamps. It
tracks file versions and budgets decoded pixels separately from the four
open video decoders. The [Vulkan decoder](../src/engine/src/media/video/hardware.rs)
converts frames to textures on the device thread. A queued frame references
a file and timestamp so a decoder never crosses a thread boundary.
See [hardware decoding](video-composition.md#hardware-decoding).

Lua evaluates track volumes on the session thread. Rust mixes 48 kHz
stereo blocks, reuses up to one second of short loops and calculates gains
relative to the original composition timeline. Native movie export sends
this stream directly to the muxer. Preview requests a seekable float WAV
in a temporary directory. The client reads the mix or a clip's stereo
PCM stream on a producer thread. The CPAL callback consumes a bounded
queue at the output device's sample rate. It never waits on file I/O.
For waveform display the worker sends mono PCM at 8 kHz. The Rust engine
retains at most 2,048 peaks, merging adjacent bins as longer clips arrive.
See [composition audio](audio-composition.md) and [export formats](export-formats.md).

## Lua sessions

[The runtime](../src/engine/src/lua) embeds [the Lua source modules](../src/lua/modules)
with stable chunk names. Installed programs need no copy of the source tree.
A composition can still load local Lua files relative to its own directory.
The runtime preserves the distinction between `Layercake.seconds` and
`Layercake.animation.seconds`.

Lua functions call Rust for easing, interpolation, layout, timelines,
animated asset timing, noise, number formatting and particles.
The [caption runtime](../src/engine/src/lua/captions) reads and writes
SRT, groups cues and samples overlapping tracks. It counts UTF-16 code
units so word highlights and movement align with the rendered text.
The host uses syntect to highlight code, RaTeX for vector math and a Rust
QR encoder. Data and asset loaders use the composition
directory as their base. Lua scripts are trusted programs and can access
local files.

## Verification

`ctest --test-dir build-native --output-on-failure` runs the native engine,
[scene and pixel tests](../tests/engine), [executable tests](../tests/native),
Preview checks, Lua host protocol and generated LuaLS definitions. Fixtures
include forward, repeated and reverse seeks. Tests generate media in private
temporary directories. On Linux the cancellation test checks that stopping
an export also stops its workers.

Enable device tests for Vulkan and OpenGL comparisons and Vulkan Video.
For a performance comparison use an unchanged composition and the same
hardware, fonts, encoder settings and frame range. Compare timestamps and
decoded audio as well as frame pixels. Look at individual frames around
transitions when edge coverage or text rasterization differs.
