# Animated assets

Create imported animation nodes during composition setup. Paths resolve relative
to the Lua composition. They work in Preview, image/frame export, and MP4 export.
No JavaScript, browser, Node, or Python runtime is involved.

```lua
return Layercake.composition {setup=function(scene)
  scene:lottie {
    src='assets/loader.json', x=40, y=40, width=300, height=200,
    from=30, duration=180, loop=true, playback_rate=1.5,
  }
  scene:animated_image {
    src='assets/sticker.webp', x=380, y=40, width=200, height=200,
    trim_before=6, trim_after=42, loop=true,
  }
end}
```

`lottie` imports Lottie JSON, and `animated_image` plays GIF, animated WebP,
APNG (`.png` or `.apng`), and animated JPEG XL (`.jxl`). Use `image` for stills.

Both accept ordinary image-node transforms, opacity, masks, effects, and
`motion_blur`. Width/height default to the file's native size. Content fits inside
the requested rectangle, centered with its aspect ratio preserved.

## Timing and seeking

- `from`, `duration`, `trim_before`, and `trim_after` are **composition frames**,
  regardless of the asset's native FPS. Trim end is exclusive.
- `from=0`, `playback_rate=1`, and the full source range are defaults.
- Finite clips/images loop by default. `loop=false` hides them at the end.
- A looping clip remains visible until `duration` ends, or the composition ends.
- `sequence` groups give their children sequence-local timing.
- GIF, WebP, APNG, and JPEG XL playback use the file's individual frame delays.
- File loop counts are overridden by the node's `loop` option.
- Reverse seeks and out-of-order frame exports are deterministic.

For manual scrubbing, declare `source_time=0` at setup, then set `source_time`
(in **seconds**) on the node in the frame callback. This replaces automatic source
playback; `from`/`duration` still govern visibility. Source times must be finite and
non-negative. Manual finite-clip seeks past the end hold the last frame. Apply modulo yourself if desired.

## Metadata and external images

Lottie external images use their authored relative paths. Missing images fail
explicitly; no CDN fetch is performed.

Inspect dimensions and timing without rendering:

```lua
local info = Layercake.media.animation_info('loader.json', 'lottie')
assert(type(info)=='table', info) -- on failure, returns an explanatory string
-- info.width, height, duration (seconds), fps
```

Formats are `lottie` and `image`.

## Backends and current limits

- Lottie uses **Velato** with tiny-skia rasterization. Support depends on the
  Lottie features in the file. Arbitrary After Effects expressions, plugins
  and `.lottie` ZIP containers are not supported.
  Sampling is quantized to the Lottie file's authored frame rate.
- GIF, WebP and APNG use the Rust image decoders. JPEG XL uses jxl-oxide.
  Frame durations come from the file. Seeking selects a frame by its end time,
  including when the frame delays differ.
- Animation decoding and vector rasterization run on the CPU. The resulting
  texture can be composed and encoded on the GPU.
- The cache is local to the renderer. Reload the composition after editing an
  asset that changes the intrinsic dimensions, duration or frame rate.
- The main asset must fit within 64 MiB and 16,777,216 pixels. GIF, WebP and
  APNG keep up to 128 MiB of decoded frames per asset. Seeking outside that
  cache reopens the in-memory source. For JPEG XL the renderer indexes the
  displayed frames and asks the decoder to reconstruct the requested frame.
