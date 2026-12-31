# Math, relationships, and calendar explainers

These three builders live in `Layercake.components`. They create retained native
nodes, accept reactive values, and return `{root, parts}` with `:set_state { ... }`.
Use `Layercake.components.with_theme { ... }` to share colors and typography.

Common options include `x`, `y`, `width`, `height`, `opacity`, `name`, and
`font_family`. Initial width and height establish fixed bounds. Change properties
managed by a builder through `:set_state`, rather than setting its child nodes.
Invalid patches leave the preceding state intact.

Declare record IDs when constructing a component. IDs may be strings or numbers;
omitting an ID uses the string form of its array index. Updates may reorder,
omit, or restore declared records, but cannot introduce new IDs. Calendar cells
are instead declared by their fixed date range. Labels fit their available space.

Scheduled component fields such as `at`, `duration`, and `stagger` are numeric
seconds. They follow the containing scene or sequence's local clock. `time`
overrides that clock, and `time_offset` subtracts from it. Reverse and random
seeks sample the same authored data without storing playback history.

## Math derivation

```lua
Layercake.components.math_derivation(scene, {
  width = 640, height = 280,
  active_id = 'solve', note_width = 200,
  steps = {
    {id = 'start', latex = [[\id{x}{x} + 3 = 9]],
      highlight = {'x'}, note = 'Start with the equation.', at = 0},
    {id = 'subtract', latex = [[x + \id{plus}{3} - \id{minus}{3} = 9 - 3]],
      cancel = {'plus', 'minus'}, cancel_at = 1.4, cancel_duration = 0.3,
      note = 'Subtract three.', at = 1},
    {id = 'solve', latex = [[x = \frac{12}{2}]],
      note = 'Simplify.', at = 2},
  },
})
```

