# Built-in effects

Layercake accepts an ordered `effects` array on visual nodes. Constructors are
available under the short `Layercake.fx` namespace.

```lua
scene:image {
  src = "logo.png",
  effects = {
    Layercake.fx.glitch { amount = 0.03, block_size = 18, rgb_split = 0.006, seed = 7 },
    Layercake.fx.vignette { radius = 0.65, softness = 0.35, opacity = 0.8 },
  },
}
```

Available screen-space effects include `Layercake.fx.pixelate`, `Layercake.fx.blur`,
`Layercake.fx.glitch`, `Layercake.fx.displacement`, `Layercake.fx.fisheye`,
`Layercake.fx.anaglyph`, `Layercake.fx.vignette`, `Layercake.fx.sharpen`, `Layercake.fx.posterize`,
`Layercake.fx.threshold`, `Layercake.fx.color`, `Layercake.fx.glow`,
`Layercake.fx.motion_blur`, and `Layercake.fx.grain`. Coordinate warps use full-canvas sampling;
local blur and color operations retain bounded GPU capture where possible.

[Chains](chains-effect.md) adds seeded restraining straps across the front of any
element, with sequential attachment, reversed removal, a static pose, and
customizable metal finishes. It uses the native GPU shader pipeline.

The explicit `effects` array is the only effect API and is evaluated in array
order. Each descriptor uses the same canonical path, including `blur`, `glow`,
`color`, `motion-blur`, `displacement`, and `grain`.

`blend_mode` remains a layer property and is evaluated by the multi-source
compositor. Effects modify one captured layer; blend modes combine that layer
with its backdrop. This makes combinations such as `fisheye` followed by
`vignette`, or `pixelate` followed by `posterize`, deterministic and orderable.

Constructors validate option names and finite numeric values. Effect-specific
strengths are clamped when sampled. Color adjustments retain source alpha;
generated overlays can also paint into transparent source pixels. CPU export
provides the fallback when an effect cannot use the GPU path. Software
effects sample the authored pixel grid before resizing for Preview or
a scaled export. This preserves distances and procedural patterns at the
default 50% Preview resolution.

Procedural source generation uses the shared `Layercake.graphics` namespace.
Generated sources are intended for `scene:shader` nodes, which still use the
normal `x`, `y`, `width`, and `height` properties. Color ramps are shared values
so they can be reused by generated sources and future ramp-consuming effects:

```lua
local ramp = Layercake.color_ramp {
  {stop = 0, color = "#10152f"},
  {stop = 0.5, color = "#674bff"},
  {stop = 1, color = "#35efdb"},
}

scene:shader {
  source = Layercake.graphics.noise {scale = 4, octaves = 3, seed = 42, ramp = ramp},
  x = 100, y = 80, width = 800, height = 500,
}
```

Available generators include `fbm`, `plasma`, `dots`, `rings`, `hex_grid`,
`brick`, `wood`, `marble`, `noise`, `voronoi`, `gradient`, `checker`,
`stripes`, `domain_warp`, `caustics`, `normal_map`, `height_field`, and
`sdf_shape`.

| Constructor | Common parameters |
|---|---|
| `Layercake.fx.blur` | `radius` |
| `Layercake.fx.glow` | `radius`, `strength`, `color` |
| `Layercake.fx.motion_blur` | `x`, `y`, `samples` |
| `Layercake.fx.color` | `brightness`, `contrast`, `saturation`, `hue` |
| `Layercake.fx.displacement` | `x`, `y`, `frequency`, `phase` |
| `Layercake.fx.grain` | `amount`, optional `seed` |
| `Layercake.fx.glitch` | `amount`, `block_size`, `rgb_split`, optional `seed` |
| `Layercake.fx.pixelate` | `pixel_size` |
| `Layercake.fx.fisheye` | `strength` |
| `Layercake.fx.anaglyph` | `eye_separation` |
| `Layercake.fx.vignette` | `radius`, `softness`, `opacity`, `color` |
| `Layercake.fx.sharpen` | `amount` |
| `Layercake.fx.posterize` | `levels` |
| `Layercake.fx.threshold` | `levels` |

## Lighting and optics

These effects run in authored array order and require GPU capture of the full canvas.
They sample outside the source as transparent. Blur samples are averaged in premultiplied alpha.
CPU rendering does not implement this new family.

| Constructor | Defaults | Controls |
| --- | --- | --- |
| bloom | radius=16, strength=.5, threshold=.7 | Highlight spread, pixels; brightness cutoff |
| glare | radius=32, strength=.5, threshold=.7, angle=0 | Directional highlight streak; angle in radians |
| lens_flare | radius=16, strength=.5, center_x=.5, center_y=.5 | Authored warm light core and halo; not source detection |
| radial_blur | amount=.08, samples=16 | Angular blur in radians |
| zoom_blur | amount=.08, samples=16 | Fractional radial zoom blur |
| ripple | amount=.02, frequency=24, phase=0 | Animate phase; amount in normalized canvas height |
| swirl | amount=.5, radius=.5 | Turns, radius in normalized canvas height |
| lens_distortion | amount=.2, zoom=1 | Positive barrel coefficient; zoom factor |

