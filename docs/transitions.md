# Edit transitions

`Layercake.transitions` supplies 93 seekable transitions for
`Layercake.edit`. Place a transition between two scenes in the same `scenes`
array. Its duration overlaps those scenes and does not extend the edit.

```lua
local T = Layercake.transitions
return Layercake.edit {
  width = 1920, height = 1080, fps = 60,
  scenes = {
    {name = "Before", duration = 2, build = draw_before},
    T.crossfade {duration = .5},
    {name = "After", duration = 2, build = draw_after},
  },
}
```

Every constructor accepts `name`, `duration`, `cut_at`, and `easing`.
`cut_at` is measured from the start of the transition and must lie strictly
inside `duration`; it defaults to the midpoint. The default duration is .5
seconds, .8 for most camera and optical transitions, and .55 for `blink_cut`.
`easing` names a `Layercake.animation.easing` curve or supplies a
function from 0–1 to 0–1. `slide_in`, `slide_away`, `push`,
`wipe`, and `luna_wipe` accept `direction`
(`left`, `right`, `up`, or `down`; default `right`). `fade_through_black` and
`cut_on_flash` accept `color` to override their black or white overlay. A
constructor can also be called through
`Layercake.transitions.make("name", options)`.

`diagonal_wipe` and `corner_push` accept `corner` (`top_left`, `top_right`,
`bottom_left`, or `bottom_right`). `blinds` accepts `blind_count` (2–32) and
`axis` (`vertical` or `horizontal`). `luna_wipe` accepts `softness` (0–1) for
its gradient edge. `blur_crossfade` accepts `blur_radius` (0–64).
`film_burn` accepts `direction` for its travel direction, `burn_width` (2–200
pixels), `distortion` (0–150 pixels), `seed`, `color`, and `core_color`. It burns
the outgoing scene from an edge to reveal the incoming scene. For example,
`Layercake.transitions.film_burn{duration=.8,direction="right",seed=7}`.

## Available transitions

These use the adjacent authored scenes. For fades, slides, pushes, wipes,
reveals, zooms, and blur dissolves, Layercake temporarily overlaps scene
visibility, holding the outgoing scene's last frame and incoming scene's first
frame outside their normal intervals. `fade_through_black` and `cut_on_flash`
retain a hard scene cut under their opaque overlay. Authored scene durations
and cut positions stay fixed.

