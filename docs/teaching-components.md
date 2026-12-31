# Teaching components

These three builders turn data and timed operations into native Layercake nodes.
Use `Layercake.components`, or a library made with `components.with_theme`.
Each returns `{root, parts}` and a chainable `:set_state { ... }` method.

All accept `x`, `y`, `width`, `height`, theme colors, and `font_family`.
Values can contain `Layercake.state` and derived values. Invalid `set_state`
updates leave the previous component state intact. Width, height, retained
capacities, and declared IDs are fixed when the component is created.

Times here are numbers in **seconds**, relative to the containing sequence.
`at` and `duration` schedule drawing or a math step. Math steps run in array
order and cannot overlap; omitted step times default to `(index - 1) * 1.5`.
`time` overrides the clock; `time_offset` subtracts an offset from it.
`animate = false` shows the completed
result. `easing` accepts `ease_in_out` (default), `linear`, or `ease_out`.
Seeking samples the same result in either direction, without playback history.

## Math transform

Named LaTeX terms move between equations. Reuse an `\id{name}{...}` name for
its counterpart in the next step. Unchanged outlines move at full opacity;
changed outlines crossfade while moving. New and removed terms fade in/out.
Untagged content crossfades as one remaining segment. Nested IDs have disjoint
ownership: an inner ID owns its own glyphs.
Operators can have IDs too: reuse `\id{equals}{=}` in every step to move the
equals sign at full opacity. Apply `\textcolor` only to values, or explicitly
give operators the neutral foreground color.

```lua
Layercake.components.math_transform(scene, {
  width = 900, height = 240, font_size = 64,
  steps = {
    {latex = [[\id{x}{x}+\id{three}{3}=\id{nine}{9}]],
      note = 'Start with the equation.'},
    {latex = [[\id{x}{x}=\id{nine}{9}-\id{three}{3}]],
      at = 1.5, duration = 0.8, note = 'Subtract three.'},
    {latex = [[\id{x}{x}=\id{six}{6}]],
      at = 3, duration = 0.8, note = 'Simplify.'},
  },
})
```

`steps` accepts up to 16 records with optional `id`, `latex`, `at`, `duration`,
`note`/`label`. The first formula is visible initially; later steps transition
from their predecessor. Step count and order stay fixed. The union of named
terms must be declared initially; a later update may omit those terms.
`progress` drives a two-step transform manually, clamped to `[0,1]` before easing.

