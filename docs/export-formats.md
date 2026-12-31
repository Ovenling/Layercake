# Export formats

The Preview Export dialog and `layercake-render` support these outputs:

| Output | CLI selection | Container | Transparency |
|---|---|---|---|
| H.264 | `--codec h264` | MP4, MOV, MKV | No |
| H.265 / HEVC | `--codec h265` | MP4, MOV, MKV | No |
| VP9 | `--codec vp9` | WebM, MKV | `--transparent` |
| ProRes HQ | `--codec prores` | MOV | No |
| ProRes 4444 | `--codec prores --transparent` | MOV | Full alpha |
| Animated GIF | `--codec gif` | GIF | `--transparent` (binary alpha) |
| PNG sequence | `--frames-dir path` | Numbered PNGs | `--transparent` |
| Audio only | `--audio-output path` | WAV, FLAC, MP3, M4A, Opus/Ogg | N/A |

Paths must have a compatible extension. The CLI rejects incompatible containers
and H.264/H.265 transparency instead of silently discarding alpha.

```sh
# A 10-second composition at 60 fps:
layercake-render --lua composition.lua --fps 60 --duration 600 --frames 0:599 \
  --codec h265 --video-output output.mp4

layercake-render --lua composition.lua --fps 60 --duration 600 --frames 0:599 \
  --codec prores --transparent --video-output overlay.mov

layercake-render --lua composition.lua --fps 60 --duration 600 --frames 0:599 \
  --codec vp9 --transparent --video-output overlay.webm

layercake-render --lua composition.lua --fps 30 --duration 300 --frames 0:299 \
  --codec gif --video-output animation.gif

layercake-render --lua composition.lua --fps 60 --duration 600 --frames 0:599 \
  --audio-output soundtrack.flac
```

## Video bitrate

For H.264, H.265 and VP9, choose **Video bitrate** under **Additional export
settings** in Preview. Enter the target in Mbps. The control accepts three
decimal places. Enter zero to return to **Auto**.

The CLI takes whole bits per second or decimal SI suffixes. For example,
`--video-bitrate 2500000`, `--video-bitrate 2500k` and `--video-bitrate 2.5M`
request the same rate. The range is 1,000 to 1,000,000,000 bits per second.
The option requires `--video-output`.

```sh
layercake-render --lua composition.lua --frames all --codec h264 \
  --video-bitrate 3M --video-output output.mp4
```

The encoder treats the value as a video target. Actual rates vary with the
encoder, motion, clip length and still-frame holds. Audio and container bytes
also contribute to file size. A target overrides the default software quality settings. Omitting the option preserves the existing defaults,
including a 20 Mbps target for direct Vulkan H.264.

## Transparency

In Preview's Export dialog, select VP9, ProRes, GIF, or PNG and check **Preserve
transparent background**. This clears unpainted areas to transparent. It does not
remove an authored opaque background rectangle or image; remove that from the
composition when creating an overlay. Partial opacity is preserved by VP9 and
ProRes 4444, including motion-blur samples. ProRes switches from HQ (10-bit 4:2:2)
to 4444 (10-bit 4:4:4 plus alpha) automatically.

GIF has only one transparent palette entry: opacity below 50% becomes transparent,
and opacity above that becomes opaque. GIF timestamps have centisecond precision;
prefer 25/50 fps or another rate that divides 100 for evenly spaced frames.

Some players show a black background for transparent media. That does not mean
alpha was lost. FFmpeg's default VP9 decoder may ignore alpha; explicitly select
`-c:v libvpx-vp9` before `-i` when decoding transparent VP9 for compositing or tests.

## Encoding paths

The native encoder supports H.264, H.265, VP9, and ProRes. H.264 retains its direct
Vulkan GPU path. H.265 tries available hardware encoders and falls back to Kvazaar.
HEVC uses CPU frame delivery even when a hardware encoder is available. ProRes and transparent
VP9 use software encoding and CPU frame readback. `--hardware-encoder none` forces
software encoding. All formats use the linked FFmpeg libraries. The renderer
accepts `--encoder native` and defaults to it when omitted.

