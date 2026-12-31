# Abstract backgrounds

These four [built-in backgrounds](built-in-shaders.md) fill an opaque
shader node. Place one behind text or other artwork.

```lua
local glass = scene:shader {
    width = 1920, height = 1080,
    source = Layercake.bg.rose_window {
        petals = 16, cobalt = "#217AE4", glow = 0.6,
    },
}
glass:set_params {speed = 0.15}
```

All four use `layercake_time * speed + time_offset`. Set `speed=0` to
freeze a pattern or choose a negative speed to reverse it. `time_offset`
defaults to zero and selects a phase even when speed is zero. `seed` makes
the pattern repeatable. `grain` (0–0.25) adds fine, static texture.
Colors accept RGB triples or `#RRGGBB`. Unless specified otherwise, lengths
are fractions of the shader node's height.

## Rose Window

`Layercake.bg.rose_window`

Light travels across a circular stained-glass window. `petals` (5–24,
rounded) chooses the number of radial sections. `lead` (0–0.025) controls the
half-width of the dark dividers. `glow` (0–2) sets the intensity of the
light inside the glass.

- Defaults are `petals=12.0, lead=0.007, glow=0.75, grain=0.023, speed=0.32, seed=167`.
- Palette defaults are `frame={0.045,0.025,0.11}, cobalt={0.12,0.38,0.92}, ruby={0.95,0.13,0.38}, amber={1,0.65,0.15}`.

## Pendulum Wave

`Layercake.bg.pendulum_wave`

Glowing dots move along concentric arcs at different rates, drifting
in and out of alignment. Set `count` (3–32, rounded) for the number of dots.
`swing` (0–1 radian) controls how far they travel to each side and
`trail` (0–2) controls the brightness of their fading tails.

- Defaults are `count=18.0, swing=0.56, trail=0.75, grain=0.008, speed=0.85, seed=173`.
- Palette defaults are `background={0.012,0.019,0.046}, cyan={0.05,0.99,0.86}, magenta={1,0.14,0.52}`.

## Dotted Wave

`Layercake.bg.dotted_wave`

Rows of luminous points recede into the distance and rise on overlapping
waves. `rows` (6–54, rounded) sets the density of the mesh. `height` (0–0.34)
controls wave amplitude. `point_size` (0.2–2.5) scales the dots, with a cap
to keep adjacent points separate.

- Defaults are `rows=32.0, height=0.14, point_size=1.0, grain=0.008, speed=0.6, seed=181`.
- Palette defaults are `background={0.045,0.018,0.105}, trough={0.29,0.19,0.91}, crest={1,0.48,0.67}`.

## Truchet Paths

`Layercake.bg.truchet_paths`

Quarter circles meet across tile boundaries to form continuous paths.
`rows` (1–24) sets the number of tiles per canvas height and `gap` (0–0.85)
sets the spacing between neighboring tracks. `dashes` (0–1) sets the
thickness of the traveling marks. Zero leaves the two edge stripes in place.

- Defaults are `rows=5.0, gap=0.17, dashes=0.75, grain=0.018, speed=0.22, seed=191`.
- Palette defaults are `ground={0.95,0.65,0.82}, track={0.27,0.13,0.53}, stripe={1,0.93,0.45}`.
