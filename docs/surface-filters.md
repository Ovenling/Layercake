# Surface, print and textile filters

Apply these six `Layercake.fx` filters to artwork, text, shapes or a group.
They shade the pixels already in the layer, preserving its alpha at every
pixel. Transparent holes stay open and soft edges keep their coverage.
Preview and export require Vulkan or OpenGL.

```lua
local title = scene:text {
  x=80, y=100, width=780, height=180,
  text='GLASS', font_size=128, font_weight=800, color='#46c6d5',
  effects={Layercake.fx.stained_glass {size=18, glow=.7}},
}
title:set_effect_params(1, {lead_color='#15213a'})
```

The pattern spans the captured layer. For a continuous weave across several
objects, put `basket_weave` on their group. Put it on each object separately
to give each one its own weave origin. [Stacked filters](built-in-effects.md)
run in array order.

At `amount=1`, both diagonals of a `cross_stitch` X share one base dye.
In `basket_weave`, each reed is half a tile wide and keeps one dye across
its visible two-tile run. Each pane in `stained_glass` and each stone chip in
`terrazzo` has one base color. The terrazzo base and moving polish remain
continuous across the artwork. Lighting can still vary across each piece,
and every pixel keeps its original alpha. Lower `amount` to mix the source
detail back in.

The shader takes the color from the center of each piece. If that point is
transparent, it picks the most opaque of eight nearby samples. Very thin
marks that miss all nine samples retain their local color.

## Shared controls

- `amount=1` applies the full effect. Values clamp to 0–1 and zero passes
  through the original image.
- The animation clock is `phase + (layercake_time + time_offset) * speed`.
  `phase=0` counts cycles and `time_offset=0` counts seconds. Set `speed=0`
  to hold a pose, or use a negative speed to reverse it. Speed clamps to
  ±100, phase to ±10,000 and the time offset to ±100,000 seconds.
- Lengths use captured-layer pixels. Angles use degrees and clamp to ±3600.
  A `seed`, where listed, selects a repeatable pattern and clamps to 0–65535.
- Colors accept `#RRGGBB` or three numeric RGB components in the 0–1 range.
  Numeric controls accept [reactive values](reactive-values.md). Calling
  `set_effect_params` updates the named controls and retains the others.

## Stone and glass

| Filter | Defaults | Appearance and controls |
|---|---|---|
| `terrazzo` | `size=22, density=.8, polish=.65, accent_color={1,.59,.32}, speed=.14, seed=521` | Three sizes of angular stone chips sit in a speckled base tinted by the source. Size sets the largest pattern spacing (10–120 px). Density controls how many chips appear (0–1). Polish controls a highlight that sweeps across the surface (0–1). |
| `stained_glass` | `size=30, lead=2.5, saturation=1.4, glow=.65, lead_color={.06,.07,.12}, speed=.15, seed=557` | Irregular panes sample the artwork and light up in succession. Size sets the pane spacing (8–160 px). Lead sets the approximate seam width (0–45% of size, in pixels). Saturation controls the glass color (0–2.5) and glow adds warm light (0–1.5). |

## Textiles

| Filter | Defaults | Appearance and controls |
|---|---|---|
| `cross_stitch` | `size=12, thickness=.24, sheen=.65, cloth_color={.94,.86,.74}, speed=.2` | Two diagonal stitches overlap in every square. Size sets the grid spacing (6–64 px). Thickness sets the thread diameter as a fraction of the square (.08–.4). Sheen controls the moving thread highlights (0–1). |
| `basket_weave` | `size=18, angle=32, relief=.8, warmth=.45, speed=.12, seed=523` | Pairs of flat reeds pass over two pairs and under two pairs. Size sets the width of a pair (7–100 px), and angle rotates the weave. Relief controls the crossing shadows and moving light (0–1). Warmth shifts the source toward straw colors (0–1). |

## Print

| Filter | Defaults | Appearance and controls |
|---|---|---|
| `linocut` | `spacing=9, angle=-30, warp=.7, contrast=1.25, ink_color={.08,.13,.21}, paper_color={1,.89,.69}, speed=.16, seed=541` | Curved cuts widen in bright areas and leave ink at edges. Spacing sets the distance between cuts (4–56 px), and angle rotates them. Warp bends the cuts in a moving wave (0–1.5). Contrast controls how quickly they widen (.2–3). |
| `newsprint` | `size=8, registration=1.6, contrast=1.2, ink_color={.06,.13,.22}, accent_color={.96,.23,.12}, speed=.2` | A dark dot screen overprints a diagonal spot-color plate. Size sets the screen pitch (4–48 px). Registration sets the radius of the moving offset between the plates (0–24 px). Contrast changes ink coverage (.2–3). |