Ripple and swirl accept center_x/center_y, default .5. Centers, strength,
threshold, and amount range from 0 to 1. Samples are integers 2–32.
Radius is positive and at most 256; zoom is positive and at most 16.
Bloom and glare use 32 samples; large radii trade smoothness for bounded cost.
Lens flare is a procedural overlay applied to a captured layer.

Example: `effects={Layercake.fx.bloom{threshold=.8}, Layercake.fx.zoom_blur{amount=.04}}`.
For deterministic animation, update the effects array with a constructor whose
phase (ripple), angle (glare), or amount is computed from composition time.

## Group composition

Put an `effects` array on a group to process its contents as one image. Each
child's own effects run first, followed by child compositing, then the group's
stack in array order. Nested groups repeat this rule from the inside out.
Group transforms and opacity remain attached to the isolated layer. Groups with no
effects retain the ordinary unisolated rendering path.

```lua
local card = scene:group {
  width=800, height=500,
  effects={
    Layercake.fx.fluted_glass {rib_width=32, refraction=.65},
    Layercake.fx.glow {radius=12, strength=.4},
  },
}
card:image {src='graphic.png', width=800, height=500,
            effects={Layercake.fx.color {saturation=.8}}}
card:text {x=40, y=180, text='GLASS', font_size=72, color='#FFFFFF'}
```

Give the group dimensions that cover its content, including transparent padding
for blur or refraction. Omitted group dimensions use the enclosing capture size
(or composition size at the top level). An isolated group's child coordinates
are local to the group, and blend/matte dependencies resolve within that layer.

## Native source-processing filters

The [surface filters](surface-filters.md) shade existing pixels while retaining
the original alpha. Try `terrazzo`, `cross_stitch`, `basket_weave`, `linocut`,
`newsprint` or `stained_glass`.

The [motion filters](motion-filters.md) move the captured pixels and their
alpha together. Try `kaleidoscope`, `accordion`, `magnifying_glass`, `slit_stretch`,
`broken_mirror` or `paper_shred`.

```lua
local title = scene:text {
  text="WAVE", width=520, height=160, font_size=110, color="#C3FAFF",
  effects={Layercake.fx.stained_glass {size=20}, Layercake.fx.magnifying_glass {zoom=1.8}},
}
title:set_effect_params(2, {amount=0.65})
```

Both sets use the GPU. Set `amount=0` to pass through the original capture or
`speed=0` to hold an effect at its chosen `phase`. Native filters sample the
clock of the node that owns them.

### Material and focus filters

`focus_reveal`, `fluted_glass`, `foil_glide`, `holographic_foil`, `frosted_glass`,
`woven_fabric`, and `risograph_ink` live exclusively under
`Layercake.fx`. They work in the same ordered `effects` array on visual nodes
and groups. Procedural backgrounds live in the separate `Layercake.bg` namespace.

These filters require Vulkan or OpenGL. Reactive parameters resolve in the
owning node's clock, and seeking samples them deterministically. They use an
explicit node/group rectangle when available; nodes without dimensions use a
canvas capture. Effects before and after a native filter retain array order;
CPU-only following effects read back the filtered image, at an additional
rendering cost. Software rendering reports that these filters require a GPU.

Replace the full array with `node:set {effects={...}}`, or merge parameters of
one native filter with `node:set_effect_params(1, {refraction=.8})`. The index is
one-based; merging preserves other parameters and the other effects.

| Filter | Parameters and defaults |
| --- | --- |
| `focus_reveal` | `progress=0.58`, `angle=0`, `softness=0.12`, `blur=18`, `edge_width=0.025`, `glow=0.40`, `trail=0.45`, `turbulence=0.35`, `detail=1`, `speed=0.6`, `time_offset=0`, `seed=7`, `edge_color={0.42,0.90,0.94}`, `haze_color={1,0.79,0.51}` |
| `holographic_foil` | `amount=1`, `angle=-35`, `scale=3`, `intensity=.8`, `roughness=.65`, `phase=0`, `speed=.12`, `time_offset=0`, `seed=11` |
| `frosted_glass` | `amount=1`, `diffusion=8`, `grain_scale=1.5`, `frost=.65`, `drift=1`, `speed=0`, `time_offset=0`, `seed=13` |
| `woven_fabric` | `amount=1`, `thread_size=5`, `contrast=.8`, `roughness=.65`, `angle=0`, `phase=0`, `speed=0`, `time_offset=0`, `seed=17` |
| `risograph_ink` | `amount=1`, `registration=2.5`, `grain=.55`, `grain_scale=1`, `ink_density=.9`, `paper=.2`, `phase=0`, `speed=.12`, `time_offset=0`, `seed=23` |
| `fluted_glass` | `rib_width=32`, `angle=0`, `refraction=.65`, `dispersion=.12`, `highlight=.5`, `amount=1`, `phase=0`, `speed=0`, `time_offset=0` |
| `foil_glide` | `position=0.58`, `angle=-25`, `width=0.16`, `softness=0.65`, `intensity=0.65`, `bands=2`, `ripple=0.12`, `grain=0.03`, `speed=0.10`, `time_offset=0`, `seed=7`, `pearl={1,0.98,0.90}`, `gold={1,0.70,0.29}`, `violet={0.62,0.48,0.95}`, `cyan={0.34,0.94,1}` |