Options: `font_size` (40, maximum 256), `color`, `display` (true), `fit` (true;
shrink only), `alignment` (`left`, `center`, `right`), `show_note` (true),
`duration` (0.8), and `path_capacity` (8, up to 96 layers per segment).
Up to 32 named terms plus untagged content, with at most 1,024 retained paths.
LaTeX `\textcolor` works inside terms. Typesetting uses the same offline vector
engine as [formula blocks](extended-components.md#formula-block).

Parts: `content`, `note`, `terms`, `by_id[name].from` and `.to`. Each side has
`root` and `paths`. These nodes use source outlines and animated transforms.

For custom choreography, `Layercake.text.latex(latex, {separate_terms = true})`
adds `segments` to its usual result. Each has `id` (empty string for untagged
content), `bounds`, `paths`, and a translation-independent `signature`.
Paths use the full formula's coordinate system. A signature identifies outline
and authored color equality; it is an internal comparison key, not persistent data.

## Number line

```lua
local endpoint = Layercake.state(1)
endpoint:set {3, at = Layercake.seconds(1), duration = Layercake.seconds(1)}
Layercake.components.number_line(scene, {
  width = 900, height = 260, min = -2, max = 4, tick_count = 13,
  points = {{id = 'x', value = endpoint, label = 'x'}},
  intervals = {{id = 'allowed', from = -1, to = endpoint,
    closed_start = false, closed_end = true, label = '-1 < x ≤ 3'}},
  jumps = {{id = 'add', from = 1, to = 3, label = '+2', at = 1, duration = 1}},
})
```

`min`, `max`, values, and interval endpoints may animate through state. Changing
the range zooms the axis. Fraction labels can be strings (`label = '1/2'`);
positions remain numeric. `format_tick = function(value) return ... end`
customizes tick labels, or use `decimals` (1). Tick count is fixed (2–65).

`points`: `{id, value, label, radius = 5, color, visible}` (64 maximum).
`intervals`: `{id, from, to, closed_start, closed_end, offset_y = 16, label,
color, visible}` (32). Endpoints are closed unless explicitly false; open
centers use `background_color`, defaulting to the theme background.
`jumps`: `{id, from, to, height = 45, at, duration, progress, label, color,
visible}` (32). Jumps draw their arc and move the arrowhead along it. Their label
fades in as drawing progresses; the arc already contains the measured text gap.
Omit `at` to show a complete jump, or supply a manual `progress`.

Options: `padding` (28), `axis_y` (60% of height), `axis_color`.
Labels cut actual gaps in every intersecting line around their measured glyphs.
`label_padding` defaults to 3 px and supports reactive values. Gaps expose the
scene behind the component, including gradients and transparency. Use
`label_background_color` (transparent by default) and `label_background_radius`
(0 px, finite and nonnegative) to style label backgrounds. Both support reactive
values and `set_state`; styled labels still cut real gaps around their full bounds. Empty and
hidden labels leave no gap. Point markers have a 2 px outline using
`point_outline_color` (falling back to `background_color` or the theme background);
set `point_outline_width = 0` to remove it.
Parts: `axis`, `arrows`, `ticks`, `points`/`by_id`, `intervals`/`intervals_by_id`,
`jumps`/`jumps_by_id`, `content`, `labels`. Label records expose `label`.
Declared records may be omitted and restored.

## Geometry board

```lua
Layercake.components.geometry_board(scene, {
  width = 900, height = 380, x_min = -0.2, x_max = 2.2,
  y_min = -0.2, y_max = 1.5, grid = true,
  points = {{id = 'A', x = 0, y = 0}, {id = 'B', x = 2, y = 0},
    {id = 'C', x = 0.8, y = 1.2}},
  segments = {{from = 'A', to = 'B'}, {from = 'A', to = 'C'},
    {from = 'B', to = 'C', at = 0.5, duration = 0.8}},
  circles = {{center = 'A', through = 'C', at = 1.5, duration = 1}},
  angles = {{from = 'B', vertex = 'A', to = 'C', radius = 36}},
  perpendiculars = {{from = 'C', line_from = 'A', line_to = 'B', dashed = true}},
})
```

Coordinates use a mathematical y-up world; scaling is uniform in both axes.
Points are `{id, x, y, label, radius = 4, color, label_dx, label_dy, visible}`.
Circle `radius` is in world units; `through` derives it from another point.
Angle `radius` is in screen pixels, with the shortest arc by default, optional
`reflex = true`, and degree labels controlled by `decimals`/`label`.
Perpendiculars project onto the infinite line and include a right-angle marker.
Referenced points must remain present. Degenerate angle rays and projection
lines are rejected; a point on the line produces no right-angle marker.

The board draws segments, circles, angles and perpendiculars in that order,
followed by points and labels. Each group keeps its input order.
Construction records accept `id`, `at`, `duration`, `progress`, `color`,
`line_width` (2), `dashed`, `label`, `visible`. Omit `at` for static geometry.
All point and construction labels cut real gaps in the intersecting construction
lines and grid, using measured glyph bounds. `label_padding` (3 px),
`point_outline_color`, and `point_outline_width` (2 px) work as in `number_line`.
`label_background_color` and `label_background_radius` also work as in `number_line`,
with transparent backgrounds by default.
Empty and hidden labels leave no gap. Coordinates and derived geometry can
animate together. `padding` defaults to 34.
Capacities: 64 points, 128 segments, 32 each of circles, angles, perpendiculars.
Parts: `points`/`by_id`, construction arrays and their `_by_id` maps. Points
have `point`, `label`; constructions have `line`, `label`; perpendiculars also
have `marker`. `grid`, `content`, and the foreground `labels` group are exposed.
Use record visibility and component state to keep label gaps synchronized with
label visibility and text.
