# Built-in backgrounds

`Layercake.bg` contains procedural backgrounds rendered by embedded GLSL shaders.
Its constructors return source descriptors; place one in a scene or group with
`scene:shader`. Effects that process existing content live in
[`Layercake.fx`](built-in-effects.md#native-source-processing-filters).
Layercake embeds the GLSL sources and compiles them on demand. A built-in
shader requires no external file or `shaders` declaration.

Choose from [scenic backgrounds](scenic-backgrounds.md) and [graphic backgrounds](#graphic-backgrounds).
Use `alpine_glow`, `moonlit_tide`, `firefly_garden`, `cloud_sea` or `city_rain` for
a landscape. The graphic presets range from cut paper to a moving star field.

```lua
local ink = scene:shader {
  source = Layercake.bg.ink_weather {spread = 1.4, glow = 0.8},
  width = 1920, height = 1080,
}

-- In a frame callback, update only the named parameters that changed.
ink:set_params {glow = 1.4}
-- The full form remains available; the preset's defaults fill omitted values.
ink:set {uniforms = {glow = 1.4}}
```

Parameters also accept [reactive values](reactive-values.md), for example
`glow = Layercake.state.bounce(0.8, 1.6, 0.2)` in the shader constructor.

`set_params` merges with earlier parameter changes. The full `:set` form
replaces the node's explicit uniform overrides, while the preset defaults
continue to apply. Colors accept `#RRGGBB` or three finite numeric components.
Unknown names and invalid values are rejected for built-in backgrounds.

| Background | Parameters and defaults |
| --- | --- |
| `ink_weather` | `speed=1`, `time_offset=0`, `spread=1.28`, `detail=1`, `glow=0.62`, `blue={0.025,0.115,0.48}`, `violet={0.30,0.13,0.55}`, `rose={0.99,0.37,0.52}`, `cyan={0.08,0.67,0.76}` |
| `aurora` | `speed=0.3`, `wave_amplitude=0.12`, `wave_detail=0.04`, `ribbon_y=0.74`, `ribbon_width=16`, `filament_density=170`, `glow=1`, `background={0.045,0.054,0.057}`, `gold={0.68,0.47,0.17}`, `teal={0.08,0.4,0.34}` |
| `velvet_light` | `position_x=0.70`, `position_y=0.62`, `radius=0.45`, `softness=0.90`, `intensity=0.65`, `drift=0.12`, `angle=-24`, `stretch=1.8`, `grain=0.035`, `speed=0.35`, `time_offset=0`, `seed=7`, `background={0.012,0.015,0.032}`, `warm={0.96,0.74,0.52}`, `cool={0.32,0.25,0.62}`, `blue={0.08,0.18,0.48}` |
| `silk_current` | `fold_scale=1.40`, `flow_angle=-25`, `warp=0.45`, `sheen=0.65`, `sharpness=32`, `light_angle=135`, `quiet_area=0.65`, `grain=0.012`, `speed=0.20`, `time_offset=0`, `seed=9`, `background={0.008,0.023,0.043}`, `petrol={0.035,0.20,0.31}`, `sea_glass={0.65,0.91,0.87}` |
| `dune_light` | `scale=1.30`, `height=0.45`, `ridge_count=4`, `warp=0.20`, `light_angle=35`, `light_height=0.65`, `contrast=1`, `grain=0.06`, `speed=0.12`, `time_offset=0`, `seed=4`, `sand={0.98,0.82,0.65}`, `clay={0.62,0.28,0.18}`, `background={1,0.87,0.72}` |
| `prism_drift` | `rib_count=18`, `angle=-8`, `bend=0.6`, `refraction=0.45`, `dispersion=0.18`, `glow=1`, `quiet_area=0.95`, `grain=0.008`, `speed=0.12`, `time_offset=0`, `seed=21`, `background={0.012,0.018,0.052}`, `indigo={0.055,0.10,0.40}`, `violet={0.40,0.12,0.66}`, `apricot={1,0.52,0.24}` |
| `eclipse_halo` | `radius=0.515`, `center_x=0.896`, `center_y=0.497`, `softness=0.18`, `glow=0.80`, `rim_width=0.020`, `light_angle=-140`, `drift=0.025`, `quiet_area=0.90`, `grain=0.010`, `speed=0.08`, `time_offset=0`, `seed=23`, `background={0.004,0.007,0.012}`, `apricot={1,0.61,0.36}`, `ivory={1,0.98,0.90}` |
| `chromatic_weave` | `density=32`, `warp=0.35`, `interference=0.60`, `angle=0`, `line_width=0.035`, `glow=0.65`, `quiet_area=0.95`, `grain=0.008`, `speed=0.12`, `time_offset=0`, `seed=19`, `background={0.003,0.009,0.016}`, `teal={0.05,0.55,0.70}`, `violet={0.45,0.08,0.90}`, `amber={1,0.63,0.35}` |
| `paper_fold` | `folds=3`, `depth=0.25`, `angle=30`, `spread=21`, `softness=0.06`, `anchor_x=0.40`, `anchor_y=0.81`, `drift=0.04`, `quiet_area=0.80`, `grain=0.008`, `speed=0.06`, `time_offset=0`, `seed=17`, `ivory={0.99,0.96,0.90}`, `peach={1,0.83,0.69}`, `shadow={0.66,0.61,0.69}` |
| `porcelain_pulse` | `ridges=8`, `depth=0.35`, `softness=0.70`, `center_x=1.06`, `center_y=0.36`, `oval=0.58`, `distortion=0.25`, `light_angle=-135`, `quiet_area=0.90`, `grain=0.004`, `speed=0.12`, `time_offset=0`, `seed=37`, `ivory={0.96,0.935,0.90}`, `mist={0.64,0.69,0.73}`, `rose={1,0.79,0.66}` |
| `topographic_drift` | `density=22`, `line_width=0.75`, `drift=0.10`, `glow=1`, `grain=0.015`, `speed=0.16`, `time_offset=0`, `seed=41`, `background={0.035,0.047,0.055}`, `teal={0.14,0.28,0.32}`, `cyan={0.19,0.65,0.80}` |
| `lava_lagoon` | `scale=1`, `drift=0.12`, `edge_width=0.014`, `glow=1`, `grain=0.018`, `speed=0.18`, `time_offset=0`, `seed=43`, `background={0.082353,0.054902,0.094118}`, `plum={0.207843,0.054902,0.149020}`, `coral={0.933333,0.266667,0.196078}`, `gold={1,0.815686,0.470588}` |
| `orbiting_arcs` | `band_width=0.12`, `rotation=0`, `glow=1`, `grain=0.02`, `speed=0.10`, `time_offset=0`, `seed=47`, `background={0.062745,0.074510,0.082353}`, `petrol={0.090196,0.188235,0.250980}`, `cyan={0.137255,0.721569,0.937255}`, `amber={0.874510,0.694118,0.478431}` |
| `pentagon_tunnel` | `center_x=0.5`, `center_y=0.48`, `rotation=0`, `spacing=0.24`, `glow=1`, `vignette=0.25`, `grain=0.008`, `speed=0.22`, `time_offset=0`, `seed=7`, `background={0.06,0.062,0.065}`, `band={0.16,0.165,0.17}`, `blue={0.03,0.19,0.27}` |
| `swirly_tunnel` | `center_x=0.5`, `center_y=0.48`, `rotation=0`, `spacing=0.32`, `swirl=5`, `twist=0.08`, `glow=1`, `vignette=0.25`, `grain=0.008`, `speed=0.22`, `time_offset=0`, `seed=7`, `background={0.04,0.042,0.045}`, `band={0.14,0.145,0.15}`, `blue={0.005,0.19,0.30}` |
| `synthwave` | `horizon=0.59`, `sun_x=0.5`, `sun_y=0.38`, `sun_radius=0.273`, `stripe_count=7`, `mountain_height=0.115`, `grid_scale=1`, `grid_width=1.1`, `glow=0.65`, `speed=0.45`, `time_offset=0`, `seed=17`, `background={0.028,0.008,0.095}`, `haze={0.82,0.008,0.48}`, `sun_top={1,0.91,0.16}`, `sun_bottom={1,0.025,0.42}`, `mountain={0.08,0.022,0.15}`, `grid_pink={0.95,0.025,0.80}`, `grid_blue={0.30,0.12,1}` |

The parameters are native GLSL uniforms, so animating them does not compile
another shader. `ink_weather` produces a procedural plume.

## Animated backgrounds

- [Illustrated landscapes](landscape-backgrounds.md) and
  [abstract designs](abstract-backgrounds.md) support fixed seeds, signed
  speed, time offsets, grain and custom palettes.
- [Living landscapes](living-landscapes.md) include `wheat_field` and `volcanic_island`.
- [Animated places](animated-places.md) include the clock tower.
- [Nature and space](nature-and-space.md) covers `jellyfish_bloom`,
  `spiral_galaxy` and `solar_flares`.

## Graphic backgrounds

Each of these backgrounds is opaque and samples
`layercake_time * speed + time_offset`. Set `speed=0` to freeze a pose or use a
negative speed to reverse the animation. The default `time_offset` is 0.
`seed` selects a reproducible pattern. Set `grain` to 0 to remove the static
texture or raise it up to 0.25. All palettes accept RGB triples and hex colors.

| Background | Controls and defaults | Palette defaults |
|---|---|---|
| `ribbon_canyon` | `layers=9` sheets per bank (3–16), `angle=-24` degrees, `bend=1` (0–2), `shadow=0.65` (0–1), `speed=0.32`, `grain=0.032`, `seed=89` | `ink={0.055,0.045,0.16}`, `plum={0.47,0.10,0.36}`, `coral={1,0.3,0.25}`, `peach={1,0.86,0.62}` |
| `bauhaus_mobile` | `rows=3` (1–16) of swinging geometric prints, `gap=0.06` of a tile (0–0.42), `swing=1` (0–4), `speed=0.42`, `grain=0.045`, `seed=97` | `paper={0.97,0.91,0.79}`, `ink={0.045,0.13,0.19}`, `rust={0.92,0.24,0.13}`, `ochre={0.98,0.68,0.11}`, `jade={0.07,0.54,0.51}` |
| `star_nursery` | `scale=1` controls nebula frequency (0.2–5), `stars=0.78` controls star density (0–2), `dust=1` darkens the gas lanes (0–2), `glow=1` (0–3), `speed=0.12`, `grain=0.015`, `seed=101` | `space={0.012,0.012,0.055}`, `gas={0.18,0.44,1}`, `ember={1,0.24,0.43}`, `starlight={1,0.94,0.78}` |
| `soap_bubbles` | `size=1` scales all three bubble layers (0.25–4), `iridescence=0.85` controls film color (0–1), `drift=0.8` controls lateral sway (0–1), `speed=0.18`, `grain=0.01`, `seed=103` | `deep={0.025,0.065,0.24}`, `shallow={0.16,0.78,0.78}`, `light={1,0.94,0.99}` |
| `light_tracks` | `lanes=24` strands (2–48) carrying pulses in opposite directions, `spread=1` (0–2), `bend=1` (0–2), `glow=1` (0–3), `speed=0.35`, `grain=0.014`, `seed=107` | `background={0.012,0.025,0.055}`, `cool={0.05,0.74,1}`, `warm={1,0.34,0.07}` |

To check these backgrounds and filters on a desktop with Vulkan and OpenGL, run

After [building with GPU tests enabled](../README.md#build-and-test),
run the scene and graphics suites with

```sh
devenv shell -- ctest --test-dir build-native -R '^(engine-scenes|engine-gpu)$' --output-on-failure
```

## Velvet Light

A self-contained, opaque background with a curved champagne light ridge,
violet pools and fine grain. Place titles above it as ordinary text nodes.
Positions use normalized coordinates (0–1); radius uses a fraction of the
shader's height. `angle` is in degrees; `stretch` elongates the ridge.
`softness` widens its glow, `intensity` scales its light, and `drift` controls
the amount of motion. `speed=0` freezes motion. `time_offset` is in seconds;
`seed` changes the noise and grain. Radius and stretch should be positive;
softness, intensity, drift and grain should be nonnegative.

## Retro backgrounds

Pentagon Tunnel, Swirly Tunnel and Synthwave are opaque native backgrounds with no image
assets or external GLSL dependencies.

```lua
scene:shader {
  width=1920, height=1080,
  source=Layercake.bg.pentagon_tunnel {speed=0.22},
}
-- Or use Layercake.bg.synthwave {speed=0.45} for a scrolling neon landscape.
```

All three use `t = layercake_time * speed + time_offset`, sampled directly from the
owning node's clock. `speed=0` freezes the background; negative speed reverses
motion. `time_offset` is an offset in the scaled motion phase, matching the other
native backgrounds. Seeking to the same frame reproduces the same image.
Colors accept `#RRGGBB`, three numeric components, or reactive color components.

### Pentagon Tunnel

Five straight sides, an upward apex and a horizontal base repeat into a quiet
blue center. Alternating charcoal bands move outward at a constant relative
rate. `center_x`/`center_y` are normalized coordinates; `rotation` is in degrees.
`spacing` is the logarithmic spacing of one light/dark pair, with an effective
minimum of 0.025. `glow` controls blue atmosphere, `vignette` (clamped to 0–1)
darkens the edges, and `grain` adds static seeded fine texture. `background`,
`band`, and `blue` control the dark bands, light bands, and atmospheric tint.
Subpixel rings fade into the center to avoid flicker.

### Swirly Tunnel

Smooth charcoal bands curl around a fixed blue center and flow outward.
`center_x`/`center_y`, `spacing`, `glow`, `vignette`, `grain`, and the three
colors have the same units as Pentagon Tunnel. `rotation` turns the curl in
degrees. `swirl` is the signed angular winding count, rounded and clamped to −8–8;
0 gives concentric circular rings, 5 gives the default spiral, and changing its
sign reverses the handedness. `twist` adds a smooth periodic bend, in light/dark
pairs per winding, to the spiral; 0 removes that bend. Both accept finite
values. Large bends can fold the rings into more elaborate vortices. The
whole windings and analytic pixel gradients keep the angular wrap seamless.
Motion uses the same scaled clock, so `speed=0` freezes all geometry,
negative speed reverses the flow, and `time_offset` selects a reproducible phase.
Unresolved distant bands fade before their pixel frequency reaches 0.25 cycles
per pixel. The shader is procedural and does not sample the concept image.

```lua
scene:shader {
  width=1920, height=1080,
  source=Layercake.bg.swirly_tunnel {swirl=5, twist=0.08, speed=0.22},
}
```

### Synthwave

The floor grid scrolls toward the viewer while the distant mountains and large
striped sun remain stationary. `horizon`, `sun_x` and `sun_y` use normalized
coordinates; y increases downward. `sun_radius` and `mountain_height` use a
fraction of canvas height, so the sun remains round at different aspect ratios.
`stripe_count` rounds to 0–24 (0 gives an unbroken disc). `grid_scale` controls
world-grid density (clamped to 0.05–20), `grid_width` is the approximate line
width in pixels (clamped to 0–8; 0 hides the grid), and `glow` controls grid and horizon bloom.
`horizon` clamps to 0.15–0.9; `mountain_height` clamps to 0–0.35. `seed` selects
the mountain profile. The seven colors control the sky, sunset haze, sun's top
and bottom, mountains, and central/outer grid lines. Unresolved grid cells fade
near the horizon to prevent aliasing.

## Background shaders

Silk Current, Dune Light, Prism Drift, Eclipse Halo, Chromatic Weave,
Paper Fold, and Porcelain Pulse
are opaque, procedural backgrounds.
Add text or images above them as ordinary scene nodes. They render at the
Shader node's size, with no external images or channel textures required.

```lua
local sheen = Layercake.state(0.65)
sheen:set {0.9, at=Layercake.seconds(2), duration=Layercake.seconds(5),
           easing='in_out_sine'}

local silk = scene:shader {
  width=1920, height=1080,
  source=Layercake.bg.silk_current {sheen=sheen, flow_angle=-25},
}
silk:set_params {sea_glass='#A6E8DE'}
scene:text {x=190, y=349, text='Move with intent.', font_size=115,
            color='#F5F7F6'}
```

### Silk Current

Layered petrol drapes with sea-glass sheen, rolled shadows, and a hanging
fold sweeping down from the upper-right. `fold_scale` zooms the draped surface; `flow_angle` rotates the flow in degrees. `warp` adds organic
variation and traveling deformation. Each sheet bends and changes roll width independently
as time advances, while reflected highlights travel across it. `sheen` scales
the highlights, and `sharpness` narrows them.
`light_angle` rotates the light direction in degrees. `quiet_area` (0–1)
reduces activity behind titles on the left. `background`, `petrol`, and
`sea_glass` set the dark base, fold body, and highlight colors.

### Dune Light

Layered sand and clay forms with directional shading and granular texture.
`scale` zooms the forms; `height` controls their relief and ridge highlights.
`ridge_count` is rounded and clamped to 1–8. `warp` changes ridge variation.
`light_angle` is in degrees and `light_height` sets the light's elevation
component. `contrast` shapes the shading response. `sand`, `clay`, and
`background` set the material and clear area colors.

For these backgrounds, `grain` sets static texture strength. Positive scales,
sharpness, light height and contrast are recommended; warp, sheen, height
and grain should be nonnegative. Numeric controls and individual color
components accept reactive values. Shader clocks sample composition time
directly as `time * speed + time_offset`, so seeking needs no simulation
replay. `speed=0` freezes motion; `time_offset` selects a pattern time in
seconds after speed scaling; `seed` changes the deterministic noise.

These backgrounds require Vulkan or OpenGL.

### Prism Drift

Broad fluted glass faces with localized indigo and apricot reflections,
paired edge glints, and brighter focusing at the center of each light pool.
`rib_count` controls rib frequency, accepts fractional values for smooth
animation, and is clamped to at least 1. `angle` rotates the ribs in degrees;
`bend` curves them. `refraction` changes the distortion of the internal light
field; `dispersion` separates its color channels. `glow` controls overall
illumination. `quiet_area` (0–1) darkens the left for bright titles.

Prism Drift uses the same parameter update, reactive value, opacity and clock
conventions as the backgrounds above. Use nonnegative refraction, dispersion,
glow and grain. Each color is configurable. For example:

```lua
local refraction = Layercake.state(0.45)
refraction:set {0.75, at=Layercake.seconds(2), duration=Layercake.seconds(4)}
local prism = scene:shader {
  width=1920, height=1080,
  source=Layercake.bg.prism_drift {refraction=refraction, apricot='#FF855C'},
}
prism:set_params {bend=0.8}
-- Full uniform overrides remain supported.
prism:set {uniforms={bend=0.8, refraction=refraction}}
```

### Eclipse Halo

A dark disc surrounded by feathered apricot scattering and an asymmetric ivory
crescent, with a faint outer scattering arc. The upper arc is brighter and
broader, while the unlit side fades into the background.
`radius`, `softness` and `rim_width` are measured relative to the node's height.
`center_x`/`center_y` are normalized coordinates; centers outside 0–1 allow
cropped arcs. The disc stays circular at any aspect ratio. `light_angle` is in
degrees, `drift` is the amplitude of center movement in normalized coordinates,
and `glow` scales the light. The angle controls the main light lobe; a softer
reflected lobe warms the lower arc. `quiet_area` (0–1) protects the dark left title area.
Radius and softness have positive minimums for numerical stability.

### Chromatic Weave

Two closely flowing filament fields form smooth S bends, with offset violet
ribbons and broad apricot highlights. `density` controls line frequency across
the node width (approximately 1.35 filaments per density unit) and accepts
fractional animation values, with a minimum of 1. `warp` bends the lines with
a gradual response at high values; `interference` changes the secondary
field's phase and the warm highlights. `angle` rotates the field in degrees.
`line_width` is the Gaussian core width as a fraction of one line period,
clamped to 0.001–0.45. `glow` scales the soft line halos and surrounding haze. Unresolved high frequencies fade
to their average coverage to avoid aliasing; `quiet_area` (0–1) dims the left.

### Paper Fold

Ivory and peach planes meet in a fan of softly shaded creases. `folds` accepts
fractional values between 0 and 12: an additional fold fades in as the count
increases. `depth` controls shadow, tint and crease intensity. `angle` sets the
fan's direction in degrees and `spread` sets the nominal spacing between
creases in degrees, with a slight outward fan bias. `anchor_x`/`anchor_y` are the normalized crease origin. `softness` is
the shadow falloff relative to node height (the shaded face uses 2.4 times
this distance); `drift` is each crease's angular
motion amplitude in radians, relative to its position at time zero. `quiet_area` (0–1) keeps the left near ivory.

All three use deterministic grain and the shared speed/time-offset conventions
above. Colors and numeric parameters accept reactive values and partial
`:set_params` updates. For example:

```lua
local glow = Layercake.state(0.8)
glow:set {1.1, at=Layercake.seconds(2), duration=Layercake.seconds(4)}
local eclipse = scene:shader {
  width=1920, height=1080,
  source=Layercake.bg.eclipse_halo {glow=glow, apricot='#FF9150'},
}
eclipse:set_params {softness=0.22}
eclipse:set {uniforms={softness=0.22, glow=glow}}
```

### Porcelain Pulse

Soft concentric oval relief in ivory, blue-grey mist shadows and a warm rose
reflection. `ridges` is a continuous frequency control (0–32), with 0.55 radial cycles
per unit relative to node height; it is not an integer object count. `depth` controls relief shading, while `softness` (0–1) changes
the ridge profile from narrow to broad, including the pearly crest edge.
Warm rose reflections are strongest on the lower-right faces. `center_x`/`center_y` use normalized
node coordinates; `oval` stretches the rings vertically (minimum 0.1).
`distortion` adds traveling local deformation. `light_angle` is in degrees.
The rings expand with time while their shape changes independently.
`ivory`, `mist`, and `rose` are all configurable.

Porcelain Pulse follows the same deterministic `speed`, `time_offset`,
`seed`, grain, opacity and parameter-update conventions above. `quiet_area`
(0–1) protects the left title region. Its numeric parameters and individual
color components support `Layercake.state` values. For example:

```lua
local depth = Layercake.state(0.35)
depth:set {0.5, at=Layercake.seconds(2), duration=Layercake.seconds(4)}
local porcelain = scene:shader {
  width=1920, height=1080,
  source=Layercake.bg.porcelain_pulse {depth=depth, mist='#A3B0BA'},
}
porcelain:set_params {softness=0.8}
porcelain:set {uniforms={depth=depth, softness=0.8}}
```

Use `scene:shader` with your own GLSL source or `scene:shadertoy` for
user-defined shaders. `set_params` also works on those Shader nodes, merging
values into their `uniforms` table.

For GPU regression checks on a desktop runner:

After [building with GPU tests enabled](../README.md#build-and-test),
run the scene and graphics suites with

```sh
devenv shell -- ctest --test-dir build-native -R '^(engine-scenes|engine-gpu)$' --output-on-failure
```

### Kinetic backgrounds

`topographic_drift` draws three broad contour hills in teal and cyan around a
quiet graphite basin. `density` controls the elevation contour frequency
(clamped to 2–80, with 0.75 contour cycles per density unit), `line_width`
is the contour width in physical pixels (0.25–4), and
`drift` controls hill deformation (0–0.5). Highlights move over the contours.

`lava_lagoon` draws smooth merging edge lobes with plum interiors, coral
shoulders and golden rims. `scale` controls lobe size, `drift` their displacement,
and `edge_width` the rim thickness relative to node height. The warm colors
and dark central space remain useful beneath foreground content.

`orbiting_arcs` draws two large circular arc groups entering opposite corners.
`band_width` is relative to node height; `rotation` adds an angular offset in
degrees. Cyan and amber highlights and subdued gaps rotate in opposing
directions around fixed centers. Aspect correction keeps the bands circular.

All three use `t = layercake_time * speed + time_offset`. Set `speed=0` for a
still or reduced-motion version, use negative speed to reverse motion, or
animate `time_offset` to seek. `glow` controls illumination, `grain` adds static
texture, and `seed` makes the texture repeatable. These backgrounds obey node
bounds and opacity and accept reactive numeric values and color components.

```lua
local background = scene:shader {
  width=1920, height=1080,
  source=Layercake.bg.lava_lagoon {speed=0.18, gold='#FFD078'},
}
background:set_params {glow=0.8}
```

Focused native Vulkan regression checks:

After [building with GPU tests enabled](../README.md#build-and-test),
run the scene and graphics suites with

```sh
devenv shell -- ctest --test-dir build-native -R '^(engine-scenes|engine-gpu)$' --output-on-failure
```