| API name | Motion |
|---|---|
| `fade_in` | Incoming scene gains opacity over outgoing. |
| `crossfade` | Outgoing fades out as incoming fades in. |
| `fade_through_black` | Opaque black covers the exact cut. |
| `slide_in` | Incoming slides over outgoing from an edge. |
| `push` | Incoming pushes outgoing across the viewport. |
| `wipe` | A straight edge reveals stationary incoming content; `edge_smoothness` enables a feathered edge. |
| `split_reveal` | A central opening grows to reveal incoming content. |
| `zoom_through` | Outgoing grows while incoming settles into place. |
| `blur_dissolve` | Outgoing blurs and fades as incoming sharpens. |
| `cut_on_flash` | Opaque white briefly covers the hard cut. |
| `slide_away` | Outgoing scene slides away to expose the stationary incoming scene. |
| `diagonal_wipe` | A diagonal edge reveals the incoming scene from a corner. |
| `iris_reveal` | A circular opening grows from the center. |
| `radial_wipe` | A clockwise sector reveals the incoming scene. |
| `squeeze` | Incoming content expands horizontally from a compressed center. |
| `blinds` | Repeated strips open together. |
| `luna_wipe` | A simple linear gradient reveals the incoming scene. |
| `corner_push` | Incoming content enters diagonally while nudging the outgoing scene. |
| `blur_crossfade` | The scenes crossfade while exchanging a soft blur. |
| `film_burn` | A glowing edge burns away the outgoing scene to reveal the incoming scene. |
| `fade` | Outgoing scene fades over stationary incoming content without darkening the midpoint. |
| `disc` | A feathered circular reveal expands from a configurable origin. |
| `stripes` | Alternating angled bands sweep in opposite directions with staggered timing. |
| `zoom` | Outgoing content grows gently by up to 15% while fading away. |
| `honeycomb` | Hexagonal cells reveal outward from a configurable origin. |
| `vortex` | A rotating three-armed spiral reveals the next scene. |
| `pixel` | A block dissolve combines an outward reveal with deterministic cell noise. |
| `diamond` | Expanding diamonds spread through a grid, delayed by distance from the origin. |
| `golden` | A rotating golden-ratio logarithmic spiral reveal. |
| `melt` | A downward sweep with a wavy, dripping edge. |
| `ink` | Multiple organic blooms spread and merge to reveal the next scene. |
| `ripple` | Expanding water ripples refract both scenes as they dissolve. |
| `aperture` | A rotating polygonal shutter aperture opens. |
| `voronoi` | Irregular polygon cells reveal in a seeded outward wave. |
| `contour` | Winding topographic bands widen and merge. |
| `dots` | Circles grow across a grid with an outward delay. |
| `noise` | Soft clouds of seeded noise dissolve into the next scene. |
| `luma` | Bright outgoing pixels reveal first; `reverse=true` reveals dark pixels first. |
| `wind` | Fine, uneven streaks sweep in the chosen direction. |
| `grid_flip` | Staggered tiles turn from the outgoing scene to the incoming scene, with shaded backs and gaps. |
| `page_curl` | A corner rolls diagonally away, showing a shaded paper underside and a shadow on the incoming scene. |
| `glitch` | Seeded horizontal slices shift with RGB separation, then resolve into the next scene. |
| `shatter` | Triangular shards rotate, shrink and fly outward, revealing the incoming scene. |
| `sand` | The outgoing image breaks into individual grains that shrink and drift away. |
| `ribbons` | Staggered strips peel away around shaded cylindrical rolls. |
| `weave` | Horizontal and vertical strips slide in, alternating over and under at their crossings. |
| `zipper` | A toothed seam travels across the scene while its two panels bend outward. |
| `brush` | Broad, alternating paint strokes reveal the next scene with textured bristle tips. |
| `cube` | The scenes turn on adjacent perspective-projected faces of a cube. |
| `tear` | A ragged paper seam travels across the outgoing scene and pulls its two sides apart. |
| `curtain` | The outgoing image gathers into shaded fabric pleats at both sides. |
| `frost` | Branching ice crystals spread into a complete frozen sheet, then thaw into the next scene. |
| `waterline` | A moving water surface reveals the incoming scene with refraction and a bright meniscus. |
| `crt` | The image collapses into a glowing phosphor line, then expands into the incoming scene. |
| `shuffle` | Two tilted scene cards move apart, exchange depth and return with the next scene in front. |
| `film_strip` | Film frames advance past perforated side rails with directional motion blur. |
| `jigsaw` | Interlocking incoming pieces arrive from four edges and assemble into a complete image. |
| `pinwheel` | Multiple fan blades open around a center with a slight twist in the incoming image. |
| `accordion` | Rigid pleats compress the outgoing image toward one edge. |
| `raindrop` | Refracting drops expand and join into the incoming scene. |
| `smoke` | Turbulent smoke covers the scene exchange, then drifts clear. |
| `cross_zoom` | Opposing zooms meet in a burst of radial motion blur. |
| `scanline` | A glowing scanner reveals the incoming image with a raster trail. |
| `hex_flip` | Hexagonal tiles turn over in a wave from a chosen origin. |
| `roller` | The outgoing image rolls onto a shaded cylinder. |
| `burn_away` | Charred edges and glowing embers consume the outgoing scene. |
| `lightning` | A branching electric crack sweeps across the scene. |
| `radar` | A rotating beam reveals the next scene with fading scan rings. |
| `shred` | Narrow strips slide away at staggered times. |
| `chevron` | Layered V-shaped bands sweep across the image. |
| `liquid` | Flowing distortion blends the two scenes. |
| `halftone` | Tonal dots build the incoming image, then resolve into detail. |
| `petals` | A rotating flower-shaped reveal expands from a chosen center. |
| `shutter_dive` | Shaded aperture blades open as a camera push carries the incoming image through the opening. |
| `frame_pullback` | The outgoing image recedes into a tilted frame, then departs over the incoming scene. |
| `whip_pan` | Fast camera translation crosses through directional motion blur. |
| `lens_focus` | A magnifying circular reveal grows from a chosen origin. |
| `chrome_sweep` | A curved reflective strip sweeps across the scene exchange. |
| `prism_panels` | Staggered mirrored facets refract both scenes with shaded edges and glints. |
| `satin_curtain` | A billowing satin sheet sweeps across the exchange between two scenes. |
| `mirror_shards` | Irregular pieces of broken mirror refract the scene captures at staggered times. |
| `triangle_tunnel` | Nested triangular rims expand as the incoming scene opens. |
| `blink_cut` | An eyelid-shaped opening closes to black across the cut and reopens. |
| `ribbon_thread` | Interlaced, illuminated ribbons travel with a curved reveal. |
| `slash_split` | A diagonal strike separates the outgoing scene into two moving pieces. |
| `paper_bloom` | A torn opening with a fibrous edge grows into the next scene. |
| `fluted_wipe` | A moving bank of glass flutes refracts both scenes across the cut. |
| `panel_cascade` | Uneven panels slide their incoming crops in from alternating sides. |
| `cross_push` | The two halves of the scene push in opposite directions. |
| `step_wipe` | The next scene travels across a staircase-shaped edge. |
| `tail_light_wipe` | Two elongated lights expand and join into the incoming scene. |
| `tunnel_rush` | Perspective rails and peripheral stretch carry the scene change. |
| `magenta_flame` | Curling bands of light uncover the next scene. |