## Focus Reveal

Reveal or dissolve **the node's composited content**, preserving its source colors
and alpha. Apply it directly to text or an image, or to a group of children.
Leave padding inside the group rectangle so blur and light are not clipped.

```lua
local progress = Layercake.state(0)
progress:set {1, at=Layercake.seconds(0.5), duration=Layercake.seconds(2),
              easing='in_out_cubic'}
progress:set {0, at=Layercake.seconds(4), duration=Layercake.seconds(2)}

local reveal = scene:group {
  x=100, y=280, width=1720, height=340,
  effects={Layercake.fx.focus_reveal {progress=progress, blur=18, glow=0.4}},
}
reveal:text {x=20, y=60, text='MAKE IT MATTER', font_size=150, color='#FFF1DE'}
-- Alternatively: reveal:image {src='logo.png', x=40, y=40, width=260, height=260}
reveal:set_effect_params(1, {edge_color='#80E5EE'})
```

`progress<=0` is completely transparent; `progress>=1` reproduces the source
exactly. Intermediate values move a noisy boundary across the child texture,
with a blurred tail and alpha-shaped light. Animate decreasing progress for
an exit. `angle=0` reveals left to right, `90` top to bottom, `180` right to
left. `softness`, `edge_width` and `trail` are fractions of the projected
capture extent; `blur` is in scene pixels (clamped to 0–96). `glow` controls
light intensity, `turbulence` warps the boundary and wisps, and `detail`
controls their frequency. `speed` and `time_offset` animate the noise, not
the reveal progress. `seed` makes the pattern reproducible.

This filter requires the Vulkan or OpenGL renderer.

## Graphic material effects

`holographic_foil`, `frosted_glass`, `woven_fabric`, and `risograph_ink` process
**the node's composited content** using the same image, text, shape, and group API as Fluted Glass.
They require Vulkan or OpenGL. `amount=0` bypasses the material. All numeric
parameters accept reactive values and `set_effect_params(index, params)`, without recompiling.

```lua
local material = scene:group {
  width=800, height=500,
  effects={Layercake.fx.woven_fabric {thread_size=6, contrast=.8}},
}
material:image {src='graphic.png', width=800, height=500}
```

- **Holographic Foil:** continuous cyan/violet/gold spectral reflection on the source
  colors, with seeded crinkled facets and local metallic highlights. `angle` is in degrees;
  `scale` is spectral cycles per node height (minimum .1). `intensity`,
  `roughness` and `amount` clamp to 0–1. Zero intensity bypasses the material.
  `phase` and `speed` are in spectral cycles and cycles per second. Source alpha
  is unchanged; highlights never fill holes.
- **Frosted Glass:** 16 premultiplied texture samples scatter source detail,
  with granular micro-refraction and matte cool highlights. `diffusion` is a
  radius in pixels, clamped to 0–96. `grain_scale` is in pixels (minimum .5),
  `frost` clamps to 0–1, and `drift` controls noise travel. `speed` advances the
  grain field per second. Diffusion also spreads source alpha; use transparent
  padding inside the group rectangle to avoid clipping. Samples outside the
  capture are transparent, and empty input remains transparent.
- **Woven Fabric:** rounded over/under yarns with irregular fibers, crossing shadows,
  and source colors sampled along each yarn.
  `thread_size` is in pixels (minimum 2), `angle` is in degrees; `contrast`,
  `roughness` and `amount` clamp to 0–1. `phase` and `speed` shift the weave in
  thread cells and cells per second. Under-resolved weave fades out to suppress
  aliasing. Source alpha is unchanged.

- **Risograph Ink:** offset subtractive ink plates, uneven pigment and warm paper
  flecks. `registration` is the plate offset in pixels (0–24); `grain_scale` is
  in pixels (minimum .5). `ink_density` clamps to 0–1.5; `grain`, `paper` and
  `amount` clamp to 0–1. `phase` and `speed` rotate plate offsets in turns and
  turns per second. Paper grain stays fixed. Gentle independent plate density, clustered
  pigment variation and sparse uninked flecks give the source a matte printed
  texture. All source colors, including the background, remain part of the
  print; this shader does not key or replace backgrounds. Source alpha is unchanged.

All four sample time directly as `(composition_time + time_offset) * speed`,
plus `phase` where available. `time_offset` is in seconds, zero speed freezes
motion, and seeded noise is independent of frame history. Repeated and backward
seeks therefore reproduce the same material state.

## Fluted Glass

