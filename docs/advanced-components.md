# Flows, schedules, mathematical diagrams, distributions, and filmstrips

All seven builders live in `Layercake.components`, including themed instances
created with `Layercake.components.with_theme { ... }`. They return `{root, parts}`
and support `:set_state { ... }`. Animate numeric values, coordinates, arrays,
labels, and selections with `Layercake.state`. Sampling is deterministic at any
timeline position, including reverse seeks.

Declare dimensions, item IDs, and structural capacities at setup. Collections
can omit and restore declared IDs; new IDs require rebuilding. Venn sets, radar
axes and treemap parent/child relationships are fixed.
Filmstrip media sources and content callbacks are fixed. Use the component's
`root:motion { ... }` for entrances, exits, emphasis, or continuous motion.

```lua
local amount = Layercake.state(20)
amount:set {80, at=Layercake.seconds(.5), duration=Layercake.seconds(2)}
local chart = Layercake.components.treemap(scene, {
  items={{id="a", label="A", value=amount}, {id="b", label="B", value=40}},
})
chart.root:motion {
  style=Layercake.motion.entrance.fade {},
  at=0, duration=.4,
}
```

## Sankey diagram

```lua
Layercake.components.sankey(scene, {
  width=640, height=320, suffix="k",
  nodes={
    {id="budget", label="Budget"},
    {id="product", label="Product", color="#8EB6FF"},
    {id="growth", label="Growth", color="#FFD17D"},
  },
  links={
    {id="product-flow", from="budget", to="product", value=amount},
    {id="growth-flow", from="budget", to="growth", value=40},
  },
})
```

Links join existing, distinct nodes and must form a directed acyclic graph.
Columns are assigned from the graph; a node can specify a zero-based `column`.
Links must point toward a later column. Values must be non-negative. A node's
height uses the larger of its incoming and outgoing totals. An explicit node
`value` can reserve extra capacity, but cannot be smaller than its flows. All
columns share one scale, so ribbon widths and node heights represent the same
units. Zero-valued ribbons and nodes are hidden.

Customize `node_width=16`, `node_gap=18`, `padding=24`, `link_opacity=.45`,
`show_values`, `colors`, and per-node/per-link `color`. Labels sit beside nodes;
the usual number formatting options control values. Supports 64 nodes and 128
links. `parts` exposes `nodes`, `links`, `labels`, `values`, `by_id`, and
`links_by_id`. Each node entry in `by_id` contains `shape`, `label`, and `value`.

## Gantt chart

```lua
Layercake.components.gantt_chart(scene, {
  width=900, height=320, min=0, max=14, now=amount/10,
  axis_format={prefix="Day ", decimals=0},
  tasks={
    {id="design", label="Design", start=0, finish=4, progress=.75},
    {id="build", label="Build", start=4, duration=6, progress=.3,
     depends_on={"design"}},
    {id="launch", label="Launch", start=12, finish=12},
  },
})
```

Dates are numeric values in a shared scale; choose seconds, days, or other units.
Use `finish` (also accepts `end`) or `duration`. Finish cannot precede start.
`progress` is clamped to 0–1. Zero-duration tasks, or `milestone=true`, draw a
diamond. `depends_on` references task IDs and draws elbow connectors with
arrowheads; cyclic dependencies are rejected. `now` draws a moving vertical
marker. Omitted `min`/`max` follow the data extent, including zero.

Task order follows the supplied array. `row_height` defaults to the available
height divided by task count; `row_gap=12` separates bars. `scroll_offset` is in
rows, including fractional rows. Bars and connectors are clipped to the plot.
Customize `tick_count=6` (2–16), `axis_format`, `now_color`, `dependency_color`,
`grid_color`, `colors`, per-task `color`, and plot padding. Supports 64 tasks.
`parts.items`/`parts.by_id` expose each task's `track`, `progress`, `milestone`,
`dependency`, and `label`; also exposes `ticks`, `grid`, `dependencies`, and `now`.

## Treemap

```lua
Layercake.components.treemap(scene, {
  width=560, height=320, suffix=" GB", selected_id="video",
  items={
    {id="apps", label="Applications", children={
      {id="video", label="Video", value=amount},
      {id="design", label="Design", value=25},
    }},
    {id="assets", label="Assets", value=40},
  },
})
```

Leaf values must be non-negative; parent totals are computed from children.
IDs must be globally unique and stay under the same parent. A deterministic
balanced partition divides each parent's area among its children in proportion
to their values. Headers, padding, and gaps reserve display space. Set
`gap=0`, `padding=0`, and `header_height=0` for exact area proportions without
decoration. Zero-valued items are hidden; labels disappear when a tile is too
small to contain them.

Customize `gap=4`, `padding=4`, `header_height=22`, `show_values`, `selected_id`,
`selection_color`, `colors`, and per-item `color`. Supports 128 nodes across
12 levels. `parts.items` and `parts.by_id` expose `shape`, `label`, and `value`.

## Venn diagram

```lua
Layercake.components.venn_diagram(scene, {
  sets={{id="design",label="Design"},{id="code",label="Code"},
        {id="motion",label="Motion"}},
  highlight={"design","code","motion"},
  intersections={{id="shared",sets={"design","code","motion"},label="Shared"}},
})
```

Supports two or three fixed sets. Native ellipses draw the circles; highlights
and intersection regions use clipped 96-segment circle polygons. Set values
are optional labels; circle areas are schematic and do not encode those values.
An intersection includes every point shared by its listed sets, including
overlap with another set. Regions must reference distinct, declared set IDs.