## Camera transitions

`shutter_dive`, `frame_pullback` and `whip_pan` use both adjacent scene captures. Their
default duration is `.8` seconds. They preserve exact endpoints, premultiplied
transparency, edit overlays and arbitrary seeking in software and Vulkan.

```lua
local T = Layercake.transitions
T.shutter_dive {duration=1.3, blade_count=7, angle=12, intensity=1.35}
T.frame_pullback {duration=1.5, angle=-10, perspective=.75, border_width=.025}
T.whip_pan {duration=.8, direction='left', intensity=1.2}
```

Shutter Dive and Frame Pullback accept normalized `center_x`/`center_y` origins (default `.5`) and
`intensity` from `0` to `2` (default `1`) for camera travel.
Shutter Dive accepts `blade_count` from `3` to `12` (default `6`), `angle` in
degrees and `edge_smoothness` from `0` to `1` (default `.3`). Frame Pullback
accepts `angle` in degrees, `perspective` from `0` to `1` (default `.6`), and
`border_width` from `0` to `.2` of canvas height (default `.06`). A zero border
omits its light rim. The frame is procedural and does not require a device model.

Whip Pan accelerates the outgoing camera, crosses through directional motion
blur, and settles on the incoming scene. `direction` is `right` (default),
`left`, `up` or `down`; `intensity` from `0` to `2` controls travel and smear.
At intensity `0`, it becomes a stationary dissolve.

## Optical transitions

`lens_focus` grows a convex circular reveal from the chosen origin. The incoming
scene is magnified inside it, with an edge highlight and a small outer shadow.
`chrome_sweep` moves a curved reflective strip across the outgoing scene,
revealing the incoming scene behind it. Its reflections use the authored scenes.
Both default to `.8` seconds and have matching software and Vulkan kernels.

```lua
T.lens_focus {duration=1.3, center_x=.5, center_y=.5, intensity=1.4,
  border_width=.035, glow=1.4}
T.chrome_sweep {duration=1.25, direction='right', intensity=1.2,
  frequency=5, roughness=.8, angle=22}
```

Lens Focus accepts normalized `center_x`/`center_y` (default `.5`),
`intensity` (0–2, default 1) for magnification, `border_width` (0–.2, default
`.06`) for edge-light width, `glow` (0–2, default 1), and `edge_smoothness`
(0–1, default `.3`). Border width 0 removes the edge highlight and shadow.

Chrome Sweep accepts the four cardinal `direction` values (default `right`),
`intensity` (0–2, default 1) for strip width/curvature, `frequency` (1–80,
default 8) and `roughness` (0–1, default `.5`) for its curved profile,
`angle` in degrees for slant/phase, and `glow` (0–2, default 1) for highlights.
The strip preserves the underlying scene coverage, including transparency.

Both preserve exact endpoints, overlays and deterministic reverse seeking.

Prism Panels splits the view into mirrored strips that refract the two authored
scene captures during a staggered exchange. It accepts `direction` (`right` by
default, also `left`, `up`, or `down`), `columns` (integer 1–64, default 8),
`intensity` (0–2, default 1) for refraction/shading, `stagger` (0–.8, default
`.35`) for the delay across panels, and `glow` (0–2, default 1) for glints.
Default duration is `.8` seconds. At intensity zero it becomes a staggered strip
dissolve. Mirrored samples and highlights preserve premultiplied transparency;
software and Vulkan share the same geometry and exact endpoints.

```lua
T.prism_panels {duration=1.5, columns=7, intensity=1.4, stagger=.45, glow=1.2}
```

This is a separate preset from the removed `prism` and `tunnel` transitions;
those old constructor names remain unavailable.

## Satin Curtain

`satin_curtain` moves a shaded sheet of fabric across the outgoing scene.
The incoming scene appears behind its trailing edge. Both scene captures
contribute to the transparency beneath the cloth.

```lua
T.satin_curtain {duration=1.45, direction='down', color='#ef3177',
  angle=-16, intensity=1.2, frequency=5, glow=1.4}
```