Each step accepts `latex`, including reactive strings, or the native
[formula descriptors](extended-components.md#formula-block). Steps can mix the
two input modes, while each step's mode remains fixed. LaTeX steps use bundled
math typesetting and native vector paths; `display = false` requests inline math.
Use `\id{name}{math}` to name terms for `highlight` and `cancel`. Named IDs must
be declared in the initial expression. Invalid LaTeX updates preserve the last
valid state. Update `latex` itself to substitute values.

`highlight` and `highlight_style` support all
[formula highlight styles](extended-components.md#highlight-styles), including
per-term text/background colors, opacity, padding, corners, and borders. Set
`highlight_style` on the derivation for shared defaults, on a step for row-specific
defaults, and in that step's `highlight` map for per-term overrides. These levels
merge in that order and support reactive fields. Color strings set text color;
background colors use an explicit `background_color` field:

```lua
Layercake.components.math_derivation(scene, {
  highlight_style = {text_color = '#ffffff', background_color = '#000000', opacity = 1},
  steps = {
    {latex = [[\id{x}{x} + \id{y}{y} = 10]],
      highlight_style = {radius = 6},
      highlight = {x = {text_color = '#ff0000'}, y = '#00ff00'}},
  },
})
```

Descriptor steps support
text/numbers, groups, fractions, scripts, and square roots. Equations scale down
to fit their allotted area. Term structure and IDs are fixed, while text values
can change. `substitutions = {term_id = 'replacement'}` changes declared text
terms. Highlights use the same styles as LaTeX steps. `cancel` accepts one term
ID, an array of IDs, or an ID-to-boolean map. Cancellation strokes can target a
whole structured term.

A step's `at` and `duration` fade the whole row in. Its independent `cancel_at`
and `cancel_duration` draw the cancellation strokes. Omitting an `at` makes that
part visible immediately. `animate = false` shows all authored rows and complete
cancellation strokes. `active_id` highlights a row; `scroll_offset` moves the
rows within the component's clip.

Defaults: `640 × 360`, `padding = 16`, `font_size = 28`, `number_width = 32`,
`note_width = width * 0.3`, `note_font_size = 14`. Row height defaults to at most
76 pixels, reduced to fit the initial step count. Explicit larger rows can be
scrolled. Set `show_numbers = false` to remove step numbers. Layout fields
`padding`, `row_height`, `number_width`, `note_width`, `show_numbers`, and
`font_size` are fixed; `font_family`, equation `color`, `cancellation_color`,
notes, selection, and timing support reactive inputs.

Limits: 16 steps; descriptor formulas support 256 nodes per step and nesting of
12 levels. The combined limit is 512 descriptor nodes and named LaTeX terms.
Individual LaTeX expressions have the limits documented under
[`formula_block`](extended-components.md#formula-block).
Parts: `content`, `steps`, and `by_id`. Each step has
`root`, `background`, `number`, `note`, and `formula`; the nested formula exposes
its own `parts.by_id` term handles.

## Chord diagram

```lua
local weight = Layercake.state(8)
weight:set {24, at = Layercake.seconds(1), duration = Layercake.seconds(2)}

Layercake.components.chord(scene, {
  items = {
    {id = 'product', label = 'Product', color = '#79E3BE'},
    {id = 'platform', label = 'Platform', color = '#8EB6FF'},
    {id = 'design', label = 'Design', color = '#FFD17D'},
  },
  links = {
    {id = 'pp', from = 'product', to = 'platform', value = weight},
    {id = 'pd', from = 'product', to = 'design', value = 12},
  },
  selected_id = 'product',
})
```

Nonnegative link values determine group sector sizes and the width of both ribbon
ends. Links show undirected relationships. A self-link counts twice toward its
group and uses two adjacent ports. Zero-weight groups and links have no geometry.
Selection outlines the group and dims unrelated ribbons to 20% of their usual
opacity. Reactive weights resize sectors and ribbons together.

Groups accept `label` and `color`, or string shorthand. Shared `colors` supplies
a palette; a link's `color` overrides its source group's color. Link `at` and
`duration` fade a ribbon in; `animate = false` displays complete ribbons.

Defaults: `460 × 460`, `radius = min(width, height) / 2 - 48`, `ring_width = 16`,
`angle_gap = 3` degrees, `start_angle = -90` degrees, `ribbon_opacity = 0.55`,
`font_size = 12`, `label_width = 76`, `label_gap = 17`, `min_label_angle = 8`
degrees, link `duration = 0.4`. Override `center_x`/`center_y` to move the circle.
Labels align away from the circle and fit the remaining horizontal space.
`show_labels = false` hides labels. The circle must fit within its bounds and
angular gaps must leave space for sectors. Limits: 32 groups and 128 links.

Parts: `content`, `items`, `by_id`, `links`, and `links_by_id`.
Groups have `shape` and `label`; links are native ribbon paths.

## Calendar heatmap

```lua
local amount = Layercake.state(2)
amount:set {10, at = Layercake.seconds(0), duration = Layercake.seconds(2)}

Layercake.components.calendar_heatmap(scene, {
  start_date = '2024-01-01', end_date = '2024-12-31',
  week_start = 'monday', max = 12,
  items = {
    {date = '2024-02-29', value = amount},
    {date = '2024-03-01', value = 0},
  },
  selected_date = '2024-02-29',
  colors = {'#304457', '#365F59', '#79E3BE'},
})
```

Dates use `YYYY-MM-DD` in the Gregorian calendar, including leap-century rules,
without timezone or daylight-saving arithmetic. The inclusive date range and
`week_start = 'monday' | 'sunday'` are fixed. Every date gets a retained cell;
updates can add/remove data for any date within the range. Records must have
unique dates and nonnegative values. Missing data remains visually distinct from
an explicit zero. `selected_date` outlines a cell and displays its date/value.

`min`/`max` define the color scale; the default maximum follows the observed
values, with a minimum of one. `colors` accepts 2–8 `#RRGGBB` colors interpolated
along the scale. Each record's `color` can override that scale. `value_format`
formats the selected value. `day_labels` optionally supplies seven names ordered
from the chosen week start.

Defaults: `760 × 220`, start `2000-01-01`, end 364 days after start,
`gap = 3`, `cell_size` fitted to available bounds with a maximum of 22,
`missing_opacity = 0.45`. `missing_color` defaults to the theme background,
`selection_color` to its warning color. `show_months`, `show_weekdays`, and
`show_legend` default to true. Explicit cells must fit all five weekday rows.
Limits: 1–1096 days and at most one data record per day, years 0001–9999.

Animate numeric values inside records as above. To animate a whole dataset,
construct its records with `Layercake.state.derived` from numeric states;
date strings remain unchanged.

Parts: `days`, `by_date`, `months`, `weekdays`, `legend`, `less`, `more`, and
`selection`.
