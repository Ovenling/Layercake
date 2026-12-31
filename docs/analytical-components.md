# Workflow and analytical components

These three builders live in `Layercake.components`. Each creates ordinary native
nodes and returns `{root, parts}` with `:set_state { ... }`. Data and display
options can contain `Layercake.state` or derived values. Every frame is sampled
directly, including indicators; reverse seeking produces the
same result as forward playback.

Use `Layercake.components.with_theme { ... }` for shared colors and typography.
Common options are `x`, `y`, `width`, `height`, `opacity`, and `name`. Initial
width and height establish the fixed bounds. Labels fit their available space.
Properties managed by a builder should be changed through `:set_state`.

Declare all record IDs during construction. Updates can omit, restore, or reorder
declared records, but cannot introduce new IDs. Omitted records and their
connections disappear. An invalid `:set_state` patch leaves the preceding state
intact. Record IDs are strings or numbers, defaulting to the string form of their
array position; explicit IDs are recommended for changing data.

## Swimlane diagram

```lua
local flow = Layercake.components.swimlane_diagram(scene, {
  width = 800, height = 300,
  lanes = {{id = "person", label = "Person"}, {id = "api", label = "API"}},
  nodes = {
    {id = "send", lane = "person", column = 1, label = "Send", kind = "start"},
    {id = "check", lane = "api", column = 2, label = "Valid?", kind = "decision"},
    {id = "done", lane = "person", column = 3, label = "Done", kind = "end"},
  },
  edges = {
    {id = "request", from = "send", to = "check", label = "Submit", at = 0.4},
    {id = "result", from = "check", to = "done", label = "Yes", at = 1.2},
  },
  active_id = "check",
})
```

Lanes accept strings or records with `id`, `label`, optional `color` (lane fill),
and `header_fill`. Lane IDs and count are fixed; order and labels can change.
Nodes choose a lane and a one-based `column`, which defaults to their sequential
position within that lane. Set `columns` to reserve space beyond the last node.
Node kinds are `process` (default), `decision`, `start`, and `end`. Nodes accept
`detail`, `fill`, `color` (text), `stroke`, and optional body-local `x`/`y`.

Edges reference declared node IDs. `kind = "arrow"` is the default; `"line"`
omits the arrowhead. `route = "orthogonal"` is the default; `"straight"` draws
a direct connection. `via = {{x = ..., y = ...}, ...}` supplies explicit
body-local waypoints. Self-connections have an automatic outside loop. Arrows
meet node boundaries, and labels interrupt the visible line with a small panel.

Both nodes and edges accept `progress` from 0 to 1, and `at`/`duration` in
seconds. Nodes fade in; edges draw progressively, then their labels fade in.
`draw_duration` defaults to `0.35`, `label_fade_duration` to `0.12`.
`animate = false` makes timed records visible immediately; an explicitly
supplied `progress` still controls their visibility/drawing. `time` overrides
the local scene clock, and `time_offset` subtracts from it.

| Option | Default | Purpose |
|---|---|---|
| `width`, `height` | `800`, `360` | Bounds |
| `orientation` | `"horizontal"` | Horizontal or vertical flow; fixed at construction |
| `lane_header_size` | `128` / `54` for vertical | Lane header along the flow direction |
| `node_width`, `node_height` | At most `140`, `56` | Node size, adjusted to available slots |
| `font_size`, `lane_font_size`, `edge_font_size` | `14`, `14`, `12` | Typography |
| `label_background_color`, `label_background_radius` | Transparent, `0` px | Edge-label background and corner rounding; radius must be finite and nonnegative |
| `radius`, `arrow_size`, `line_width` | `8`, `7`, `2` | Process corners and connectors |
| `active_id`, `active_lane` | None | Highlight a node or lane header |
| `selection_color` | Theme warning | Active node border |
| `lane_fill`, `alternate_lane_fill` | Theme surfaces | Alternating lane backgrounds |

Limits: 16 lanes, 128 nodes, 256 edges, 64 columns, 32 waypoints per edge.
Nodes must fit their slots. `parts` exposes `content`, `lanes`, `lanes_by_id`,
`nodes`, `by_id`, `edges`, and `edges_by_id`. Lane parts are `background`,
`header`, `label`; node parts are `shape`, `label`; edge parts are `line`,
`arrow`, `label`. Connector labels cut actual gaps in all intersecting
shafts; their backgrounds remain transparent. Drawing progress is applied to
the original path before cutting the gaps, so label length does not change
the animation timing.

## Sunburst chart

```lua
local web = Layercake.state(30)
web:set {50, at = Layercake.seconds(0), duration = Layercake.seconds(2)}

Layercake.components.sunburst_chart(scene, {
  width = 440, height = 440, selected_id = "product",
  items = {
    {id = "product", label = "Product", children = {
      {id = "web", label = "Web", value = web},
      {id = "mobile", label = "Mobile", value = 20},
    }},
    {id = "platform", label = "Platform", value = 40},
  },
})
```

Items have `id`, `label`, nonnegative `value`, optional `color`, and nested
`children`. A parent without an explicit value sums its children. An explicit
parent value must be at least that sum; the remainder is unused angular space
in the child ring. IDs are globally unique and each node's parent and
branch/leaf kind are fixed. Ring positions retain the initial maximum depth
when items are omitted. Zero-valued sectors disappear; a single item can form
a complete ring. Colors are inherited from the parent unless overridden.