`duration` defaults to `.8` seconds. `direction` defaults to `down` and
also accepts `up`, `left` and `right`. `color` is a tint with optional
alpha and defaults to `#e73578`. `intensity` (0–2, default 1) controls
the sheet width and billow. `frequency` (1–80, default 8) controls the fold
density, `angle` sets their phase and tilt in degrees, `glow` (0–2,
default 1) adjusts the sheen, and `edge_smoothness` (0–1, default `.3`)
feathers the fabric edge.

## Mirror Shards

`mirror_shards` uses `columns` (integer 3–24, default 8) irregular
wedges radiating from `center_x` and `center_y`. `angle` rotates the
pattern and `seed` changes the cracks. `intensity` controls distortion,
`stagger` controls the spread in turnover times, and `glow` controls
the reflected highlights. `border_width=0` removes the lit crack rims.
The transition preserves scene alpha and renders in software and Vulkan.

```lua
T.mirror_shards {duration=1.65, columns=11, seed=24, angle=-15,
  center_x=.52, center_y=.58, intensity=1.35, stagger=.33, border_width=.078}
```

## Triangle Tunnel and Blink Cut

`triangle_tunnel` opens a triangular window with nested rims that travel outward.
`blink_cut` closes a curved eyelid across the scene cut. It accepts a
normalized origin, `angle`, and `intensity` for lid curvature, and applies
`easing` separately to each phase so the exchange aligns with `cut_at`.
Both accept `angle` in degrees, a normalized `center_x` and `center_y` (default .5),
and `edge_smoothness` (0–1, default .3). Triangle Tunnel uses
`intensity` (0–2, default 1) for rim separation, `glow` for light and
`border_width` for rim thickness.

```lua
T.triangle_tunnel {duration=1.55, angle=10, intensity=1.45, border_width=.065}
T.blink_cut {duration=.55, center_x=.52, angle=-8}
```

## Ribbon Thread and Slash Split

These paired transitions have a default duration of .8 seconds. Use
`direction` to choose a travel direction, `angle` to turn the effect,
and `center_x` and `center_y` to position it. `intensity` and `glow`
range from 0 to 2. `edge_smoothness` ranges from 0 to 1.

- `ribbon_thread` advances a curved reveal behind lit ribbons. Set
  `border_width` for ribbon thickness and `intensity` for the bend.
- `slash_split` draws a bright diagonal strike and moves the pieces on either
  side apart. Set `intensity` for their travel and `border_width` for the strike.

Slash Split eases each side of `cut_at` separately so the exchange follows the authored cut.

```lua
T.ribbon_thread {duration=1.55, direction='right', angle=14, border_width=.09}
T.slash_split {duration=1.48, cut_at=.61, direction='up', angle=-13}
```

## Paper Bloom and Fluted Wipe

These transitions run on software and Vulkan. The default duration is `.8`
seconds. Fluted Wipe aligns its handoff to `cut_at`, including
asymmetric cuts with custom easing.

- `paper_bloom` expands from `center_x` and `center_y`. Use `frequency`,
  `seed`, `roughness` and `intensity` for the tear pattern, `border_width`
  for the fiber fringe, and `color` for its tint.
- `fluted_wipe` uses `direction` and `angle` to steer the moving bank.
  `columns` sets the flute density, `intensity` sets the refraction and
  `glow` sets the highlights.

```lua
T.paper_bloom {duration=1.4, seed=23, roughness=.86, color='#ffe4cc'}
T.fluted_wipe {duration=1.3, columns=13, angle=-16, intensity=1.85}
```

## Panel Cascade

`panel_cascade` defaults to `.9` seconds and `direction='down'` for
vertical panels. Set `columns` to choose the number of panels and
`stagger` to set the fraction of the transition between the first and
last panel starts. Horizontal directions lay the panels out in rows.
The paired transition preserves premultiplied transparency and has exact
endpoints in software and Vulkan.

```lua
T.panel_cascade {duration=1.4, columns=6, direction='down', stagger=.68}
```

## Cross Push and Step Wipe

Both paired transitions preserve scene alpha and have exact endpoints in
software and Vulkan. They align the fronts to the authored `cut_at` time.

- `cross_push` defaults to `.8` seconds and moves two halves in opposite
  directions. Set `direction` to steer the first half, `center_y` to set
  the split across the travel axis, and `edge_smoothness` to soften the
  moving joins.
- `step_wipe` defaults to `.9` seconds. Use `rows` to set the number of
  treads and `intensity` to set how far they protrude. `direction` rotates the
  motion, `edge_smoothness` softens the edge, and `glow` lights it.