Software H.264 uses OpenH264 and software H.265 uses Kvazaar. Both
require even dimensions for 4:2:0 color. For sizes such as 1920×1082, the
HEVC encoder receives padded blocks. The stream signals the original visible
area so the image is neither stretched nor clipped. OpenH264 uses parallel
slices on larger frames and disables frame skipping. With no bitrate target,
Kvazaar uses eight-frame groups with four reference frames and QP 16.
It references only earlier frames, so variable-duration frames stay in
presentation order. Explicit bitrate targets keep the previous flat
prediction structure. The default quality settings differ from x264 and x265.
Expect different file sizes and pixels.
Set a video bitrate when size matters. Existing explicit requests for
`libx264` and `libx265` need to change to `none` for CPU export.

For direct Vulkan H.264, use `--backend vulkan --workers 1`
with `--hardware-encoder h264_vulkan` and omit `--frames-dir`. The renderer
uses the FFmpeg Vulkan device and converts the finished composition to
limited-range BT.709 NV12 with a compute shader. The encoder receives a
Vulkan frame. This avoids reading the composited frame back to the CPU.
Use `--profile` to see the device, conversion method and frame counts.
If the compute converter cannot start, the renderer tries the libplacebo
filter supplied by FFmpeg. Set `LAYERCAKE_DISABLE_GPU_NV12=1` to exercise
that filter explicitly. `LAYERCAKE_PROFILE_GPU_NV12=1` reports the converter
without the full per-frame profile.
With `--hardware-encoder auto`, the CLI also tries other available encoders.
If direct Vulkan encoding fails to initialize, it reports the reason on
standard error before trying an encoder that accepts frames from CPU memory.

Parallel exports use worker threads. Each owns a Lua session, render state
and decoders. Bounded queues feed one encoder in presentation order. The
scheduler interleaves frames unless the composition declares still ranges,
in which case a worker keeps its entire range and can reuse the rendered
frame. Set `--frames-dir` to keep numbered PNG frames.

For Vulkan and OpenGL exports to host memory, `--readback-depth N` limits
the number of GPU transfers in flight. At `1`, the renderer waits for each
frame. At `0` (the default) it chooses a depth of up to two. The renderer
can reduce the depth to limit memory use. Vulkan hardware decoding and
CPU motion-blur accumulation keep transfers synchronous. Direct Vulkan
encoding uses its own frame pool and skips the final pixel readback.

With `--profile`, the process report includes `peakReadbacks` for deferred
transfers. A per-frame `transferLatencyMs` can include time spent working on
other frames. The host time for submission and collection is reported
separately in `gpuSubmitMs` and `readbackMs`.

GIF exports are silent and loop indefinitely. The first pass builds a
shared palette and saves lossless frames in a temporary directory. The
second pass applies Sierra dithering and writes the animation. Allow disk
space for these intermediate frames. The exporter removes them when done.

Video soundtracks use AAC for H.264/H.265, Opus for VP9, and 24-bit PCM for ProRes.
Multitrack timing, looping, speed, animated gains, and fades use the existing native
composition mixer. The selected output frame range also selects the audio range.

## Audio only

`--audio-output` requires `--frames start:end` and cannot be combined with
`--video-output`, `--frames-dir`, or `--transparent`. It evaluates composition audio
and writes the mixed soundtrack without initializing a renderer or encoding video.
Compositions without audio produce silence of the requested duration. `--audio`
can override the composition soundtrack with a file, using the existing loop/pad
behavior from the beginning of that file.

WAV is 24-bit PCM; FLAC is lossless; MP3 uses quality 2; AAC/M4A and Opus use 192 kb/s.
Lossy formats may contain encoder delay/padding; sample-exact interchange should
use WAV or FLAC. Preview shows the current export phase and its elapsed time.
Exports interleave audio and video in one atomic output. GIF palette generation
and encoding each report their own progress by frame count. Encoder drain,
container writing, file commit, and audio mixing use an activity indicator when
there is no measurable total. Completion appears only after the exporter succeeds.
Audio formats hide video-only controls while retaining the output range.
