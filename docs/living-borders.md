# Living borders

Six animated effects follow the opacity contours of images, text, shapes,
and groups, including internal holes and the physical edges of opaque images.
Use their unprefixed names through `Layercake.fx`. Preview and export support
Vulkan and OpenGL, with compute shaders and integer textures. Software rendering
reports these native filters as unsupported.

```lua
local border = scene:group {
  x=80, y=80, width=840, height=520,
  effects={Layercake.fx.chain_drive {
    width=22, link_size=20, color='#9baabb', accent_color='#ffffff', speed=.5,
  }},
}
border:image {x=30, y=30, width=780, height=460, src='graphic.png'}
border:set_effect_params(1, {shine=.8})
```

## Shared controls and layout

Every effect accepts `amount=1`, `width`, `color`, `seed`, `speed`, `phase=0`,
and `time_offset=0`. Colors accept `#RRGGBB` or three-component RGB vectors.
Every numeric control and color can be reactive or updated with `set_effect_params`.
Unknown parameters, invalid colors, and nonfinite values are rejected.

`amount` clamps to 0–1; zero is an exact bypass. `width` clamps to 4–28 captured-layer
pixels and describes the entire band centered on the opacity contour. Leave at
least `width/2 + 2` transparent pixels around the source to see exterior details;
put the artwork in a larger transparent group as above. Capture bounds clip
output. Stacked outward effects need the sum of their margins. Small contours
may fit fewer motifs, and closely neighboring bands can overlap.

`contour_sonar` draws only in the inner half of this band and preserves the source
alpha exactly. It needs no outside padding. The other effects composite over the
artwork, preserve its coverage, and can extend into transparent space. Empty
input remains empty, and RGB changes within opaque artwork do not create emitters.

The animation clock is `phase + (composition_time + time_offset)*speed`.
`speed` clamps to −100–100, `phase` to −10,000–10,000, and `time_offset` to
−100,000–100,000 seconds. Zero speed freezes; negative speed reverses. `seed`
clamps to 0–65535 and selects a repeatable arrangement. Random events are computed
from that clock, so scrubbing, isolated frames, and repeated exports agree.

Printed motifs use stable closed-loop positions and smooth analytic headings.
A GPU spatial index supplies every nearby motif, including motifs from another
close outline or a distant part of the same loop. Overlap order is stable across
frames; moving the source does not randomly reseed its decorations.
They follow outer contours and holes without resetting at corners. Their spacing
fits a whole number of slots into each loop. Width limits also bound departing
sparks and grains: these are decorative border effects, not unrestricted
particle simulations.

## Effects

### Shoreline

`Layercake.fx.shoreline` — Uneven waves wash against the outline, leaving foam patches that stretch and dissolve.

| Control | Default | Range |
|---|---|---|
| `width` | `24` | 4–28 px |
| `wave_height` | `0.7` | 0–1 |
| `foam` | `0.8` | 0–1 |
| `turbulence` | `0.65` | 0–1 |
| `wash` | `0.6` | 0–1 |
| `color` | `{0.07, 0.45, 0.62}` | RGB, 0–1 per component |
| `foam_color` | `{0.88, 0.99, 1}` | RGB, 0–1 per component |
| `seed` | `1009` | 0–65535 |
| `speed` | `0.45` | −100–100 |

### Arc Weld

`Layercake.fx.arc_weld` — A moving welding point throws sparks and leaves a glowing seam that cools behind it.

| Control | Default | Range |
|---|---|---|
| `width` | `24` | 4–28 px |
| `sparks` | `0.75` | 0–1 |
| `heat` | `0.9` | 0–1 |
| `cooling` | `0.6` | 0–1 |
| `seam` | `0.7` | 0–1 |
| `color` | `{0.38, 0.46, 0.53}` | RGB, 0–1 per component |
| `hot_color` | `{1, 0.89, 0.64}` | RGB, 0–1 per component |
| `seed` | `1031` | 0–65535 |
| `speed` | `0.6` | −100–100 |

### Chase Lights

`Layercake.fx.chase_lights` — Glass bulbs stay attached to the outline while colored light sequences chase around it.

| Control | Default | Range |
|---|---|---|
| `width` | `18` | 4–28 px |
| `spacing` | `22` | 10–36 px |
| `bulb_size` | `5` | 2–7 px |
| `chase` | `0.8` | 0–1 |
| `glow` | `0.7` | 0–1 |
| `flicker` | `0.1` | 0–1 |
| `color` | `{1, 0.83, 0.36}` | RGB, 0–1 per component |
| `accent_color` | `{1, 0.33, 0.48}` | RGB, 0–1 per component |
| `seed` | `1033` | 0–65535 |
| `speed` | `0.7` | −100–100 |

### Chain Drive

`Layercake.fx.chain_drive` — Interlocking metal links travel around the outline and rotate through corners.

| Control | Default | Range |
|---|---|---|
| `width` | `22` | 4–28 px |
| `link_size` | `20` | 10–32 px |
| `thickness` | `2` | 1–4 px |
| `twist` | `0.4` | 0–1 |
| `shine` | `0.75` | 0–1 |
| `color` | `{0.61, 0.68, 0.76}` | RGB, 0–1 per component |
| `accent_color` | `{0.91, 0.95, 1}` | RGB, 0–1 per component |
| `seed` | `1039` | 0–65535 |
| `speed` | `0.5` | −100–100 |

### Contour Sonar

`Layercake.fx.contour_sonar` — Thin waves travel inward from every silhouette, including the edges of holes.

| Control | Default | Range |
|---|---|---|
| `width` | `28` | 4–28 px |
| `spacing` | `6` | 3–16 px |
| `thickness` | `1` | .5–3 px |
| `fade` | `0.7` | 0–1 |
| `glow` | `0.4` | 0–1 |
| `color` | `{0.38, 0.95, 0.8}` | RGB, 0–1 per component |
| `accent_color` | `{0.82, 1, 0.96}` | RGB, 0–1 per component |
| `seed` | `1049` | 0–65535 |
| `speed` | `0.6` | −100–100 |

### Sand Erosion

`Layercake.fx.sand_erosion` — Granular sand gathers along the edge, shifts in avalanches, and drifts with passing gusts.

| Control | Default | Range |
|---|---|---|
| `width` | `26` | 4–28 px |
| `grain` | `1.5` | .75–3 px |
| `erosion` | `0.6` | 0–1 |
| `gust` | `0.7` | 0–1 |
| `wind` | `8` | −24–24 px |
| `density` | `0.8` | 0–1 |
| `color` | `{0.86, 0.66, 0.43}` | RGB, 0–1 per component |
| `accent_color` | `{1, 0.94, 0.69}` | RGB, 0–1 per component |
| `seed` | `1051` | 0–65535 |
| `speed` | `0.4` | −100–100 |

## Validation

After [building with GPU tests enabled](../README.md#build-and-test),
run the scene and graphics suites with

```sh
devenv shell -- ctest --test-dir build-native -R '^(engine-scenes|engine-gpu)$' --output-on-failure
```

Native tests cover controls and colors, opacity,
alpha-only boundaries, holes, physical borders, empty input, image/text/shape
sources, freezing and reverse seeking, bypass, and stacked filters. Additional
checks cover adjacent-contour visibility, translation without reseeding, tiny
phase changes, and cached changing captures versus isolated frame rendering.