```lua
T.cross_push {duration=1.4, direction='right', center_y=.5}
T.step_wipe {duration=1.35, direction='right', rows=5, intensity=1.7}
```

## Night driving transitions

These paired transitions align their peak with the authored `cut_at` and use the
same sampling in software and Vulkan. Set `glow=0` for the underlying scene
movement with the lighting disabled. The `color` alpha also controls the lighting.

| Transition | Controls |
|---|---|
| `tail_light_wipe` | Defaults to .85 seconds. `center_x` and `center_y` are normalized positions. `angle` rotates the lamp axis in degrees, `intensity` changes the lamp spacing and proportions, and `edge_smoothness` softens the reveal. |
| `tunnel_rush` | Defaults to 1 second. `center_x` and `center_y` place the vanishing point, `intensity` sets stretch, `frequency` sets light spacing, and `edge_smoothness` changes the overlap through the cut. |
| `magenta_flame` | Defaults to 1 second. Set `direction`, `frequency`, `seed`, `roughness` and `intensity` to vary the curls. `border_width` sets highlight width and `edge_smoothness` sets feathering. |

```lua
T.tail_light_wipe {duration=1.4, center_y=.58, angle=-8, color='#f02e7d'}
T.tunnel_rush {duration=1.55, cut_at=.84, intensity=1.7, center_y=.53}
T.magenta_flame {duration=1.55, seed=21, frequency=13, color='#f72b85'}
```

## Noctalia-style transitions

The 11 lock screen effects from Noctalia are available under their unprefixed
names: `fade`, `wipe`, `disc`, `stripes`, `zoom`, `honeycomb`, `vortex`, `pixel`,
`diamond`, `golden`, and `melt`. They act on complete scenes, support software
and native GPU rendering, and remain deterministic when seeking or exporting
frames out of order. Scene alpha is interpolated with complementary masks;
transparent scenes remain transparent. Edits using these effects isolate their
scene stack, keeping scene child z values below edit overlays throughout the
timeline. Directions and origins are explicit; there is no runtime
random selection. Pixel uses deterministic integer noise to keep CPU and GPU
cell ordering consistent.

```lua
local T = Layercake.transitions
-- Place any of these between two scene entries:
T.honeycomb {duration=1.5, edge_smoothness=.3, center_x=.35, center_y=.6,
  cell_size=.08}
T.stripes {duration=1, stripe_count=12, angle=30, edge_smoothness=.2}
T.wipe {duration=1.5, direction="right", edge_smoothness=.3}
```

The existing `wipe{}` keeps its hard edge. Supply `edge_smoothness` (including
`0`) to use the Noctalia-style sweep. Other new effects default to `.3` edge
smoothness. Existing `crossfade`, `iris_reveal`, `blinds`, and `zoom_through`
retain their previous behavior.

| Option | Default | Applies to |
|---|---|---|
| `edge_smoothness` | `.3` | Reveal boundary feathering, from `0` to `1`; does not affect `fade` or `zoom`. |
| `center_x`, `center_y` | `.5`, `.5` | Normalized reveal origin (`0`–`1`) for disc, honeycomb, vortex, pixel, diamond, golden. |
| `direction` | `"right"` | Wipe travel direction: left, right, up, down. |
| `stripe_count` | `10` | Stripes: integer from `1` to `64`. |
| `angle` | `0` | Degrees for stripes, golden's initial rotation, and melt's wave phase. |
| `cell_size` | `.08` | Honeycomb, pixel and diamond: cell scale relative to canvas height, greater than `0` and at most `1`. |

All use the usual `.5` second duration and transition easing. Specify
`duration=1.5` for Noctalia's default duration, or `easing="linear"` for a
uniform progress clock. Both ends preserve the complete adjacent scene.

For formula provenance and adaptation details, see
[the Noctalia attribution](../src/third_party/noctalia/README.md).

Layercake samples each scene and transition at the requested frame, including backward seeks.

## Procedural transitions

The twelve additional effects use both adjacent scene captures. Software and
native GPU rendering share the same formulas, seeded integer noise, and absolute
progress. They work with transparent scenes, preserve both exact endpoints, and
keep edit overlays above the transition. `luma` samples the outgoing scene's
unpremultiplied RGB luminance, so its reveal follows the actual image. A uniform
color can therefore finish a luma reveal before the transition's midpoint.

Ink scales its spread to the seeded bloom positions and the complete canvas.
Its textured edges keep advancing into distant corners instead of holding a
clipped region for the last few frames. This also applies to off-center origins
and portrait canvases.

