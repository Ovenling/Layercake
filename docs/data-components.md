# Data components

Data components live in `Layercake.components` and in libraries returned by
`Layercake.components.with_theme`. They create ordinary native nodes and return
`{root, parts, set_state}`. Values can be plain numbers, `Layercake.state` cells,
derived values, nested arrays of reactive values, or a reactive array.
Declare scheduled state changes once; the components sample them at the requested
frame, including first-time late seeks and backward seeks.

```lua
local C = Layercake.components
local revenue = Layercake.state(0)
revenue:set {
  12500, at=Layercake.seconds(1), duration=Layercake.seconds(2),
}

C.number_display(scene, {
  value=revenue, prefix="$", decimals=2,
})
C.target_meter(scene, {
  y=100, value=revenue, min=0, max=15000, target=12000,
  show_label=true, number_format={prefix="$"},
})
```

Common options are `x`, `y`, `width`, `height`, `opacity`, and `name`. Position
and opacity support reactive values. Layout sizes and node topology are chosen
at construction. Use `component.root:motion {...}` for entrance, exit, emphasis,
or continuous motion. `component:set_state {value=...}` replaces the data source;
it can install another reactive binding. Formatting and data options are read
again for each sample. Node styling can also be changed through `parts`.

Number formatting supports `decimals`, `grouping`, `group_separator`,
`decimal_separator`, `prefix`, `suffix`, and `percent`, with the same semantics
as `Layercake.text.format_number`. Put these in `number_format` or directly in
the component options; `number_format` overrides direct options. A pure
`format=function(value) return ... end` callback overrides ordinary formatting.

## New builders

| Builder | Main options | Parts |
| --- | --- | --- |
| `number_display` | `value`, `style="count"|"rolling"`, `min_digits`, `font_size`, `digit_width`, `text_align`, formatting options | `value`, `digits`, `clip` (rolling only) |
| `target_meter` | `value`, `min`, `max`, `target`, `shape="bar"|"ring"|"gauge"`, `orientation`, `bands`, `thresholds`, `show_label` | `track`, `fill` (bar), `active` (radial), `target`, `bands`, `value` (label) |
| `proportion_bar` | `values`, `orientation`, `gap`, `radius`, `labels`, `label_mode="percent"|"value"|"name"`, `colors` | `segments`, `labels` |
| `leaderboard` | `items`, `ascending`, `max`, `row_height`, `reorder_duration`, `animate`, `bars`, `avatars` | `rows`, `by_id`, `clip` |
| `time_display` | `value`, `mode="elapsed"|"countdown"|"clock"`, `from`, `start`, `units`, `decimals`, `separator`, `leading_zeros`, `complete_text`, `complete_color` | `value` |
| `unit_grid` | `value`, `min`, `max`, `count`, `columns`, `rows`, `unit_size`, `gap`, `icon`, `src`, `content`, `color`, `inactive_color`, `inactive_opacity`, `fill_direction` | `units` |
| `heatmap` | `values`, `rows`, `columns`, `min`, `max`, `colors`, `thresholds`, `show_values`, `row_labels`, `column_labels`, `empty_color`, `gap`, `radius` | `cells`, `labels`, `row_labels`, `column_labels` |

### Number display

`count` displays the formatted current value. `rolling` uses clipped native text
slots, with continuous carries and a monospace font by default. Punctuation,
prefixes, and suffixes stay still. `min_digits` pads the integer part; `max_characters`
bounds rolling slots (default 32, maximum 128), including signs and separators.
Choose a width that accommodates the largest formatted value. Rolling numbers
use native `number_format`, rather than arbitrary `format` callbacks, and require
an absolute scaled value below 10^15 to retain reliable digit precision.

### Meters

A meter clamps its visual fill to `[min, max]` and displays the actual value.
`max` must exceed `min`. Defaults are 0–100 when a `value` is supplied.
Threshold colors use ordered `{at=..., color=...}` records. Background bands use
`{from=..., to=..., color=...}` records. `target` draws a contrasting goal marker.
Bar meters support horizontal or vertical orientation. Background bands are
clipped to the same rounded outline as the track. Radial meters use filled
ring sectors with round active ends.

```lua
C.target_meter(scene, {
  value=score, max=100, target=80, show_label=true,
  bands={
    {from=0, to=40, color="#5C3942"},
    {from=40, to=80, color="#726342"},
    {from=80, to=100, color="#305A4E"},
  },
  thresholds={{at=40, color="#FFD17D"}, {at=80, color="#79E3BE"}},
})
```

