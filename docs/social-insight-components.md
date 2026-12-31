# Social insights and planning

These five native panels live in ordinary `scene.add`. Each returns `root`,
editable `parts`, a bound `add` namespace, and atomic `set_state`. Values can be
Layercake state bindings. Dimensions, fonts, collection IDs/order, and callbacks
are fixed; the documented content and selected state can change.
Collection patches replace the whole array; include unchanged record fields.

```lua
local retention = scene.add:video_retention {
  samples = {
    {id='start', time=0, value=100},
    {id='middle', time=30, value=70},
    {id='end', time=60, value=55},
  },
  playhead = Layercake.state.derived(function(ctx)
    return math.min(60, ctx.time * 10)
  end),
}
```

Common colors are `color`, `muted_color`, `accent`, `surface_color`,
`secondary_color`, `border_color`, `success_color`, and `error_color`.
Text is measured natively. Descriptive labels may shorten to fit; numeric
readouts remain exact or reject an insufficient canvas. Percentages display at
most two decimals. No panel fetches analytics or schedules actual posts.

## Post insights

`post_insights` defaults to 640×380. Set `title`, `period`, `caption`, and
`preview(group,w,h)` to embed arbitrary Layercake content once in a clipped
slot. `metrics` has one to four records `{id, label, value=0, previous=0}`.
Counts are integers through 10¹². Comparisons show signed percentage change;
a zero baseline shows “New”, or “0%” when both counts are zero. `reveal` is
0–1 and defaults to 1.

Parts: `background`, `title`, `period`, `caption`, `preview`, and
`metrics[id]` containing `root`, `background`, `label`, `value`, and `change`.

## Video retention

`video_retention` defaults to 640×360. `samples` has 2–64 records
`{id, time, value}`. Times are seconds, start at zero, strictly increase, and
end no later than 86400; retention values are percentages from 0 to 100.
`playhead` is seconds within the sample range. Its percentage is interpolated
between neighboring timestamps. `reveal` (0–1) reveals the plot from left to
right. The title is configurable.

Parts: `background`, `title`, `readout`, `plot_clip`, `reveal_clip`, `curve`,
`area`, `playhead`, `marker`, and three `ticks`. The plot leaves room for native
stroke antialiasing at its boundary, including 0% and 100% endpoints.

## Audience breakdown

`audience_breakdown` defaults to 640×380. Zero to eight `items` accept
`{id, label, value=0, color?}`. Values are integer counts through 10¹² each.
Set `title`, `unit` (default “people”), `selected` (ID or empty string), and
`reveal`. Zero totals produce zero percentages and an empty ring; an empty
collection also displays “No audience data”. Every row needs 28 pixels.

Parts: `background`, `title`, `total`, `caption`, `empty`, and `items[id]`
containing `arc`, `root`, `swatch`, `label`, `count`, and `percentage`.

## Engagement heatmap

`engagement_heatmap` defaults to 720×400. `hours` is a fixed, strictly increasing
array of 1–24 integer hours from 0 to 23; the default is `{0,4,8,12,16,20}`.
`values` contains seven Monday–Sunday rows, each with one integer count per
hour, from zero through 10⁹. The six-column default includes example data;
other hour layouts default to zeros.

`max_value` optionally fixes the color scale and must be at least the largest
count. Otherwise each state uses its own maximum. All-zero data stays at the
low-intensity color. `selected_day` is 1–7; `selected_hour` is a column index,
not a clock hour. Both update the exact readout. Set `title` and `reveal`.

Parts: `background`, `title`, `readout`, `legend`, and `cells[day][column]`.

## Posting schedule

`posting_schedule` defaults to 640×400. Set `title`, `timezone`, `selected`,
and `reveal`. Zero to six `items` accept
`{id, date, time, channel, title, status}`; date and time are authored display
strings. Status is `draft`, `queued`, or `published`. Each row needs 54 pixels.
An empty plan displays “Nothing scheduled yet”.

Parts: `background`, `title`, `timezone`, `empty`, optional `guide`, and
`items[id]` containing `root`, `background`, `dot`, `time`, `date`, `channel`,
`title`, and `status`.