```lua
local T = Layercake.transitions
T.ink {duration=1.2, seed=12, frequency=10}
T.aperture {duration=.9, blade_count=7, angle=15, center_x=.4}
T.luma {duration=1, reverse=true, edge_smoothness=.25}
T.grid_flip {duration=1.4, columns=10, rows=6, seed=5}
T.page_curl {duration=1.2, corner="bottom_right", curl_radius=.16}
```

| Option | Default / range | Applies to |
|---|---|---|
| `edge_smoothness` | `.3`, 0–1 | Ink, aperture, Voronoi, contour, dots, noise, luma, wind. |
| `center_x`, `center_y` | `.5`, 0–1 | First ink bloom; ripple/aperture origin; Voronoi/dots wave origin. |
| `seed` | `1`, integer 0–65535 | Ink, Voronoi, contour, noise, wind, grid flip, glitch. |
| `cell_size` | `.12`, .01–1 of canvas height | Voronoi and dots. |
| `frequency` | `8`, 1–80 | Ink edge detail; ripple waves; contour density; noise scale; wind/glitch strip density. |
| `intensity` | `1`, 0–2 | Ripple displacement and glitch displacement/RGB separation; 0 leaves their dissolve. |
| `angle` | `0`, finite degrees | Aperture's initial rotation. |
| `blade_count` | `6`, integer 3–12 | Aperture polygon. |
| `direction` | `"right"`, left/right/up/down | Wind travel. |
| `reverse` | `false`, boolean | Luma brightness order. |
| `columns`, `rows` | `8`, `6`; integers 1–64 | Grid-flip tile count. |
| `corner` | `"bottom_right"`, any of the four corner names | Page-curl starting corner. |
| `curl_radius` | `.12`, .01–.5 of canvas height | Page-curl rolled edge size. |

Grid flip shows the incoming scene beneath turning tiles. Page curl shades the
paper underside and the incoming scene beneath it. Glitch deliberately jumps
between deterministic slice positions; it does not depend on playback history.
Image sampling clamps at the scene edges, avoiding gaps when distortion reaches
outside a capture. Colors and alpha are interpolated in premultiplied form.

These are original Layercake implementations. Visual references include Perlin,
WaterDrop and GridFlip from GL Transitions.


## Spatial transitions

These seven effects use the same two-scene capture path as the procedural effects.
Their geometry, seeded motion and sampling depend only on absolute progress, so
forward playback, repeated frames and backward seeks produce the same image.
Software and Vulkan share the formulas and preserve premultiplied transparency.
Scene-level and transition labels remain above the effect.

```lua
local T = Layercake.transitions
T.shatter {duration=1.3, columns=7, rows=4, intensity=1.25, seed=11}
T.sand {duration=1.4, direction="right", frequency=11, intensity=1.2}
T.ribbons {duration=1.4, columns=7, direction="up", curl_radius=.18}
T.weave {duration=1.2, columns=9, rows=6, stagger=.5}
T.zipper {duration=1.2, direction="down", frequency=7}
T.brush {duration=1.5, rows=5, frequency=12, stagger=.65}
T.cube {duration=1.1, direction="left", perspective=.8}
```

| Option | Default / range | Applies to |
|---|---|---|
| `columns`, `rows` | `8`, `6`; integers 1–64 | Shatter facet grid and weave strands. `columns` counts ribbons; `rows` counts brush strokes. |
| `stagger` | `.35`, 0–.8 | Shatter, sand, ribbons, weave and brush timing variation. |
| `perspective` | `.6`, 0–1 | Cube camera perspective. |
| `direction` | `"right"`, left/right/up/down | Sand drift; ribbon, weave, zipper and brush travel; cube turn. |
| `intensity` | `1`, 0–2 | Shatter travel/rotation, sand drift, ribbon bowing, zipper bending and brush waviness. |
| `frequency` | `8`, 1–80 | Sand grain density, zipper teeth and brush bristle detail. |
| `seed` | `1`, integer 0–65535 | Shatter, sand, ribbons, weave and brush variation. |
| `center_x`, `center_y` | `.5`, 0–1 | Shatter explosion origin. |
| `curl_radius` | `.12`, .01–.5 of the travel dimension | Ribbon roll radius. |
| `edge_smoothness` | `.3`, 0–1 | Brush tip feathering. |

Shatter moves textured triangles, and sand moves individual textured grains.
Ribbons show shaded paper undersides. Weave alternates the upper strand at every
crossing. Cube maps both full scenes onto adjacent faces; its uncovered corners
show a dimmed blend of the scenes. Displaced image sampling clamps to the canvas
edges.