`selected_id` emphasizes that node and its descendants, dims other sectors,
and shows the selected label/value in the center. Otherwise the center shows
the total. Selection can reference a declared but currently omitted node.
Labels disappear when their sector cannot accommodate readable text.

| Option | Default | Purpose |
|---|---|---|
| `width`, `height` | `420`, `420` | Bounds |
| `radius`, `inner_radius` | Half the shorter side minus `16`, `0.28 * radius` | Circle and center hole |
| `center_x`, `center_y`, `start_angle` | Midpoint, `-90` degrees | Position and starting angle |
| `ring_gap`, `angle_gap` | `2` pixels, `1` degree | Sector separation |
| `show_labels`, `show_values`, `show_center` | `true`, `false`, `true` | Text visibility |
| `font_size`, `value_font_size`, `max_label_width` | `12`, `26`, `104` | Label sizing |
| `min_label_angle` | `15` degrees | Minimum labeled sector |
| `center_label` | `"Total"` | Unselected center title |
| `dim_opacity`, `selection_color`, `label_color` | `0.3`, theme warning, automatic | Selection and text colors; dimmed sectors use theme foreground text, others theme background |
| `colors`, number-format options | Theme palette | Color and displayed values |

The circle must fit its bounds. The center text is hidden for a hole smaller
than 24 pixels. Limits: 256 nodes, nine rings. `parts` exposes `content`,
`items`, `by_id`, `center_title`, and `center_value`; each item has `shape` and
`label`.

## Candlestick chart

```lua
Layercake.components.candlestick_chart(scene, {
  width = 720, height = 380, show_volume = true,
  items = {
    {id = "a", label = "09:00", open = 100, high = 108, low = 98, close = 105, volume = 40},
    {id = "b", label = "10:00", open = 105, high = 107, low = 99, close = 101, volume = 55},
    {id = "c", label = "11:00", open = 101, high = 110, low = 100, close = 108, volume = 65},
  },
  indicators = {
    {id = "average", label = "SMA / 2", kind = "sma", period = 2},
    {id = "trend", label = "EMA / 3", kind = "ema", period = 3},
    {id = "target", kind = "line", values = {104, false, 109}},
  },
})
```

Use `items` or its alias `candles`. Each candle requires finite `open`, `high`,
`low`, `close`, with low/high enclosing both open and close. Optional `volume`
is nonnegative. Rising candles use theme success; falling candles use theme
error. Equal open/close values retain a one-pixel body. `color` overrides a
candle's direction color. `hollow = true` makes rising bodies transparent.

`x_mode = "ordinal"` spaces candles evenly, with `visible_count` slots and a
possibly fractional `scroll_offset`. `x_mode = "time"` requires a finite,
strictly increasing `time` on each candle and spaces them proportionally.
`time_min`/`time_max` override that domain. `time_format(value)` formats numeric
time ticks; otherwise `time_axis_format` uses number-format options. Automatic
body widths shrink for closely spaced times.

Indicators are declared records with `id`, `label`, `color`, `line_width`, and:

| Kind | Parameters and behavior |
|---|---|
| `"sma"` (default) | Positive integer `period` (default `5`); no values until a full window exists |
| `"ema"` | Same period; alpha is `2 / (period + 1)`, initialized from the first source value |
| `"line"` | `values` matching the current candle count, using `false` for gaps; or `{id = candleID, value = number}` records with omitted IDs as gaps |

Computed indicators accept `source = "open" | "high" | "low" | "close"`
(default close). They use the full current authored candle list, including
candles outside the viewport. Explicit indicator records may reference declared
but omitted candles. Missing points split the native path. Auto-ranging includes
visible OHLC values and indicators; `min`/`max` override it. A selected candle
gets an outlined body; `show_readout` displays its OHLC values (or the last
candle if no selection was supplied).

| Option | Default | Purpose |
|---|---|---|
| `width`, `height` | `640`, `360` | Bounds |
| `visible_count`, `scroll_offset` | At most `60`, `0` | Ordinal viewport |
| `body_width`, `min_body_height` | At most `18`, `1` | Candle bodies |
| `up_color`, `down_color`, `selection_color` | Theme success/error/warning | Colors |
| `show_volume`, `volume_height`, `volume_gap` | `false`, at most `60`, `12` | Lower volume panel |
| `volume_max` | Maximum visible volume | Volume normalization |
| `show_readout`, `show_legend` | `false`, `false` | OHLC row and indicator labels |
| `axis_format`, `value_format` | Two decimal places | Price labels and readout |
| `tick_count`, `grid`, `range_padding` | `5`, `true`, `0.05` | Axes and auto-range |
| `padding_left/right/top/bottom` | `54` / `20` / `24` / `40` | Plot margins |

Limits: 256 candles, 16 indicators, periods up to 256, 2–9 ticks. `tick_count`
is fixed. `parts` exposes `content`, `volume_content`, `items`, `by_id`,
`indicators`, `indicators_by_id`, `axes`, `x_ticks`, and `readout`. Candle parts
are `wick`, `body`, `volume`; indicator parts are `line`, `label`.
