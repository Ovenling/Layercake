# Toolkit charts

These four retained native charts are available through `parent.add.charts` and themed `add:with_theme(theme).charts`. Each constructor takes an options table. Empty options construct a complete example. The charts use native paths, rectangles, ellipses, and text; their editable handles are exposed in `component.parts`.

All four default to **640 × 360** and accept dimensions from **320 × 240** to **4096 × 4096**. They clip to their declared bounds. Width, height, font family, font size, font weight, record IDs, record order, and array topology are fixed at construction. Values, text, colors, domains, and `progress` can be authored with `Layercake.state` or changed with `set_state`. Rejected construction attaches no root; rejected patches preserve the prior state and handles. A caller’s later edits to an original options table cannot change the stored topology.

Text must be valid UTF-8, at most 65,536 bytes per string. Labels fit to their slots down to 8 px and then truncate. Numeric readouts and axis ticks fit down to 8 px and reject a state that cannot display their complete formatted value. Numeric formatting uses up to two decimals, switching to three significant figures for magnitudes at least 10,000 or below 0.01. This affects text only; geometry uses the original values. Colors accept named SVG colors, `#RRGGBB` and `#AARRGGBB` strings.

`progress` defaults to `1` and must be finite in `[0, 1]`. It is an authored value rather than an implicit clock. Repeated or reverse time samples produce the same geometry and do not create or remove nodes. All data values and computed totals must be finite. Arrays must be dense; IDs must be unique, nonempty strings. New record counts or IDs require constructing a new component.

## `radial_bar_chart`

```lua
local chart = scene.add.charts:radial_bar_chart{
  title='Release readiness', min=0, max=100, sweep_angle=300,
  items={
    {id='design', label='Design', value=84, color='#83dfbf'},
    {id='build', label='Build', value=62, color='#82b9ff'},
  },
}
chart:set_state{items={
  {id='design', label='Design', value=92, color='#83dfbf'},
  {id='build', label='Build', value=78, color='#82b9ff'},
}}
```

`items` contains 1–6 records, ordered from the **outer ring inward**. Each has `id`, optional `label` and `color`, and `value` (default `0`). The default items are Design 82, Build 64, and Review 46. `min=0` and `max=100` define the common domain; every value must lie within it, and its span must be finite and positive. The exact sweep is `sweep_angle × (value-min)/(max-min) × progress`. Zero progress or a value at the minimum produces an empty path; full circles use two native arcs per boundary.

Additional fixed controls are `start_angle=-90` degrees in `[-360,360]`, `sweep_angle=270` in `[90,360]`, `inner_ratio=0.22` in `[0.1,0.6]`, and `ring_gap=3` pixels in `[0,12]`. A layout must leave more than one pixel of visible ring thickness. Dynamic options include `title`, `track_color`, and `selected_id`; selection dims the other bars and legend entries.

Parts: `title`, `domain`, `items`, `by_id`. Every item contains `track`, `bar`, `swatch`, `label`, and `value`. The domain legend states both endpoints.

## `stacked_area_chart`

```lua
scene.add.charts:stacked_area_chart{
  title='Revenue mix', max=100, x_min=1, x_max=4,
  x_label='Quarter', y_label='Revenue · $k',
  series={
    {id='product', label='Product', values={20,30,35,45}},
    {id='services', label='Services', values={10,18,24,32}},
  },
}
```

`series` has 1–6 records with `id`, optional `label`/`color`, and `values`. Every series has the same fixed count of 2–64 nonnegative, uniformly spaced samples. Series order is stack order, from the zero baseline upward. Each area’s lower edge exactly matches the preceding cumulative boundary. The boundaries join samples with straight segments; native pixel coverage antialiases their edges without changing the quantitative vertices. `progress` scales every cumulative height from zero, preserving the shared boundaries.

The vertical domain starts at **zero**. `max` defaults to the largest sample total, or `1` when all totals are zero, and must enclose every total. `x_min=0` and `x_max=sample_count-1` define the uniform horizontal mapping; their span must be positive and finite. Both domains are dynamic. `title`, `x_label='Sample'`, `y_label='Total'`, and `selected_id` are dynamic. All-zero data lies exactly on the baseline.

Parts: `title`, `x_label`, `y_label`, `axes`, `series`, `by_id`. Each series contains `area` and `legend={swatch,label}`. `axes` contains `baseline`, five horizontal `grid` paths, five `y_ticks`, and three `x_ticks`.

## `marimekko_chart`

```lua
scene.add.charts:marimekko_chart{
  segments={{id='desktop',label='Desktop'},{id='mobile',label='Mobile'}},
  columns={
    {id='north',label='North',values={30,10}},
    {id='south',label='South',values={20,40}},
  },
}
```

`segments` contains 1–6 fixed records with `id`, optional `label`, and optional `color`. `columns` contains 1–8 fixed records with `id`, optional `label`, and a dense `values` array containing one nonnegative number per segment. The default chart compares Desktop/Mobile/Tablet across North/South/West.

Column width is `column_total / overall_total × plot_width`. Within each column, segment height is `value / column_total × plot_height × progress`, stacked upward from zero. At `progress=1`, every rectangle’s area is **exactly `value / overall_total` of the plot area**. No gaps or rounded corners distort that relationship. A zero-total column has zero width and height; an all-zero matrix shows “No values.” Totals are always displayed completely. Even very narrow columns retain equal-width category-label slots, connected to their centers by leader paths.

`title` and `selected_id` are dynamic. Parts: `title`, `total`, `empty`, `columns`, `by_id`, `legends`. Each column contains `segments` (rectangles), segment `by_id`, `leader`, `label`, and `total`. The bottom legends describe the segments.

## `quadrant_chart`

```lua
scene.add.charts:quadrant_chart{
  x_min=0, x_max=10, y_min=0, y_max=10,
  split_x=4, split_y=6, x_label='Effort', y_label='Impact',
  points={{id='search',label='Search',x=2,y=8},
          {id='export',label='Export',x=7,y=4}},
}
```

The independently authored x/y domains default to `[0,100]`; both need finite positive spans. `split_x` and `split_y` default to their domain midpoints and must remain strictly inside the domains. `points` contains 0–32 fixed records with `id`, finite in-domain `x`/`y`, and optional `label`/`color`. Larger y values appear toward the top. Default point colors follow the point’s final region; custom colors override them. `progress` moves each point along a straight line from the split intersection to its authored coordinates.

`regions` contains exactly four fixed records ordered **upper-left, upper-right, lower-left, lower-right**. Each has `id`, optional `label`, and optional `color`. Defaults are Explore, Prioritize, Reconsider, and Maintain. Colored rectangles exactly cover their respective regions; the matching bottom legend names them. Reference lines and the complete “Split x / y” readout expose the authored split values independently of the numeric axis ticks.

`title`, `x_label='Effort'`, `y_label='Impact'`, `selected_id`, domain endpoints, splits, point positions, and region text/colors are dynamic. `radius=5` in `[2,10]` and `show_labels=true` are fixed. Labels are fitted and clamped inside the plot. Point centers may sit exactly on a domain endpoint; the surrounding marker can extend into the chart’s reserved axis margin.

Parts: `title`, `reference`, `x_label`, `y_label`, `axes`, `split_x`, `split_y`, `regions`, `regions_by_id`, `points`, and point `by_id`. Regions contain `shape` and `legend`; points contain `point` and `label`.