These are original Layercake kernels, with GL Transitions'
[Cube](https://github.com/gl-transitions/gl-transitions/blob/master/transitions/cube.glsl)
as a visual reference.


## Material and assembly transitions

These eight transitions capture both adjacent scenes and use the same software
and Vulkan sampling path as the other procedural effects. Their geometry is a
function of progress and seed, including the moving fragments and puzzle pieces.
Repeated frames and backward seeks need no simulation history. All effects
preserve exact endpoints, premultiplied transparency and edit overlay order.

```lua
local T = Layercake.transitions
T.tear {duration=1.2, roughness=.8, frequency=8, seed=12}
T.curtain {duration=1.3, frequency=9, intensity=1.4}
T.frost {duration=1.6, cell_size=.32, roughness=.65, seed=11}
T.waterline {duration=1.2, direction="up", frequency=4, intensity=1.3}
T.crt {duration=.8, glow=1.25, frequency=7, intensity=.8}
T.shuffle {duration=1.2, perspective=.75, intensity=.9}
T.film_strip {duration=.8, direction="up", border_width=.09, intensity=1.3}
T.jigsaw {duration=1.6, columns=5, rows=3, tab_size=.22, stagger=.5}
```

| Option | Default / range | Applies to |
|---|---|---|
| `roughness` | `.5`, 0–1 | Tear edge/fibre variation and frost texture. |
| `glow` | `1`, 0–2 | CRT phosphor-line glow; 0 disables the glow. |
| `border_width` | `.06`, 0–.2 of the film's cross dimension | Film side rails and perforations; 0 hides the rails. |
| `tab_size` | `.18`, 0–.3 of a puzzle cell | Jigsaw tab/socket radius; 0 gives straight piece edges. |
| `direction` | `"up"` for waterline/film strip, `"right"` otherwise | Tear travel, curtain opening axis, waterline travel, CRT line orientation, card shuffle and film travel. |
| `frequency` | `8`, 1–80 | Tear detail, curtain pleats, frost surface detail, water waves, CRT scanlines and film perforation density. |
| `intensity` | `1`, 0–2 | Paper bending, curtain drape, water refraction, CRT signal distortion, card tilt, film blur, jigsaw travel/tilt. |
| `seed` | `1`, integer 0–65535 | Tear, curtain, frost, waterline and jigsaw variation. |
| `cell_size` | `.12`, .01–1 of canvas height | Frost crystal spacing. |
| `center_x`, `center_y` | `.5`, 0–1 | Frost wave origin. CRT uses `center_y` for its line position in the chosen orientation. |
| `columns`, `rows` | `8`, `6`; integers 1–64 | Jigsaw puzzle grid. |
| `stagger` | `.35`, 0–.8 | The four jigsaw arrival groups. |
| `perspective` | `.6`, 0–1 | Shuffle card foreshortening. |
| `edge_smoothness` | `.3`, 0–1 | Waterline edge feathering. |

Jigsaw edges are complementary: an internal tab in one piece is the socket in
its neighbor. Outer edges stay straight. Source sampling follows the complete
incoming image, so the assembled pieces align without a seam of the old scene.
Frost swaps scenes beneath a complete ice sheet; CRT uses a dark field and a
luminous line at the cut. Shuffle swaps the card order while the cards are
separated. Film strip uses nine texture samples for its motion blur.

These are original Layercake implementations; GL Transitions'
[Swap](https://github.com/gl-transitions/gl-transitions/blob/master/transitions/swap.glsl)
is a motion reference for shuffle.


## Kinetic transitions

These eight effects are deterministic two-scene kernels with matching software and
Vulkan implementations. They support repeated frames, backward seeks, transparent
sources, portrait canvases and retained composition captures.

```lua
local T = Layercake.transitions
T.pinwheel {duration=1.2, frequency=7, angle=15, intensity=.8}
T.accordion {duration=1.3, columns=8, direction="left", perspective=.8}
T.raindrop {duration=1.5, cell_size=.22, stagger=.35, seed=12}
T.smoke {duration=1.6, frequency=5, roughness=.7, seed=19}
T.cross_zoom {duration=.9, intensity=1.3, center_x=.5, center_y=.5}
T.scanline {duration=1.2, direction="down", frequency=7, glow=1.2}
T.hex_flip {duration=1.4, cell_size=.22, stagger=.4, center_x=.2}
T.roller {duration=1.3, direction="up", curl_radius=.2, intensity=1}
```

| Effect | Controls |
|---|---|
| `pinwheel` | `frequency` is rounded and clamped to 1–24 blades; `angle` sets their initial angle in degrees. `center_x`, `center_y`, `intensity` and `edge_smoothness` control origin, twist and feathering. |
| `accordion` | `columns` sets the fold count; `direction` sets the closing edge; `perspective` controls fold depth and `intensity` controls facet shading. |
| `raindrop` | `cell_size`, `seed`, `stagger`; `intensity` controls refraction. |
| `smoke` | `frequency`, `seed`, `roughness`, `direction`; `intensity` controls the distortion beneath the smoke. The scene changes under full smoke cover. |
| `cross_zoom` | `center_x`, `center_y`, `intensity`; 33 samples per scene form the radial blur. |
| `scanline` | `direction` (default `"down"`), `frequency`, `glow`, `intensity`, `edge_smoothness`; glow 0 disables the bright beam. |
| `hex_flip` | `cell_size`, `center_x`, `center_y`, `seed`, `stagger`; `intensity` controls shading as the tiles turn. |
| `roller` | `direction` (default `"up"`), `curl_radius`; `intensity` controls cylinder shading. |

Other defaults and ranges follow the existing options: direction `"right"`,
frequency 8 (1–80), intensity 1 (0–2), center `.5,.5` (0–1), seed 1 (0–65535),
cell size `.12` (.01–1 of canvas height), stagger `.35` (0–.8), perspective `.6`
(0–1), grid 8 × 6 (1–64 each), curl radius `.12` (.01–.5), glow 1 (0–2),
roughness `.5` (0–1), and edge smoothness `.3` (0–1).

These are original Layercake kernels.


## Graphic and organic transitions

These eight transitions sample both scenes from absolute progress. Software and
Vulkan share their geometry, seeded variation, transparency and exact endpoints.
They preserve overlay order and do not need simulation history for backward seeks.

```lua
local T = Layercake.transitions
T.burn_away {duration=1.5, frequency=9, roughness=.9, glow=1.4, seed=14}
T.lightning {duration=1.1, frequency=16, intensity=1.3, glow=1.6, seed=12}
T.radar {duration=1.5, frequency=6, angle=90, glow=1.4}
T.shred {duration=1.4, direction="down", columns=18, stagger=.55, roughness=.8}
T.chevron {duration=1.2, direction="right", frequency=5, intensity=1.2, glow=1.5}
T.liquid {duration=1.6, frequency=4, roughness=.8, intensity=1.5, seed=19}
T.halftone {duration=1.4, cell_size=.09, angle=20, stagger=.5, intensity=1.4}
T.petals {duration=1.5, frequency=5, angle=15, intensity=1.2, glow=.8}
```

| Effect | Controls |
|---|---|
| `burn_away` | `direction`, `frequency`, `seed`, `roughness`, `edge_smoothness`; `intensity` controls heat shimmer and `glow` controls embers. |
| `lightning` | `direction`, `frequency`, `seed`, `intensity`, `glow`, `edge_smoothness`; frequency controls the jagged arc and intensity controls its displacement and branches. |
| `radar` | `center_x`, `center_y`, `angle`, `frequency`, `glow`, `edge_smoothness`; frequency controls the rings and intensity controls slight refraction. |
| `shred` | `direction` (default `"down"`), `columns`, `stagger`, `seed`, `roughness`, `frequency`, `intensity`; columns is the strip count, and frequency controls the torn edge detail. |
| `chevron` | `direction`, `center_y`, `frequency`, `glow`, `edge_smoothness`; intensity controls the V angle, frequency the trailing bands. The origin is measured across the chosen direction. |
| `liquid` | `frequency`, `seed`, `roughness`, `intensity` control the flow field, blend variation and displacement. |
| `halftone` | `cell_size`, `angle`, `center_x`, `center_y`, `stagger`, `intensity`, `edge_smoothness`; incoming luminance controls dot timing. The grid rotates about the chosen center. Subpixel dots use area coverage. |
| `petals` | `center_x`, `center_y`, `angle`, `frequency`, `glow`, `edge_smoothness`; frequency is rounded and clamped to 3–12 petals, while intensity controls lobing and twist. |

Defaults and ranges follow the existing shared controls: direction `"right"`
(except shred), frequency 8 (1–80), intensity 1 (0–2), glow 1 (0–2), roughness
`.5` (0–1), seed 1 (0–65535), center `.5,.5` (0–1), angle 0 degrees,
cell size `.12` (.01–1 of canvas height), columns 8 (1–64), stagger `.35`
(0–.8), and edge smoothness `.3` (0–1). Glow 0 disables the bright accents.

Halftone begins with cell color samples, then restores the full incoming texture
before completion. Petal coverage is bounded against the canvas corners, and
shred strips travel completely offscreen. These effects do not reserve a large
region for an abrupt final-frame reveal.

These are original Layercake implementations.
