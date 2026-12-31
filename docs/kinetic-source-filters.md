# Kinetic source filters

Thirteen native `Layercake.fx` filters treat existing images, text, shapes and
groups. They require Vulkan or OpenGL. Software rendering reports an explicit
unsupported-filter error.

```lua
local strength = Layercake.state.tween {
  from=0, to=1, duration=Layercake.seconds(1),
}
local graphic = scene:group {
  x=80, y=80, width=880, height=530,
  effects={Layercake.fx.lenticular_tilt {amount=strength, pitch=18, shift=24}},
}
graphic:image {x=40, y=40, width=800, height=450, src='graphic.png'}
graphic:set_effect_params(1, {speed=.15})
```

All numeric parameters accept reactive values. Shared defaults are `amount=1`,
`phase=0`, and `time_offset=0`; the remaining defaults are below. Amount clamps
to 0–1, and zero bypasses the filter exactly. The clock is
`phase + (composition_time + time_offset)*speed`. Set speed to zero to freeze it,
animate phase explicitly, or use negative speed for reverse motion. Seeking is
deterministic; none of these filters stores frame history. For sequences, offset
the clock with `time_offset=-sequence_start`.

Phase clamps to ±10,000, speed to ±100, time offset to ±100,000 seconds, and seeds
to 0–65535. Authored angles clamp to ±3600 degrees. Colors accept `#RRGGBB` or three-number RGB
vectors, with components clamped to 0–1. Invalid colors, unknown parameters,
nonnumeric controls and nonfinite values are rejected.

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `lenticular_tilt` | `pitch=12, shift=14, tilt=0.7, ridge=0.25, angle=0, speed=0.2` | Ribbed strips shift between offset views. Pitch 3–80 px; shift 0–64 px; tilt and ridge shading 0–1; angle rotates the ribs. |
| `parallax_relief` | `depth=12, light_angle=-135, shading=0.7, gloss=0.4, speed=0.16` | Source luminance drives depth displacement and moving light. Depth 0–48 px; shading and gloss 0–1; light angle sets the initial direction. |
| `radial_slats` | `sectors=12, twist=0.25, gap=0.035, center_x=0.5, center_y=0.5, speed=0.18` | Circular wedges twist independently around a center. Sectors rounded to 3–48; twist 0–1 of a sector angle; gap 0–.3 of a sector; centers 0–1. |
| `polar_wrap` | `radius=0.48, inner_radius=0.12, rotation=0, center_x=0.5, center_y=0.5, speed=0.1` | The source wraps into a rotating annulus. Radius .1–1.5 of the shorter capture side; inner radius 0–1.4, capped .02 below the outer radius; centers 0–1. Rotation is in degrees. |
| `recursive_zoom` | `ratio=0.55, rotation=0, center_x=0.5, center_y=0.5, speed=0.18` | Nested rectangular copies zoom inward continuously. Ratio .2–.85 between recursive levels; centers .05–.95; rotation in degrees. Sampling repeats in logarithmic space without frame history. |
| `spectral_echo` | `spacing=18, echoes=4, decay=0.6, angle=0, intensity=0.8, speed=0.2` | Colored copies trail around the original graphic. Spacing 0–64 px per echo; echoes rounded to 1–8; decay .05–.95; intensity 0–3. Angle sets the initial trail direction. Intensity 0 is an identity. |
| `halation` | `radius=12, threshold=0.5, softness=0.15, intensity=1, tint={1,0.24,0.08}, speed=0.2` | Warm light spreads from bright source details. Radius 1–64 px; threshold 0–1; softness .005–.4; intensity 0–4; tint accepts RGB or hex. A bounded 32-sample kernel breathes between .6 and 1 of the radius. Intensity 0 is an identity. |
| `crt_display` | `curvature=0.12, pitch=3, scanlines=0.3, mask=0.4, roll=0.4, brightness=1.25, speed=0.2` | Curvature, phosphor stripes and a rolling refresh band treat the source like a CRT. Curvature 0–.5; pitch 2–12 px; scanlines 0–.8; phosphor mask 0–.9; roll 0–1; brightness 0–3. |
| `laser_raster` | `width=18, pitch=4, detail=1.5, brightness=1.2, base=0.3, angle=0, color={0.2,1,0.6}, speed=0.2` | A scanning beam illuminates the source color and edges. Width 2–128 px; raster pitch 2–24 px; detail 0–6; brightness 0–3; base image strength 0–1. Angle rotates the scan. Color accepts RGB or hex. |
| `pencil_wobble` | `jitter=1.8, scale=18, width=1.2, strength=0.8, paper=0.2, speed=0.8, seed=151` | Jittered source contours redraw over a lightened colored sketch. Jitter 0–8 px; noise scale 4–128 px; stroke sampling width .4–5 px; strength 0–1; paper lightening 0–.8. |
| `ascii_mosaic` | `size=12, contrast=1.2, background=0.12, change=0.6, speed=0.4, seed=163` | Source-colored glyphs change deterministically using the printable ASCII ramp space, `.`, `:`, `-`, `+`, `=`, `#`, `@`. Character height 8–48 px, width .75 of height; contrast .2–3; background coverage 0–.6; changing-cell fraction 0–1. Glyph updates use eight clock steps per cycle. |
| `liquid_warp` | `scale=60, distortion=14, complexity=0.6, speed=0.18, seed=167` | A smooth curl field distorts the existing graphic. Noise scale 12–256 px; distortion 0–64 px; complexity 0–1 mixes single-scale and fractal fields. Distortion 0 is an identity. |
| `dot_orbit` | `pitch=14, radius=0.22, orbit=0.23, gloss=0.6, scatter=0.7, speed=0.3, seed=173` | Source-colored shaded dots circle within their cells. Pitch 6–64 px; dot radius .08–.45 and orbit radius 0–.45 of a cell; gloss and phase scatter 0–1. Neighbor cells are included so moving dots keep their full silhouettes. |

Laser Raster and Pencil Wobble preserve source alpha
exactly. The other filters transform, sample or reconstruct source coverage.
Spectral Echo and Halation retain original coverage and add source-derived light
into transparent padding. All output is premultiplied, and empty input remains
transparent. Filtering a group and filtering its single image directly agree.
Filters run in authored array order; `set_effect_params` merges only the supplied
parameters. Siblings outside the filtered node remain unchanged.

Use explicit node/group dimensions. Leave padding inside the capture for copies,
warps or light that should extend beyond the artwork; the capture boundary clips
the output. The blur kernel uses a bounded sample count, so large radii
trade fine detail for rendering cost.