Refract **the node's composited content** through repeated cylindrical glass ribs. Images,
text, shapes and groups retain their source colors, with narrow cool glints and
optional red/blue dispersion. Other scene elements remain unaffected.

```lua
local glass = scene:group {
  x=100, y=100, width=800, height=500,
  effects={Layercake.fx.fluted_glass {
    rib_width=32, refraction=.8, dispersion=.2, highlight=.6,
  }},
}
glass:image {src='graphic.png', width=800, height=500}
glass:set_effect_params(1, {angle=15, phase=.25})
```

`rib_width` is in node pixels (minimum 2); `angle` rotates the ribs in degrees,
with 0 producing vertical ribs and 90 horizontal ribs. `refraction`, `dispersion`,
`highlight`, and `amount` are clamped to 0–1. `amount=0` reproduces the source
exactly; zero refraction and highlight also leave it unchanged. Under-resolved
ribs fade to the original texture to suppress aliasing.

`phase` is in rib cycles. The sampled phase is
`phase + (composition_time + time_offset) * speed`, with speed in cycles per
second. The default speed of zero freezes the material. All numeric controls
accept reactive values and `set_effect_params(index, params)` updates, without recompiling or
accumulating history.

Refraction moves source alpha along with the image. Empty children remain
transparent; highlights stay within the refracted coverage. Sampling clamps to
the captured texture's edge pixels. Leave transparent padding inside the group
rectangle if edge displacement should fade into transparency. Use the Vulkan
or OpenGL renderer.

## Foil Glide

A moving iridescent sheen applied to **the node's composited content**. Text, images,
shapes and groups retain their source texture and alpha, including transparent
holes and partially transparent edges. Only the captured children change;
other scene elements remain unaffected. It creates no glow outside the source
silhouette. Zero `intensity` or zero `width` reproduces the source exactly.

```lua
local position = Layercake.state(0.58)
position:set {1.58, at=Layercake.seconds(1), duration=Layercake.seconds(3),
              easing='in_out_sine'}
local foil = scene:group {
  x=100, y=260, width=1700, height=400,
  effects={Layercake.fx.foil_glide {position=position, speed=0}},
}
foil:text {x=20, y=30, text='MAKE IT SHINE', font_family='Inter',
           font_size=160, font_weight=900, color='#F7EFDD'}
-- Images, shapes and groups can be children too.
foil:set_effect_params(1, {intensity=0.8, gold='#FFD58A'})
foil:set_effect_params(1, {position=position, speed=0, intensity=0.8})
```

`position` is a periodic phase: increasing it by 1 completes a sweep. The
default two `bands` produce repeating foil ribbons across the projected node
extent; `bands` accepts continuous values clamped to 1–16. Set it to 1 for a
single ribbon per period. `angle` rotates the ribbon in degrees (0 is
horizontal, negative angles rise toward the right), with aspect-correct
geometry. Motion travels perpendicular to the ribbon.

`width` is the ribbon's half-width as a fraction of a period, clamped to
0–0.49. `softness` (0–1) feathers its boundary; `intensity` (0–1) controls
the blend strength. `ripple` (0–1) bends the sheen with smooth seeded noise;
`grain` (0–1) adds fine material texture inside it. Neither displaces the
source image. `pearl`, `gold`, `violet`, and `cyan` configure the spectrum.

The sampled phase is `position + (composition_time + time_offset) * speed`.
`speed` is sweeps per second; negative values reverse travel, and zero leaves
motion to the animated `position` parameter. `time_offset` is in seconds.
Rendering or seeking samples directly without accumulating simulation state.
All numeric parameters and individual color components accept reactive values.

## Animated source filters

`jelly`, `bevel_light`, `edge_current`, `rain_lens`, `heat_haze`,
`engraving`, `sequin_flip`, and `cracked_glaze`
process existing images, text, shapes and groups through `Layercake.fx`.
They use the native Vulkan/OpenGL filter path. Software rendering reports an
unsupported-filter error; there is no software fallback for this family.

```lua
local phase = Layercake.state(0)
phase:set {1, at=Layercake.seconds(.5), duration=Layercake.seconds(3)}
local artwork = scene:group {
  x=100, y=100, width=800, height=450,
  effects={Layercake.fx.rain_lens {phase=phase, speed=0, drop_size=24}},
}
artwork:image {src='graphic.png', width=800, height=450}
artwork:set_effect_params(1, {refraction=.8})
```

Every filter has `amount=1`, `phase=0`, and `time_offset=0`. `amount` clamps to
0–1; zero reproduces the captured source exactly. Time is sampled directly as
`phase + (composition_time + time_offset) * speed`. `speed=0` freezes automatic
motion while allowing explicit phase animation. Negative speed reverses motion.
There is no simulation or frame history, so arbitrary and backward seeks agree.
For a chapter with its own start time, subtract that start with `time_offset`.

All numeric fields accept reactive values. Unknown options, nonnumeric controls,
and nonfinite values are rejected. Colors accept `#RRGGBB` or RGB vectors.
The shader clamps controls to the ranges below. Common phase is bounded to
±10,000, speed to ±100, and time offset to ±100,000 seconds. Seeds clamp to 0–65535.

