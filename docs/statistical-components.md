# Statistical components

These retained native charts are available through `Layercake.components`, a
themed component factory, and `scene.add.charts`. Each accepts `{}` and exposes
editable native nodes through `component.parts`. They use a pure reactive view:
seeking forward, backward, or repeatedly to a time produces the same geometry.

```lua
local chart = scene.add.charts:ternary_plot {
  width=640, height=360,
  points={{id='draft', label='Draft', a=4, b=3, c=3}},
  show_labels=true,
}
chart:set_state {points={{id='draft', label='Draft', a=6, b=2, c=2}}}
```

All charts default to `width=640`, `height=360`, and `progress=1`; dimensions
must be at least 240 × 180. `x`, `y`, `opacity`, `name`, `font_family`,
`font_size`, and `font_weight` follow the normal component options. Default
labels use the theme family and weight 600, with fitted sizes from 11–14 px.
Explicit font sizes must be integers from 8–64 and weights from 1–1000.
Labels fit their slots and the whole component is clipped by `parts.content`.

Dimensions, fonts, record counts, record IDs and order, and the individual
construction options identified below are immutable. Other documented values
may be reactive or changed with `set_state`. Complete initial options are
validated before a root is attached. An invalid patch preserves the previous
state and all native handles. Record IDs are unique nonempty strings. Numbers
must be finite. Every point, cell, and label is allocated once.

## Correlogram

`correlogram` draws a square correlation matrix. `variables` contains 1–10
records `{id, label?}` and `matrix` is a dense square array with matching
dimensions. Every value must be in `[-1,1]`. Defaults contain three variables
and a 3 × 3 example matrix. Authored matrices are displayed as supplied;
symmetry and unit diagonals are not inferred or imposed.

Circle **area**, rather than radius, is proportional to absolute correlation:
`radius = maximum_radius * sqrt(abs(value) * progress)`. Zero correlations
have no circle. Sign selects `positive_color` (theme `info`) or
`negative_color` (theme `error`). `show_values=true` adds signed two-decimal
cell labels and is fixed at construction. Cells require at least 32 × 32 px;
larger matrices need greater dimensions. Row and column labels are fitted
individually. `progress` reveals circle area and value-label opacity.

Parts: `content`, `row_labels`, `column_labels`, `cells[row][column]`,
`by_id[row_id][column_id]`, `positive_label`, and `negative_label`. Each cell
exposes `background`, `circle`, and `value`.

## Ternary plot

`ternary_plot` places up to 64 `points` records
`{id, a, b, c, label?, color?}` inside an equilateral triangle. Empty points
are valid. Parts must be nonnegative and at least one must be positive.
Coordinates normalize by their sum, using scaled arithmetic so finite large
inputs do not overflow. Pure A is the top vertex, pure B the bottom-left
vertex, and pure C the bottom-right vertex. Equal parts land at the centroid.

`vertices` contains exactly three `{id,label?,color?}` records in A/B/C order;
defaults are `a/A`, `b/B`, `c/C`. Changing vertex labels does not rename the
point fields `a`, `b`, and `c`. `grid_steps=4` is a fixed integer from 2–10;
each of the three constant-composition grid families contains
`grid_steps-1` lines. `radius=5` (2–16) and `show_labels=false` are fixed.
`selected_id` dims other points. When enabled, point labels stay within the
component bounds; authors should space labeled compositions to avoid collisions.
`progress` interpolates from the centroid to each normalized composition.

Parts: `content`, `outline`, `grid`, `vertices`, `points`, and `by_id[id]`.
Each vertex exposes `marker` and `label`; each point exposes `point` and
`label`.
