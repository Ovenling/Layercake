# Edge Collection

Ten animated edge effects include the unchanged [Water Stream](edge-decorations.md).
Apply them through `Layercake.fx` to images, native text, shapes or transparent
groups. They run in Preview and export through Vulkan or OpenGL; the software
renderer reports these native shaders as unsupported.

```lua
local art = scene:group {
  x=80, y=80, width=840, height=520,
  effects={Layercake.fx.lava_stream {width=22, color='#ff4006', hot_color='#fff273'}},
}
art:image {x=80, y=80, width=680, height=360, src='graphic.png'}
art:set_effect_params(1, {heat=.65, speed=.4})
```

The [Living Borders collection](living-borders.md) adds six further contour effects. The [Frayed Fabric effect](edge-stories.md) adds loose threads along opacity outlines.

[Chains](chains-effect.md) is a related front-crossing effect: interlocking straps
restrain the artwork, with appear, disappear and static modes. It has independent
link dimensions and material controls.

## Shared controls

`amount=1` blends the effect (0–1); zero is an exact bypass. `seed` selects a
repeatable arrangement (0–65535). Every effect accepts `speed`, `phase=0` and
`time_offset=0`; motion uses `phase + (composition_time + time_offset)*speed`.
Speed ranges from −100 to 100, phase from −10,000 to 10,000, and time offset
from −100,000 to 100,000 seconds. Zero speed freezes and negative speed reverses
the same seekable clock. All controls accept reactive values and updates.

Colors accept `#RRGGBB` or three-element RGB vectors, clamped to 0–1.
Invalid colors, unknown fields and nonfinite numeric values are rejected.
Dimensions are captured-layer pixels. Numeric controls clamp to the ranges below.

## Effects and defaults

### Water Stream

`Layercake.fx.water_stream` — A continuous water ribbon carries ripples and pale
foam around the opacity contour. Its controls and rendering behavior are unchanged;
see [Water Stream](edge-decorations.md) for defaults, ranges and padding.

### Money Flow

`Layercake.fx.money_flow` — A continuous emerald ribbon carries engraved banknotes and embossed gold coins around the alpha contour.

Currency follows a smooth closed curve, with each bill's heading taken from
that same curve. Pixel-sized turns in a sampled outline therefore do not make
the bills rock back and forth as they travel.
The engraving is filtered over each screen pixel's coverage so its fine lines
move steadily along horizontal and vertical edges as well.

| Control | Default | Range |
|---|---|---|
| `width` | `22` | 6–28 |
| `bill_size` | `26` | 14–44 |
| `coin_ratio` | `0.35` | 0–1 |
| `detail` | `0.9` | 0–1 |
| `shimmer` | `0.6` | 0–1 |
| `color` | `'#309e5c'` | RGB color |
| `coin_color` | `'#ffb82e'` | RGB color |
| `seed` | `31` | 0–65535 |
| `speed` | `0.65` | −100–100 |

Leave at least width / 2 + 2 transparent pixels on each side; width is clamped to 6–28 pixels.

### Lava Stream

`Layercake.fx.lava_stream` — Smooth molten banks enclose flowing orange lava, dark cooling plates, bright fissures, and rising heat bubbles.

| Control | Default | Range |
|---|---|---|
| `width` | `22` | 4–28 |
| `crust` | `0.48` | 0–1 |
| `turbulence` | `0.65` | 0–1 |
| `heat` | `0.8` | 0–1 |
| `bubbles` | `0.5` | 0–1 |
| `color` | `'#ff4006'` | RGB color |
| `hot_color` | `'#fff273'` | RGB color |
| `seed` | `41` | 0–65535 |
| `speed` | `0.55` | −100–100 |

Leave at least width / 2 + 2 transparent pixels on each side; width is clamped to 4–28 pixels.

### Sketched Border

`Layercake.fx.sketched_border` — Pencil contours redraw in distinct held poses, with dry graphite grain and a hand-drawn boil.

| Control | Default | Range |
|---|---|---|
| `width` | `10` | 2–28 |
| `strokes` | `3` | 1–5 |
| `roughness` | `0.6` | 0–1 |
| `grain` | `0.55` | 0–1 |
| `wobble` | `0.55` | 0–1 |
| `color` | `'#212933'` | RGB color |
| `seed` | `23` | 0–65535 |
| `speed` | `0.8` | −100–100 |

Leave at least width / 2 + 2 transparent pixels on each side; width is clamped to 2–28 pixels and strokes is rounded to 1–5.