Sets accept `label`, `value`, `color`, optional `x`/`y` centers, and `radius`.
`radius` can also be specified for the whole diagram. `highlight` accepts one,
two, or three set IDs. Declare up to four `intersections` with IDs, `sets`,
`label`, and `color`. Customize `set_opacity=.18`, `line_width=2`,
`intersection_opacity=.18`, `highlight_opacity=.3`, `highlight_color`, and
`colors`. `parts` exposes `sets`, `outlines`, `labels`, `intersections`,
`intersection_labels`, `highlight`, and set `by_id` entries.

## Radar chart

```lua
Layercake.components.radar_chart(scene, {
  max=100,
  axes={{id="speed",label="Speed"},{id="control",label="Control"},
        {id="ease",label="Ease"}},
  series={
    {id="a",label="Approach A",values={speed=amount,control=80,ease=65}},
    {id="b",label="Approach B",values={70,55,90},color="#8EB6FF"},
  },
})
```

Declare 3–16 fixed axes and up to 16 series. Values can be arrays in axis order
or maps keyed by string axis IDs. Numeric axis IDs use values in array order.
Each axis accepts its own `min` and `max`; otherwise
the chart's range defaults to 0–100. Values are normalized and clamped to that
axis's range. Missing values use its minimum. Series can be omitted/restored.

Customize `radius`, `rings=4` (up to 12), `line_width=2`, `fill_opacity=.15`,
`show_points`, `legend`, `selected_id`, `grid_color`, `axis_color`, `colors`, and
per-series `color`. The selected series uses a thicker outline. `parts` exposes
`grid`, `axes`, `axis_labels`, `fills`, `series`, `points`, `legend`, and series
`by_id` entries containing `polygon`, `fill`, `points`, and `legend`.

## Box plot

```lua
Layercake.components.box_plot(scene, {
  min=0, max=100, show_mean=true,
  items={
    {id="a",label="Service A",samples={10,14,18,22,25,29,35,82}},
    {id="b",label="Service B",min=8,q1=20,median=35,q3=54,max=75,
     outliers={91}},
  },
})
```

Supply raw `samples` (1–2,048 finite values per group) or an ordered five-number
summary: `min <= q1 <= median <= q3 <= max`. Raw samples use linearly interpolated
quartiles. Default `whiskers="tukey"` extends to the furthest sample within
1.5 IQR; samples outside it are outliers. `whiskers="minmax"` includes every
sample. Summary whiskers use the supplied `min`/`max`, plus optional `outliers`
and `mean`. Identical values and one-sample groups are supported.

Supports 32 groups. `outlier_capacity=16` is a fixed per-group pool; increase it
up to 256 for larger outlier sets. Exceeding capacity is an error. Omitted
`min`/`max` follow the full extent, including outliers. `orientation` is fixed
as `vertical` (default) or `horizontal`. Customize `box_width`, `show_mean`,
`mean_color`, `median_color`, `outlier_size=5`, `outlier_jitter=0`, `seed=0`,
`axis_format`, `grid`, `colors`, per-group `color`, and plot padding. Jitter is
deterministic and only affects position across the category axis.

`parts.items`/`parts.by_id` expose `box`, `whisker`, `median`, `mean`, `outliers`,
and `label`; also exposes `axes` and clipped `content`.

## Filmstrip

```lua
Layercake.components.filmstrip(scene, {
  width=900, height=180, frame_width=160, frame_height=130,
  src="footage.mp4", times={0,.5,1,1.5,2},
  playhead=amount/40, index=2, scroll_offset=.5,
})
Layercake.components.filmstrip(scene, {
  items={
    "photo.png",
    {id="detail",src="detail.png",caption="Detail"},
    {id="frame",src="footage.mp4",kind="video",time=1.25},
    {id="custom",content=function(slot,info)
      slot:rectangle{width=info.width,height=info.height,fill="#365F59"}
    end},
  },
})
```

Use mixed image strings and records in `items`, or a video `src` plus `times`.
Video timestamps are seconds and must be inside the source duration. Each
thumbnail has its own source clock; it stays frozen and creates no audio track.
Per-item `time` can be animated. Images, video sources, kinds, and content
callbacks are fixed; captions, timestamps, selection, and positions can change.

Each renderer can retain up to 256 MiB of decoded video frames and 256 MiB
of images. Once per second during rendering, each cache adapts to available
system memory divided by eight times the number of workers. Limits step down
by halves through 16 MiB, then retention stops until memory recovers. Fixed timestamps reuse their frames as the strip animates, and source
file edits invalidate cached pixels. Frames evicted from the cache decode again.

`index` selects the nearest whole item (one-based); `selected_id` selects by ID.
`scroll_offset` is in frames/items, allowing fractional positions. `playhead`
interpolates between frame centers using their timestamps, clamping at the
ends; this requires strictly increasing timestamps. Items without a timestamp
use their zero-based position as seconds. Content is clipped to the strip and
each rounded frame. Callbacks receive `{id,index,width,height}`.

Customize `frame_width=144`, `frame_height=height-38`, `gap=10`, `radius=6`,
`fit="cover"`, `fill`, `border_color`, `selection_color`, `playhead_color`,
`time_decimals=2`, and `show_timestamps`. Supports 128 frames.
`parts.items`/`parts.by_id` expose `root`, `mask`, `content`, optional `media`,
`border`, and `caption`; also exposes `content`, `playhead`, and `playhead_head`.
