# Workshop source filters

15 animated effects process existing images, native text, shapes and groups
through `Layercake.fx`. They support Vulkan and OpenGL. `flag_wave` also supports
software rendering, including captured text, images and groups. Other filters
in this collection report an unsupported-filter error on the software backend.

```lua
local graphic = scene:group {
  x=80, y=80, width=880, height=530,
  effects={Layercake.fx.flag_wave {amount=1, speed=.2}},
}
graphic:image {x=40, y=40, width=800, height=450, src='graphic.png'}
graphic:set_effect_params(1, {speed=.1})
```

## Animation and focal points

Every numeric control accepts reactive values. Shared defaults are `amount=1`,
`phase=0` and `time_offset=0`. Amount clamps to 0–1; zero reproduces the source
exactly. Motion uses `phase + (composition_time + time_offset)*speed`.
Zero speed freezes motion; negative speed reverses it. Use
`time_offset=-sequence_start` for a sequence-local clock, or animate phase.
Repeated, fractional and reverse seeking are stateless and deterministic.

Phase clamps to ±10,000, speed to ±100, time offset to ±100,000 seconds and
seeds to 0–65535. Authored angles clamp to ±3600 degrees; automatic rotations
continue beyond that range. Colors accept `#RRGGBB` or three-number RGB vectors,
clamped component-wise to 0–1. Unknown options and nonfinite values are rejected.

## Catalog

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `flag_wave` | `amplitude=12, wavelength=72, flutter=0.35, shading=0.5, angle=0, speed=0.18` | A continuous cloth wave bends the graphic and carries soft moving shadows. Amplitude 0–48 px; wavelength 12–256 px; flutter and shading 0–1; angle in degrees. Amplitude 0 is an identity. |
| `page_curl` | `curl=0.6, radius=0.12, angle=0, shading=0.6, backside=0.65, speed=0.15` | A cylindrical page edge rolls over the source to reveal its pale reverse side. Curl 0–.9 of the projected page width; radius .015–.3 of the shorter side, capped by the current rolled length; angle in degrees; shading and reverse-side whitening 0–1. Curl 0 is an identity. |
| `cushion` | `inflation=0.6, roundness=1.5, shading=0.5, zoom=0.92, speed=0.18` | The image inflates into a softly lit rectangular cushion. Inflation 0–1.5; roundness .5–4; shading 0–1; zoom .4–1.2. Inflation and lighting cycle together. |
| `triangular_facets` | `size=28, bevel=0.08, relief=0.65, variation=0.12, speed=0.18, seed=311` | Triangular image facets catch alternating planes of moving light. Cell size 8–96 px, two triangles per cell; bevel .015–.3 of a cell; relief 0–1.5; brightness variation 0–.6. Seed chooses diagonals and variation. |
| `hex_relief` | `size=26, depth=0.6, rim=0.1, gloss=0.6, light_angle=25, speed=0.18` | Hexagonal image tiles rise into a beveled honeycomb surface. Hexagon circumradius 8–80 px; depth 0–1.5; rim .02–.35 of the radius; gloss 0–1.5; initial light angle in degrees. |
| `wood_rings` | `scale=48, warp=0.4, grain=0.3, warmth=0.6, speed=0.15, seed=331` | Growth rings and fine grain move through a warm, polished image surface. Ring scale 12–160 px; warp 0–1.5; fine grain 0–.8; warmth 0–1. Seed sets ring irregularity and grain. |
| `crosshatch` | `spacing=9, width=0.8, layers=3, angle=30, contrast=1, speed=0.16` | Crossing ink lines encode tone through their width and density. Line spacing 4–40 px; relative width .15–1.5; layers rounded to 1–4; angle in degrees; contrast .2–3. Dark ink on warm paper. |
| `scratchboard` | `size=12, strokes=4, width=1, jitter=0.5, contrast=1, speed=0.2, seed=337` | Bright hand-cut scratches build the image on a dark ground. Cell size 5–40 px; strokes rounded to 1–6; width .3–3 px; jitter 0–1; contrast .2–3. Seed sets stroke positions. Bright scratches on dark ground. |
| `plotter_paths` | `size=18, bend=0.5, thickness=1.3, follow=0.8, trail=0.65, speed=0.2` | Source-colored drawn paths follow local edges with travelling pen highlights. Cell size 8–64 px; bend 0–1.5; thickness .3–4 px; edge following 0–1; trail .1–1 of each path. |
| `constellation` | `size=28, radius=2, links=0.7, drift=0.3, brightness=1.4, speed=0.18, seed=347` | The graphic becomes drifting colored stars joined by fine lines. Cell size 12–80 px; star radius .5–6 px; links 0–1; drift 0–.6 of the motion range; brightness .2–3. Seed fixes connections and orbital phases. |
| `pinwheel_tiles` | `size=28, blades=4, twist=0.55, gap=0.12, shine=0.4, speed=0.2, seed=349` | Colored pinwheels rotate inside image-sampled cells. Cell size 10–80 px; blades rounded to 3–9; twist 0–1; angular gap 0–.4; shine 0–1.5. Seed sets initial orientations. |
| `flip_discs` | `size=20, tilt=1, gap=0.1, contrast=1, brightness=1, speed=0.2, seed=353` | Two-sided mechanical discs turn between dark and light to represent the image. Cell size 8–64 px; tilt 0–1; gap .02–.4 of a cell; contrast .2–3; bright-face intensity .2–2. Seed sets disc flip phases. |
| `aperture_tiles` | `size=36, blades=6, opening=0.65, spin=0.25, shading=0.6, speed=0.2` | Small mechanical irises open and rotate over the captured image. Cell size 12–96 px; blades rounded to 3–10; opening .1–1; spin −2–2 turns per clock cycle; shading 0–1. Source detail remains visible through the moving openings. |
| `lcd_cells` | `size=12, gap=0.12, grid=0.25, response=0.65, brightness=1.2, speed=0.2` | Rectangular RGB subpixels turn the image into an animated LCD surface. Cell width 6–40 px and height 1.25 times width; subpixel gap .02–.4; background grid 0–1; scan response 0–1; brightness .2–3. |
| `zipper_rows` | `size=32, opening=0.6, tooth=0.25, stagger=0.35, shading=0.5, speed=0.2` | Toothed horizontal strips separate and mesh together in staggered waves. Row height 12–96 px; opening 0–1; tooth depth .04–.35 of a row; stagger 0–2 cycles per row; shading 0–1. |

## Capture, transparency and validation

Wood Rings, Crosshatch, Scratchboard, Plotter Paths preserve the original source alpha.
The other effects displace or reconstruct coverage. Empty input remains
transparent, output is premultiplied, and group opacity applies once.
Use explicit capture dimensions and padding for displaced graphics; capture
boundaries clip the result. Filters run in authored order, parameter updates
merge, direct image filtering matches grouped filtering, and siblings are unchanged.

After [building with GPU tests enabled](../README.md#build-and-test),
run the scene and graphics suites with

```sh
devenv shell -- ctest --test-dir build-native -R '^(engine-scenes|engine-gpu)$' --output-on-failure
```

Render tests cover every
control, forward/reverse clocks, opacity, empty input, stacking, text, shapes
and zero-amount bypass.