The pencil shape holds between redraws and changes eight times per shader-clock
second. The redraw index is `floor(clock * 8)`, using the shared clock above.
`speed=1` gives eight redraws per composition second; `speed=0` freezes the pose.
Negative speed retraces the same poses, and seeking selects the same drawing.

### Marker Outline

`Layercake.fx.marker_outline` — A broad, filled, single-color marker band grows
outside the artwork. Its irregular outer edge holds still, then jumps to a new
hand-drawn pose. The source's non-transparent pixels retain their original color
and alpha; the band also follows transparent holes and isolated small details.
It has no pencil strands, grain, shading or glow. Only the outer edge is antialiased.

| Control | Default | Range |
|---|---|---|
| `width` | `20` | 1–48 px outward from the source |
| `roughness` | `0.6` | 0–1; uneven outer width |
| `wobble` | `0.65` | 0–1; variation between held drawings |
| `color` | `'#29343b'` | RGB color |
| `seed` | `23` | 0–65535 |
| `speed` | `0.8` | −100–100 |

The shared `amount`, `phase` and `time_offset` controls also apply. Like Sketched
Border, it redraws eight times per shader-clock second. Set `speed=2.5` for one
drawing every three frames at 60 fps, or use `speed=fps/(8*hold_frames)`.
`speed=0` freezes the pose. `wobble=0` preserves one irregular outline;
`roughness=0` produces a uniform band. Seeking reproduces the same drawing.

Leave at least `ceil(width*(1+.28*roughness))+2` transparent pixels on every side
(26 px with the defaults). Apply the effect to a padded transparent group when
the element fills its own bounds. The band cannot extend beyond that capture.
Wide outlines naturally join across narrow gaps and can fill small holes.

```lua
local art = scene:group {
  width=400, height=260,
  effects={Layercake.fx.marker_outline {
    width=20, color='#384c93', roughness=.7, wobble=.8, speed=2.5,
  }},
}
art:rectangle {x=40, y=40, width=320, height=180, radius=24, fill='#acc0e6'}
```

Marker Outline runs on Vulkan and OpenGL.

### God Rays

`Layercake.fx.god_rays` — Broad, gently shimmering light shafts enter from all sides and converge on a configurable center.

| Control | Default | Range |
|---|---|---|
| `reach` | `72` | 12–144 |
| `width` | `9` | 3–24 |
| `density` | `0.7` | 0.1–1 |
| `spread` | `0.45` | 0–1; broadens the angular fans by 1–2.5× |
| `center_x` | `.5` | 0–1, horizontal convergence point |
| `center_y` | `.5` | 0–1, vertical convergence point |
| `intensity` | `1` | 0–1.5 |
| `shimmer` | `0.55` | 0–1 |
| `color` | `'#ffe4a3'` | RGB color |
| `seed` | `79` | 0–65535 |
| `speed` | `0.6` | −100–100 |

Light enters from all sides and travels up to `reach` pixels toward
`center_x, center_y`, normalized to the capture bounds (including group padding).
The effect preserves the original alpha and draws only within its
coverage, including at holes and partial-alpha edges. No exterior padding is
needed. The bounded alpha trace uses at most 144 one-pixel intervals.

Setting `intensity=0` is also an exact bypass.

### Speed Lines

`Layercake.fx.speed_lines` — Fine radial streaks enter from all sides and run toward a configurable center, with moving dash packets.

| Control | Default | Range |
|---|---|---|
| `reach` | `60` | 8–120 |
| `width` | `1.4` | 0.5–4 |
| `density` | `0.7` | 0–1 |
| `center_x` | `.5` | 0–1, horizontal convergence point |
| `center_y` | `.5` | 0–1, vertical convergence point |
| `dash` | `0.6` | 0–1 |
| `taper` | `0.65` | 0–1 |
| `color` | `'#b7e9ff'` | RGB color |
| `seed` | `83` | 0–65535 |
| `speed` | `0.7` | −100–100 |

Streaks enter from all sides and travel up to `reach` pixels toward
`center_x, center_y`, normalized to the capture bounds (including group padding).
They tint the original artwork while preserving its alpha, leaving
transparent pixels and internal holes empty. No exterior padding is needed.

Setting `density=0` is also an exact bypass.

### Glitch Border

`Layercake.fx.glitch_border` — The alpha rim breaks into digital scanline packets, displaced blocks, barcodes, and separated RGB fringes.

| Control | Default | Range |
|---|---|---|
| `width` | `9` | 2–14 |
| `block_size` | `8` | 2–32 |
| `displacement` | `6` | 0–14 |
| `rgb_split` | `3` | 0–8 |
| `frequency` | `4` | 0.2–12 |
| `intensity` | `0.85` | 0–1 |
| `color` | `'#49e6e1'` | RGB color |
| `seed` | `89` | 0–65535 |
| `speed` | `0.8` | −100–100 |