### Proportions and ranking

`proportion_bar.values` accepts numbers or `{id, value, label, color}` records.
Values must be non-negative. Segments normalize against the current total;
an all-zero total hides segments and labels. Narrow segments omit labels rather
than letting them overflow. Set `labels=false` to omit all labels.

`leaderboard.items` accepts `{id, label, value, color, avatar}` records. Declare
all identities in the initial sample; omit an item in later samples to hide it.
Use explicit IDs when item order changes. Ties sort by the string representation
of the ID. `ascending=true` puts lower values first. `avatars=true` shows an image
from `avatar` or an initial on a colored circle. `bars=false` hides row bars.

Ranks interpolate after score crossings over `reorder_duration` seconds
(default 0.4), then settle at exact row positions even when scores are close.
The component locates crossings by directly sampling the same state timeline;
it needs no playback history. `animate=false` or `reorder_duration=0` sorts
immediately. Keep custom derived values pure, including at fractional times.
Up to 64 declared rows are supported. Extremely fast repeated crossings inside
one transition window are sampled at eight search intervals.

### Time display

Supply a reactive `value` in seconds, or omit it to use scene time. With the
scene clock, `from` is the initial value and `start` is a delay in seconds.
Countdowns clamp to zero; `complete_text` and `complete_color` apply at zero.
Clocks wrap at 24 hours. Elapsed timers continue increasing.

`units` is an ordered array chosen from `days`, `hours`, `minutes`, `seconds`.
The first unit can overflow (e.g. 90 minutes); lower units use remainders.
Default units are minutes/seconds, or hours/minutes/seconds for clocks.
`decimals` is 0–3. `leading_zeros=false` removes padding from the first unit.
Prefixes, suffixes, separators, and decimal separators are customizable.

### Unit grid

`count` sets the number of displayed units (default 20, maximum 512).
`columns` defaults to 10; `rows` can determine count when count is omitted.
The default numeric range is 0–count. Fractional quantities partially clip the
next unit. The default shape is a person; existing vector `icon` names, an image
`src`, or `content=function(parent, info) ... end` replace it. The callback runs
once per active/inactive appearance, receiving `{size, color}`. Image appearances
use `inactive_opacity` (default 0.2). `fill_direction="vertical"` fills from the
top; the default fills from the left. Active and inactive appearances have
separate colors.

### Heatmap

`values` is a rectangular nested array. The declared row/column pool can be
larger than the data; missing cells use `empty_color`. Colors interpolate between
at least two `#RRGGBB` stops. Ordered `{at, color}` thresholds select discrete
colors instead. `show_values=true` formats cell values. Label arrays name rows
and columns. The pool supports at most 1024 cells.

## Existing builders with reactive data

- `progress_bar`, `progress_ring`, and `gauge` accept the meter options above.
  Existing `progress=...` continues to mean a normalized fraction; with no explicit
  value/range, the numeric range is 0–1. `progress_bar.parts.fill`, radial
  `parts.active`, and gauge `parts.value` remain available.
- `bar_chart`, `line_chart`, and `sparkline` accept reactive `values`, including
  negative values, and explicit `min`/`max`. Omitted scales include zero and the
  data extrema. Bars use a zero baseline. `show_values=true` reveals value labels;
  `show_points=false` hides line markers. `value_axis`, `axis_format`,
  `axis_font_size`, category `labels`, `padding`, and `style` customize presentation.
- `series={{id, label, color, values}, ...}` enables grouped bars or multiple
  lines. `legend=true` shows series labels. Individual values can be numbers or
  `{id, value, label, color, radius, opacity}` records. `parts.series` exposes each
  series; the original `parts.bars`/`parts.points` refer to the first series.
- `donut_chart` accepts reactive numbers or records with IDs, labels, and colors.
  It handles changing totals and zero values. `legend=true`, `legend_mode="value"`,
  `center`, and formatting customize labels. The default center displays the total.
- `comparison_bars` accepts reactive `items` records and configurable `min`/`max`
  (default 0–1), while preserving `parts.bars`.

Charts and segmented components create their node pool from the initial IDs.
Unknown IDs in later samples are rejected; omitted known IDs hide their geometry.
Use explicit IDs when reordering records. Plain numeric arrays use one-based
position identities. Series IDs also need to be declared initially. Heatmap
cells use row/column positions, with an optional larger declared pool.
