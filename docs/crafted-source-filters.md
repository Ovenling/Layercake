# Crafted source filters

Eleven native `Layercake.fx` treatments work on existing images, text, shapes,
and groups. They require Vulkan or OpenGL; software rendering reports an
unsupported-filter error. They are filters, not procedural backgrounds.

```lua
local amount = Layercake.state.tween {
  from=0, to=1, duration=Layercake.seconds(1),
}
local artwork = scene:group {
  x=80, y=80, width=880, height=530,
  effects={Layercake.fx.vhs_tracking {amount=amount, jitter=4, tracking=24}},
}
artwork:image {x=40, y=40, width=800, height=450, src='graphic.png'}
artwork:set_effect_params(1, {chroma=3})
```

All numeric controls accept reactive values. Each filter has `amount=1`,
`phase=0`, and `time_offset=0`; other defaults appear below. The shader clamps
`amount` to 0–1, with an exact source bypass at zero. Its clock is
`phase + (composition_time + time_offset)*speed`. Set `speed=0` to freeze
automatic motion while animating phase explicitly; negative speed reverses
motion. Sampling is deterministic and requires no simulation or frame history.
For a sequence starting at a nonzero composition time, subtract its start
with `time_offset`. Common bounds are phase ±10,000, speed ±100 and time offset
±100,000 seconds. Angles are degrees, clamped to ±3600; seeds clamp to 0–65535.
Unknown options, invalid colors, nonnumeric controls and nonfinite values are rejected.

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader ranges |
|---|---|---|
| `cmyk_press` | `pitch=10`, `registration=1.5`, `dot_gain=0`, `ink_density=0.9`, `angle=15`, `paper=0.15`, `speed=0.15` | Four rotated cyan, magenta, yellow and black halftone plates shift independently. Pitch 3–48 px; registration 0–12 px; dot gain −.4–.4; ink density and warm-paper tint 0–1. Ink density 0 is an identity. |
| `pin_art` | `pitch=12`, `lift=8`, `radius=0.34`, `gloss=0.65`, `wave=0.5`, `light_angle=-135`, `speed=0.2` | Source-colored pin heads rise in a wave over dark stems. Pitch 4–64 px; lift 0–32 px, capped at .42 of the pitch; head radius .18–.46 of a cell; gloss and wave contribution 0–1. |
| `sliding_tiles` | `size=40`, `travel=7`, `gap=0.04`, `stagger=0.8`, `angle=0`, `speed=0.22`, `seed=107` | Whole image pieces move with their silhouettes, using a fixed seeded overlap order. Size 8–128 px; travel 0–48 px, capped at .45 of a cell; gap 0–.35 of a cell; stagger 0–1. Angle rotates the grid. |
| `wave_ribbons` | `band_height=22`, `amplitude=12`, `twist=0.65`, `frequency=0.8`, `angle=0`, `speed=0.25` | Parallel strips compress, bend and slide in a traveling wave. Band height 6–128 px; amplitude 0–64 px; twist 0–.95; row-to-row frequency .05–3 radians. Angle rotates the strips. |
| `vhs_tracking` | `jitter=3`, `tracking=18`, `chroma=2`, `scanlines=0.15`, `grain=0.1`, `line_height=3`, `speed=0.4`, `seed=109` | A rolling tracking band, row jitter, channel separation and tape grain distort the source. Jitter 0–24 px; tracking 0–80 px; chroma separation 0–12 px; scanline strength 0–.6; grain 0–.4; line height 1–24 px. Grain refreshes in deterministic time steps. |
| `lacquer` | `gloss=0.8`, `width=0.25`, `curvature=0.5`, `roughness=0.15`, `light_angle=-30`, `tint={1,0.98,0.95}`, `speed=0.18`, `seed=127` | A curved softbox reflection sweeps across a glossy coating with subtle surface roughness. Gloss 0–1; reflection width .03–.6 of the capture; curvature and roughness 0–1. Gloss 0 is an identity. |
| `circuit_trace` | `size=28`, `width=1.3`, `nodes=0.7`, `glow=0.8`, `base=0.25`, `color={0.3,1,0.65}`, `speed=0.25`, `seed=131` | Decorative traces and seeded circular nodes carry traveling light pulses. Cell size 8–96 px; trace width .4–4 px; node density and base trace strength 0–1; glow 0–2. |
| `cut_crystal` | `size=40`, `refraction=8`, `dispersion=0.4`, `gloss=0.7`, `angle=0`, `speed=0.15`, `seed=137` | Triangular facets refract and disperse source colors while tilting in the light. Size 8–128 px; refraction 0–48 px; dispersion and gloss 0–1. Angle rotates the facets. |
| `anamorphic_flare` | `reach=64`, `threshold=0.6`, `softness=0.15`, `intensity=0.8`, `angle=0`, `tint={0.45,0.75,1}`, `speed=0.25` | Bright source pixels produce a breathing linear streak. Reach 4–256 px; threshold 0–1; softness .005–.4; intensity 0–4. Angle sets the streak direction; 0 is horizontal. Intensity 0 is an identity. |
| `diffraction_spikes` | `reach=32`, `rays=6`, `threshold=0.6`, `softness=0.15`, `intensity=0.8`, `rotation=0`, `tint={1,0.85,0.6}`, `speed=0.15` | Bright source pixels form a slowly rotating star of light. Reach 4–128 px; rays rounded to 3–12; threshold 0–1; softness .005–.4; intensity 0–4. Rotation sets the starting angle. Intensity 0 is an identity. |
| `glitter_coat` | `size=8`, `density=0.35`, `intensity=0.75`, `sharpness=0.65`, `tint={1,0.9,0.65}`, `speed=0.4`, `seed=149` | Seeded grains flash with independent, smooth timing, modulated by source luminance. Size 3–32 px; density and sharpness 0–1; intensity 0–3. Density or intensity 0 is an identity. |

Colors accept `#RRGGBB` or three-number RGB vectors. Their components clamp to 0–1.
Filters run in authored array order and support `node:set_effect_params` without
discarding other parameters. Siblings outside the filtered node remain unchanged.

Sliding Tiles, Wave Ribbons, VHS Tracking and Cut Crystal move or cut source
coverage with the image. Anamorphic Flare and Diffraction Spikes retain original
coverage and add source-derived light into transparent padding, including holes.
The other five filters preserve source alpha exactly. Every filter leaves empty
input transparent.
Transparent samples used for material colors fall back to the local source color;
color dispersion follows the central sample's coverage. All output is premultiplied.

Use explicit node/group dimensions and leave padding inside the capture for
moving pieces or light that should extend beyond the original artwork.
Light and deformation are clipped at the capture boundary.