Leave width + displacement + rgb_split + 2 transparent pixels for displaced fringe packets; the smooth local rim search remains at most 16 pixels.

Setting `intensity=0` is also an exact bypass.

### Police Tape

`Layercake.fx.police_tape` — Yellow caution tape wraps the silhouette with black diagonal stripes and repeated POLICE / DO NOT CROSS lettering.

| Control | Default | Range |
|---|---|---|
| `width` | `24` | 10–28 |
| `lettering` | `1` | 0–1 |
| `stripe_scale` | `18` | 8–48 |
| `stripe_width` | `0.35` | 0.12–0.65 |
| `wear` | `0.12` | 0–1 |
| `color` | `'#ffc906'` | RGB color |
| `ink_color` | `'#09090b'` | RGB color |
| `seed` | `17` | 0–65535 |
| `speed` | `0.4` | −100–100 |

Leave at least width / 2 + 2 transparent pixels on each side; width is clamped to 10–28 pixels. Wider tape gives the lettering more room.

### Neon Tube

`Layercake.fx.neon_tube` — A rounded glass tube traces the alpha contour with an emissive core, directional reflections, and a pulsing halo.

| Control | Default | Range |
|---|---|---|
| `width` | `8` | 2–18 |
| `glow` | `0.8` | 0–1 |
| `pulse` | `0.3` | 0–1 |
| `flicker` | `0.15` | 0–1 |
| `glass` | `0.75` | 0–1 |
| `color` | `'#1aebff'` | RGB color |
| `seed` | `53` | 0–65535 |
| `speed` | `0.7` | −100–100 |

Leave at least 16 transparent pixels on each side for the glow; tube width is clamped to 2–18 pixels.

## Contours and capture bounds

Placement uses opacity, including internal holes and physical image borders.
RGB changes within opaque artwork do not create extra edges. Source alpha
coverage is preserved, and empty input remains empty. Money Flow and Lava
Stream use the same smooth subpixel contour distance as Water Stream.

Money Flow and Police Tape trace closed paths around each opacity contour,
including holes and separate shapes. Each bill, coin and character keeps its
identity as it moves around the path and rotates through corners. Spacing fits
an integer number of motifs into each loop so the origin has no animation
seam. Small loops may contain only part of the tape's message. The stamps keep
their shape while their position and orientation round each turn; tight,
closely spaced outlines can overlap. These two effects require GPU compute
and 32-bit integer textures on Vulkan or OpenGL. Their contour maps are cached
while the captured artwork stays unchanged and rebuilt when its alpha changes.

Money Flow follows a smooth closed curve with an analytic heading, keeping
pixel-sized contour steps out of the bills' rotation. Nearby bills are drawn
in a stable overlap order, including bills that arrive from another part of a
tight outline.

Lava blends complete flowing surfaces at bends without folding its texture coordinates.
God Rays and Speed Lines converge from all sides toward a shared configurable
center, draw only over source coverage, and preserve the original alpha exactly.

Put artwork inside a larger transparent group for effects that extend beyond
the source, leaving the per-effect padding listed above. Capture bounds clip
all effects. God Rays and Speed Lines need no exterior margin. For stacked
filters, add the required margins; each filter receives the previous result.
Use dark graphite on a light background or lighter graphite on navy.

`glitch_border` is separate from the existing `fx.glitch`. The existing
`bg.synthwave` remains available.

## Validation

After [building with GPU tests enabled](../README.md#build-and-test),
run the scene and graphics suites with

```sh
devenv shell -- ctest --test-dir build-native -R '^(engine-scenes|engine-gpu)$' --output-on-failure
```

Native regression coverage includes alpha boundaries, internal holes, physical
borders, empty and partial-alpha input, controls and colors, deterministic
seeking, freezing/reversal, filter stacking, parent opacity and bypass. God Rays
and Speed Lines retain source alpha while drawing inward; Sketched Border holds
its drawing between deterministic redraws. Water Stream retains its curved-bank,
tiny-dot, thin-stroke and fractional-placement checks.

Money Flow and Police Tape also test travel onto a rotated side, intermediate
corner coverage and complete forward/reverse laps.
Money Flow additionally tracks an individual bill through 60 consecutive
frames to check that it advances and turns without backward rocking or jumps.
It also checks that overlapping bills remain visible across tiny animation
steps on a thin loop.
Consecutive frames on long horizontal and vertical sides track the engraving
separately from the blank bills to detect flickering detail and apparent jumps.