| Filter | Defaults | Behavior and ranges |
|---|---|---|
| `jelly` | `stretch=.12`, `wobble=.035`, `frequency=3`, `damping=.15`, `speed=.6` | Reciprocal stretch/squash plus crossing waves. Stretch 0–.5; wobble 0–.2 of the shorter side; frequency .1–20; damping 0–10 decays motion over positive elapsed cycles. Damping 0 loops indefinitely. |
| `bevel_light` | `width=4`, `depth=.8`, `gloss=.65`, `detail=.35`, `light_angle=-135`, `speed=.15` | Moving light over relief derived from alpha edges and source luminance. Width 1–32 px; depth 0–2; gloss and interior detail 0–1. Light angle is in degrees. |
| `edge_current` | `width=3`, `pulse_length=.18`, `pulses=3`, `glow=1`, `detail=.5`, `center_x=.5`, `center_y=.5`, `color={.25,.85,1}`, `speed=.2` | Pulses light detected silhouette, hole and color boundaries in angular order around the center. Width 1–24 px; length .01–1 of a pulse period; pulse count rounded to 1–12; glow 0–2; detail and normalized centers 0–1. Speed is angular revolutions/sec, not constant distance along a contour. |
| `rain_lens` | `drop_size=14`, `density=.7`, `refraction=.65`, `highlight=.65`, `trail=.4`, `speed=.35`, `seed=41` | Seeded lenses slide down over the source. Size is the drop radius in pixels (2–96); other optical controls 0–1. Speed moves the field in cells/sec; cell spacing is 3.2 radii. |
| `heat_haze` | `distortion=10`, `scale=48`, `turbulence=.7`, `falloff=.3`, `angle=-90`, `speed=.35`, `seed=43` | Advected, warped noise refracts the source. Distortion 0–80 px; scale 4–512 px; turbulence and radial falloff 0–1. Flow angle is in degrees; -90 flows upward. |
| `engraving` | `spacing=6`, `width=.6`, `angle=-35`, `depth=.6`, `progress=1`, `light_angle=-130`, `speed=.15` | Tone-dependent etched hatching with rotating relief highlights. Spacing 2–32 px; width .05–1; depth and drawing progress 0–1. Progress sweeps left to right; zero leaves the original artwork unchanged. Angles are degrees. |
| `sequin_flip` | `size=12`, `tilt=2.4`, `wavelength=10`, `angle=0`, `gloss=.8`, `speed=.25`, `seed=53` | Source-colored discs turn in a traveling wave. Size 2–96 px; tilt 0–π radians (above π/2 exposes the reverse); wavelength 1–64 cells; wave angle in degrees; gloss 0–1. Subpixel discs blend back to the source. |
| `cracked_glaze` | `cell_size=36`, `growth=1`, `gap=1.5`, `depth=.7`, `gloss=.45`, `light_angle=-130`, `center_x=.5`, `center_y=.5`, `speed=.18`, `seed=59` | Seeded fractures spread from the center and rhythmically open/close. Cell size 6–192 px; growth, depth, gloss and normalized centers 0–1; gap 0–8 px. Growth 0 is an identity; growth 1 reaches all edges. Light angle is in degrees. |

Bevel Light, Edge Current, Engraving and Cracked Glaze preserve source alpha.
Jelly, Rain Lens and Heat Haze move alpha with the refracted image, and Sequin Flip
clips the source to its discs. Empty input remains transparent
for every filter. Sampling outside the source is transparent; leave padding
inside the node/group capture for deformation. Effects run in authored
array order, and siblings outside the filtered node remain unaffected.

## Dynamic surface filters

Eight more native `Layercake.fx` filters apply animated material and optical
treatments to existing images, text, shapes, or groups:

```lua
local light = Layercake.state.tween {
  from=-135, to=225, duration=Layercake.seconds(6),
}
local card = scene:group {
  width=800, height=450,
  effects={Layercake.fx.liquid_chrome {
    light_angle=light, speed=.12, reflectivity=.8, tint='#c7e0ff',
  }},
}
card:image {src='graphic.png', width=800, height=450}
```

