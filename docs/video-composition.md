# Video composition

Use `scene:video` (or `group:video`) to place a video in a Lua composition.
Dimensions default to the source dimensions. Other visual properties, including
position, opacity and transforms, work like those on image nodes.

```lua
return Layercake.composition {
    setup = function(scene)
        scene:video {
            src = "footage.mp4",
            x = 80, y = 80, width = 1280, height = 720,
            from = 60, duration = 600,
            trim_before = 120, trim_after = 360,
            playback_rate = 1.5,
            loop = true,
            volume = 0.5, fade_in = 30, fade_out = 30,
        }
    end,
}
```

Timing fields use composition frames, not the source video's FPS:

- `from`: first timeline frame, default 0. Inside a sequence this is relative to
  that sequence. Nested sequence starts are accumulated and ends clip the video.
- `duration`: exclusive timeline length. Defaults to the trimmed source length
  divided by speed. Specify a longer duration to repeat a looping clip.
- `trim_before`, `trim_after`: inclusive start and exclusive end in the source;
  defaults to the whole video. The range must be inside the source duration.
- `playback_rate`: positive constant multiplier, default 1.
- `loop`: repeat the trimmed segment; default false. Non-looping clips disappear
  at the source end even if `duration` is longer.
- `muted`, `volume`, `fade_in`, `fade_out`: embedded audio controls, with the same
  semantics as [audio tracks](audio-composition.md). Embedded audio is enabled
  by default if the file has an audio stream; silent videos work without one.

Embedded audio shares trimming, speed, looping and placement with the video and
is mixed with any composition-level audio tracks. Speed changes preserve audio
pitch. Preview and export use the same audio mix. Volume callbacks use video-local
timeline time. Fades end at the visible clip end, including sequence clipping.

Video source/timing/audio options are fixed at setup. Animate visual properties
on the returned node with `set`. Ordinary group opacity or manually hiding a
video changes its picture, not its audio; use `muted` or a volume callback for
sound. Sequence starts containing video must be non-negative. Reverse playback
and animated speed are not supported.

Layercake reads source metadata directly with libavformat. Moving video takes
priority over cover art. For a rotated clip the default dimensions follow the
display orientation. The software decoder applies rotation and mirroring when
reading the requested frame, including backward seeks and loop resets.

## Hardware decoding

The default `--hardware-decoder none` decodes video on the CPU. To use Vulkan
Video for input, pass `--backend vulkan --hardware-decoder vulkan`. The
device, driver and FFmpeg build must support the input codec and profile.
The GPU conversion path also requires FFmpeg's libplacebo filter. An explicit
request for an unavailable decoder fails with an error.

The Vulkan renderer samples the converted image as a texture. Trims, speed
changes, looping, 90-degree rotations and mirroring can all use this path.
Arbitrary-angle display matrices and effects that need CPU pixels can
require a readback. PNG output and CPU encoders read the final frame.
Use [direct H.264 export](export-formats.md) to keep the composited frame
on the device through encoding.

With `--profile`, check `gpuDecodedVideoFrames`, `gpuVideoFrameCacheHits`,
`gpuVideoTextures` and `videoReadbacks`. Two layers can sample the same
decoded frame. Set `LAYERCAKE_DISABLE_VIDEO_RETENTION=1` to compare
playback without decoder or frame reuse.
