# Water Stream

`Layercake.fx.water_stream` adds a flowing water ribbon to opacity contours,
including internal holes, partial-alpha boundaries and physical image borders.
Color changes inside opaque artwork do not create water edges. The filter
works on images, native text, shapes and groups through Vulkan or OpenGL.
The software renderer reports it as unsupported.

```lua
local outlined = scene:group {
  x=80, y=80, width=840, height=520,
  effects={Layercake.fx.water_stream {width=18, ripples=.8, foam=.65}},
}
outlined:image {x=80, y=80, width=680, height=360, src='graphic.png'}
outlined:set_effect_params(1, {foam=.4, color='#207dcc'})
```

## Controls

| Control | Default | Meaning and range |
|---|---|---|
| `amount` | `1` | Effect blend, 0–1. Zero is an exact bypass. |
| `width` | `12` | Full ribbon width in captured-layer pixels, 2–28. |
| `ripples` | `.7` | Moving surface highlights, 0–1. |
| `foam` | `.65` | Pale froth and small eddies, 0–1. |
| `turbulence` | `.55` | Surface distortion, 0–1. |
| `depth` | `.65` | Channel and bank shading, 0–1. |
| `color` | `{.1,.55,.86}` | Water color. |
| `foam_color` | `{.85,.98,1}` | Foam color. |
| `seed` | `953` | Repeatable surface arrangement, 0–65535. |
| `speed` | `.35` | Animation rate, −100–100. Zero freezes; negative values reverse. |
| `phase` | `0` | Clock phase, −10,000–10,000. |
| `time_offset` | `0` | Clock offset in seconds, −100,000–100,000. |

Colors accept `#RRGGBB` or three-element RGB vectors and clamp to 0–1.
Unknown options, invalid colors and nonfinite numeric values are rejected.
All controls accept reactive values and `set_effect_params` updates.
Motion uses `phase + (composition_time + time_offset)*speed`, so seeking is
deterministic. Turning off ripples, foam or depth leaves the water body visible.

The ribbon is centered on the alpha boundary. Its banks use the nearest
subpixel contour distance and pixel-aware antialiasing to stay smooth around
curves, diagonal strokes and corners. The source's alpha coverage is preserved;
empty input remains empty. Wide ribbons can cover narrow text strokes.

## Padding

Effects cannot draw beyond their capture bounds. Put the source inside a
larger transparent group and apply the filter to that group. Leave at least
`width/2 + 3` pixels of padding around it. For stacked filters, add their
margins; each filter receives the preceding filter's output.

## Other edge effects

The nine-effect [Edge Collection](edge-collection.md) includes Water Stream,
money and lava streams, Sketched Border, God Rays, Speed Lines, Glitch Border,
Police Tape and Neon Tube. God Rays and Speed Lines draw inward within the
original alpha; Sketched Border redraws in discrete held poses.

The older [fire, smoke, lightning and vines](edge-source-filters.md) remain
available. Fire and smoke accept `color`; fire also accepts `core_color`.

```lua
Layercake.fx.burning_fire {color='#287dff', core_color='#d7f2ff'}
Layercake.fx.smoke {color='#b376e0'}
```

## Validation

After [building with GPU tests enabled](../README.md#build-and-test),
run the scene and graphics suites with

```sh
devenv shell -- ctest --test-dir build-native -R '^(engine-scenes|engine-gpu)$' --output-on-failure
```

Native tests cover smooth curved banks, thin horizontal/vertical/diagonal
strokes, tiny dots, fractional placement, alpha-only placement, internal holes, physical borders, partial
coverage, empty input, controls/colors, seeking, freezing/reversal, opacity,
filter ordering and bypass.