They share the [animated source filters](#animated-source-filters) clock,
reactive controls, validation, array ordering, and Vulkan/OpenGL requirement.
Every filter defaults to `amount=1`, `phase=0`, and `time_offset=0`.
`amount=0` is an exact bypass; `speed=0` freezes automatic animation, and negative
speed reverses it. Shader time is `phase + (composition_time + time_offset)*speed`;
there is no simulation or retained frame history. Angles below are degrees,
clamped to ±3600. Seeds clamp to 0–65535. All listed ranges are shader clamps.

| Filter | Defaults | Behavior and ranges |
|---|---|---|
| `liquid_chrome` | `scale=64`, `flow=.65`, `relief=.7`, `reflectivity=.8`, `color_retention=.7`, `light_angle=-135`, `tint={.78,.88,1}`, `speed=.12`, `seed=61` | Flowing metallic reflections over a height field combining waves with source alpha/luminance edges. Scale 8–256 px; flow controls noise warping (0–1); relief 0–2; reflectivity and color retention 0–1. Tint accepts RGB or hex. Reflectivity 0 leaves the source unchanged. |
| `oil_slick` | `thickness=.6`, `scale=96`, `turbulence=.65`, `strength=.65`, `saturation=1`, `light_angle=-135`, `speed=.12`, `seed=67` | Stylized thin-film interference, modulated by source luminance. Thickness 0–2; scale 8–384 px; turbulence, strength and saturation 0–1. Light angle orients the broad color bands. Strength 0 is an identity. |
| `caustic_light` | `scale=50`, `intensity=.75`, `sharpness=.65`, `distortion=.65`, `color={.45,.9,1}`, `speed=.14`, `seed=71` | A warped, moving cellular network of light overlays the source. Scale 8–256 px; intensity 0–2; sharpness and distortion 0–1. Color accepts RGB or hex. Intensity 0 is an identity. |
| `ripple_lens` | `amplitude=8`, `wavelength=48`, `damping=1.4`, `center_x=.5`, `center_y=.5`, `chromatic=.18`, `speed=.6` | Expanding concentric refraction with optional color dispersion. Amplitude 0–48 px; wavelength 8–256 px; damping 0–8 controls spatial decay; normalized centers and chromatic separation 0–1. Amplitude 0 is an identity. |
| `glass_tiles` | `size=32`, `bevel=.18`, `refraction=10`, `dispersion=.15`, `gloss=.65`, `angle=0`, `speed=.12`, `seed=73` | Seeded tilting glass cells with beveled rims. Size 4–128 px; bevel .02–.45 of a cell; refraction 0–48 px; dispersion and gloss 0–1. Angle rotates the grid. |
| `led_matrix` | `pitch=8`, `radius=.38`, `brightness=1.4`, `glow=.4`, `scan=.35`, `scan_width=.18`, `angle=0`, `speed=.3` | Source-colored circular LEDs with a traveling brightness band and dark substrate. Pitch 3–64 px; radius .12–.48 of a cell; brightness 0–3; glow and scan strength 0–1; scan width .02–1 of the projected capture extent. Angle rotates the grid and scan direction. |
| `embroidered_stitch` | `stitch_size=10`, `thread_width=.22`, `relief=.7`, `variation=.25`, `angle=-35`, `light_angle=-130`, `speed=.15`, `seed=79` | Staggered, raised stitches sample the source colors and catch a rotating light. Size 4–48 px; thread radius .05–.38 of a cell; relief and seeded color variation 0–1. Angle rotates the stitch grid. |
| `vinyl_groove` | `spacing=5`, `depth=.6`, `center_x=.5`, `center_y=.5`, `eccentricity=.15`, `gloss=.75`, `light_angle=-130`, `speed=.15` | Concentric grooves with rotating highlights and a slightly wandering center. Spacing 2–32 px; depth, normalized centers, eccentricity and gloss 0–1. High-frequency grooves fade to avoid aliasing. |

Ripple Lens and Glass Tiles move source alpha with their central refracted
sample. Their color dispersion uses that same coverage and falls back to the
central color at transparent borders. The other six filters preserve source
alpha exactly, including holes and partial transparency. LED glow and material
highlights stay within that coverage. All eight preserve empty input, and siblings
outside the filtered node are unaffected. Leave padding inside the capture for
refraction that should extend past the original silhouette.

## Crafted source filters

Eleven more native filters cover printing, pin art, moving pieces and strips,
tape distortion, lacquer, circuits, crystal, flares and glitter. They are animatable `Layercake.fx` filters for
existing graphics, with deterministic seeking and Vulkan/OpenGL rendering.
See [Crafted source filters](crafted-source-filters.md) for all eleven constructors,
defaults, parameter ranges and transparency rules.

## Kinetic source filters

Thirteen animated treatments add optical distortion, recursive geometry, source
copies, scanning, illustration, character mosaics and particle motion. They run
on Vulkan and OpenGL through `Layercake.fx`, with deterministic seeking and
reactive controls. See [Kinetic source filters](kinetic-source-filters.md) for
all constructors, defaults and parameter bounds.

## Studio source filters

Twelve more optical, photographic and signal treatments join three source-colored
mosaics for segmented digits, falling glyphs, and geometric shapes.
All use the native `Layercake.fx` path with animated controls, deterministic
seeking, and Vulkan/OpenGL support. See [Studio source filters](studio-source-filters.md)
for all fifteen constructors and parameter bounds.

## Atelier source filters

Ten treatments cover spiral distortion, material finishes, mosaics and ink.
Monochrome ASCII reconstructs complete characters from source tone and coverage,
using fixed white ink on black. See [Atelier source filters](atelier-source-filters.md).

## Workshop source filters

Fifteen treatments cover cloth and page deformation, faceted materials, drawn
marks and mechanical tiles. See [Workshop source filters](workshop-source-filters.md).

## Themed source filters

Eleven treatments cover cooking, travel, health, gaming and programming.
Heartbeat generates independently timed, distinct waveforms in every lane. See [Themed source filters](themed-source-filters.md).

## Tech and fantasy source filters

Five retained effects cover Microchip, Fiber Optics, Logic Gates,
Spell Circle and Dragon Embers.
See [Tech and fantasy source filters](tech-fantasy-source-filters.md).

## Discovery source filters

Nine effects cover candy stripes, braided water,
voxel relief, speed trails, respawning pixels, neural paths, tensor planes,
optical checks and chromatic rings. See [Discovery source filters](discovery-source-filters.md)
for the full catalog.

## One-shot source filters

Sixteen one-shot filters play as `progress` advances from 0 to 1. They include
fireworks, bursts of water or ink, and effects that tear or scatter the source.
See [One-shot source filters](one-shot-source-filters.md) for examples and controls.

## Alpha-edge source filters

`burning_fire`, `smoke`, `lightning`, and `growing_vines` follow opacity contours, including
internal holes and physical image borders. They preserve the source beneath
gusting flames, curling smoke, electric arcs and growing vines. See [Alpha-edge source filters](edge-source-filters.md).

`water_stream` adds flowing water, ripples and foam to the same opacity
contours. See [Water Stream](edge-decorations.md).

The ten-effect [Edge Collection](edge-collection.md) includes `water_stream`,
`money_flow`, `lava_stream`, `sketched_border`, `marker_outline`, `god_rays`, `speed_lines`,
`glitch_border`, `police_tape` and `neon_tube`. God Rays and Speed Lines draw
inward within the original alpha. Sketched Border holds each drawing until
the next of eight redraws per shader-clock second. Marker Outline uses the same
held cadence for a broad, solid-color band entirely outside the source pixels.

These source-filter catalogs use reactive controls, deterministic seeking and Vulkan/OpenGL.

## Temporal effects

Temporal effects keep a bounded 32-frame history per layer in the CPU compositor.
History is cleared when frame evaluation seeks or jumps. They require a stable
`layer_id` when used on multiple independently animated layers.

| Constructor | Defaults | Behavior |
| --- | --- | --- |
| `echo` | amount=.5, offsets=0 | Composites the preceding frame over the current frame |
| `trail` | amount=.5, decay=.8 | Same history source with a decaying contribution |
| `frame_blend` | amount=.5 | Blends the current and preceding frame |
| `slit_scan` | phase=.5 | Samples progressively older source frames across image columns |
| `stutter` | interval=3, phase=0 | Holds a source frame for interval frames; phase offsets the hold cadence |
| `time_displace` | delay=2 | Selects a delayed frame from history |
| `freeze` | frame=0 | Captures a history frame and holds it until frame changes or the effect is removed; frame=0 captures the most recent source |

Temporal effects are intentionally CPU-only until the renderer exposes a
persistent GPU history texture. They preserve authored effect order and do not
invent history after a seek.

## Extended visual effects

The following effects are native image operations available through `Layercake.fx`.
Names use underscores in Lua and hyphens in the serialized descriptor. They run
in authored array order in the software compositor; Preview and export use that
path for layers containing any of these effects. Options are numeric unless a
color or LUT content is specified. `disabled=true` bypasses any effect.

| Family | Constructors |
| --- | --- |
| Color and keying | `color_key`, `duotone`, `exposure`, `levels`, `lut`, `shadows_highlights`, `tint`, `white_balance`, `vibrance`, `thermal_vision` |
| Blur and edges | `region_blur`, `linear_progressive_blur`, `radial_progressive_blur`, `outline`, `light_trail` |
| Texture and stylization | `halftone`, `paper`, `roughen_edges`, `pixel_dissolve`, `speckle`, `shine`, `shrinkwrap`, `linear_progressive_pixelate`, `radial_progressive_pixelate` |
| Generated overlays | `liquid_contours`, `gridlines`, `light_leak`, `starburst`, `starburst_stripes`, `starburst_glow`, `tv_signal_off`, `film_burn` |

| Constructor | Controls and defaults |
| --- | --- |
| `color_key` | `key_color="#00ff00"`, `similarity=.18`, `smoothness=.08`, `spill_suppression=.25` |
| `duotone` | `shadow_color="#10284a"`, `highlight_color="#ffe7a0"`, `amount=1` |
| `exposure` | `stops=0`; positive values brighten by powers of two |
| `levels` | `input_black=0`, `input_white=1`, `gamma=1`, `output_black=0`, `output_white=1` |
| `lut` | `content` is the text of a 3D `.cube` LUT (`LUT_3D_SIZE`, optional domain bounds); `amount=1`. Invalid cubes leave the image unchanged. |
| `shadows_highlights` | `shadows=0`, `highlights=0`; signed strengths affect dark and bright areas respectively |
| `tint` | `color="#ffb86b"`, `amount=.5` |
| `white_balance` | `temperature=0`, `tint=0`; warm/cool and green/magenta shifts |
| `vibrance` | `amount=.5`; raises saturation most on less saturated pixels |
| `thermal_vision` | `amount=1`; maps luminance from blue through red to yellow |
| `region_blur` | `x=0`, `y=0`, `width=canvas width`, `height=canvas height`, `radius=12`, `feather=0`, `roundness=0`; coordinates are pixels |
| `linear_progressive_blur` | `radius=12`, `start=0`, `end=1`, `angle=0` degrees |
| `radial_progressive_blur` | `radius=12`, `center_x=.5`, `center_y=.5`, `inner_radius=0`, `outer_radius=.5`; centers and radii are normalized |
| `outline` | `radius=12`, `color="#ffffff"`, `opacity=1`; expands behind the source alpha |
| `light_trail` | `direction=180` degrees, `distance=80` pixels, `intensity=1`, `decay=.9`, `threshold=0`, `samples=32`, `color="#ffffff"`; `angle`, `radius`, `strength` are aliases |
| `halftone` | `size=12`, `color="#111111"`, `amount=.5` |
| `paper` | `amount=.5`, optional `seed` |
| `shrinkwrap` | `amount=1`, `displacement=5` pixels, `highlight_intensity=.75`, `wrinkle_density=.42`, `edge_tension=.45`, `phase=0`, optional `seed` |
| `roughen_edges` | `amount=1`, `border=3` pixels, `scale=.07`, optional `seed`; `radius` aliases `border` |
| `pixel_dissolve` | `progress=.5`, `size=12`, optional `seed` |
| `speckle` | `amount=.5`, optional `seed` |
| `shine` | `progress=.5`, `width=.12`, `amount=.5` |
| `linear_progressive_pixelate` | `pixel_size=24`, `start=0`, `end=1`, `angle=0` degrees |
| `radial_progressive_pixelate` | `pixel_size=24`, `center_x=.5`, `center_y=.5`, `inner_radius=0`, `outer_radius=.5` |
| `liquid_contours` | `scale=24`, `color="#ffffff"`, `background="#10172c"`, `amount=.7` |
| `gridlines` | `scale=24` pixel spacing, `width=1`, `color="#ffffff"`, `amount=.7` |
| `light_leak` | `center_x=.2`, `center_y=.3`, `falloff=5`, `color="#ff914d"`, `second_color="#ffdf8d"`, `amount=.7` |
| `starburst` | Soft radial beams; `center_x=.5`, `center_y=.5`, `rays=12`, `rotation=0` degrees clockwise, `color="#ffffff"`, `glow=0` (broadens the rays from 0 to 1), `amount=.7` |
| `starburst_stripes` | Hard alternating wedges extending to the element edges; `center_x=.5`, `center_y=.5`, `rays=36` first-color wedges (with 36 alternating second-color wedges), `rotation=0` degrees clockwise, `color="#000000"`, `second_color="#ffffff"`, `glow=0` (center glow from 0 to 1), `glow_color="#ffffff"`, `glow_radius=.15` of the shorter side, `amount=1` |
| `starburst_glow` | Seeded rays with varied length, width, angle, and brightness. `center_x=.5`, `center_y=.5`, `rays=32`, `rotation=0` degrees clockwise, `length=.48` of the shorter element side, `length_variation=.55`, `ray_width=2` degrees, `width_variation=.4`, `angle_jitter=.15` of ray spacing, `intensity=1`, `intensity_variation=.7`, `end_fade=.35`, `core_radius=.055`, `core_intensity=1.1`, `halo_radius=.25`, `halo_intensity=.32`, `color="#ffd263"`, `second_color="#fff5c7"`, `core_color="#ffffff"`, `halo_color="#b45d24"`, `amount=1`, `blend="screen"` (`"add"` or `"normal"`), optional `seed`. Radii are fractions of the shorter side. Optional `ray_settings` is an array of per-ray `{length, intensity, width, angle_offset, color}` overrides; unspecified properties keep their seeded values. |
| `tv_signal_off` | `amount=.7`, optional `seed` |
| `film_burn` | `progress=.5` (0–1), `time=0` sec, `amount=1`, `width=34` pixels, `distortion=24` pixels, `color="#ff943e"`, `core_color="#fff3bc"`, `origin="left"` (`"right"`, `"top"`, or `"bottom"`), optional `seed`; edge glow wipes the outgoing layer for a cut. `canvas=true` makes the burn span the composition, used by the scene transition. |

Noise driven effects use integer seeds so repeated renders of a frame are
identical. `lut` accepts the cube text directly as a Lua string. Blur and edge effects use the captured layer's pixel
dimensions. The current software path is intended for correctness; large blur
radii and multiple full frame effects increase render time.

Generated overlays are confined to the element carrying the effect, including
its alpha coverage.
Use `effects={Layercake.fx.gridlines{...}}` on an image,
shape, or other element. The film-burn scene transition is available as
`Layercake.transitions.film_burn{duration=.5}`.
