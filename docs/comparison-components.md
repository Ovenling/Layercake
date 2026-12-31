# Comparison charts

These constructors are available through `Layercake.components`, a themed copy from `with_theme`, or the native sugar API (`scene.add.charts:lollipop_chart{...}`). They use retained native paths, ellipses, rectangles and text, and work with both rendering backends.

All five return `{root, parts}` plus `component:set_state{...}`. Data, labels, colors, selection and the documented presentation fields accept `Layercake.state` values and derived values. Updates are sampled from local composition time, including arbitrary reverse seeks. `set_state` merges top-level fields and validates the complete candidate before accepting it. Invalid candidates leave the prior state and node handles intact. Replacing a data array replaces that entire array.

Common fields are `x=0`, `y=0`, `width=560`, `height=320`, `opacity`, `name`, and `font_family` (theme default). Width and height must be finite, at least 160 × 100, and are fixed after construction. Every component clips its content to its declared bounds. Labels shrink to fit a single line. Chart font sizes follow available bounds. Numeric displays accept the standard `decimals`, `prefix`, `suffix`, `percent`, `number_format`, and `format` options.

Record IDs are unique finite numbers or strings, defaulting to the string form of the array index. Initial data declares the permitted IDs. Patches may reorder or omit those records, but cannot introduce IDs. Omitted records disappear without changing native node topology. Arrays must be dense. All numeric values and domains must be finite. Charts allow at most 64 items or series. `parts.content` is the root clip in every component.

## Lollipop chart

```lua
local chart = Layercake.components.lollipop_chart(scene, {
  width=520, height=280, min=-20, max=40,
  items={{id='a',label='Alpha',value=-12}, {id='b',label='Beta',value=30}},
})
chart:set_state{items={{id='a',label='Alpha',value=16},{id='b',label='Beta',value=25}}}
```

`items={}` contains `{id,label,value,color}` records; `value` is required. A horizontal stem runs from the zero baseline to the endpoint. Signed and zero values are supported. `min`/`max` default to the data extent including zero (an all-zero chart uses 0–1). Explicit bounds clamp drawn positions. `show_values=true`, optional `color`, `colors` (nonempty palette), and `selected_id` are reactive. Selection dims the other records. Five numeric axis ticks are always retained.

`parts.items[i]` and `parts.by_id[id]` expose `{stem,dot,label,value}`. `parts.baseline` and `parts.ticks` expose the axis.

## Dumbbell chart

```lua
local chart = Layercake.components.dumbbell_chart(scene, {
  items={{id='a',label='Completion',from=25,to=80}}, min=0,max=100,
})
```

`items={}` contains `{id,label,from,to,color,from_color,to_color}`; both endpoints are required and may be signed or equal. A connector joins two distinct endpoint dots. It uses the same domain, palette, `show_values=true` and `selected_id` rules as lollipop. Global `from_color` defaults to the theme muted color; `to_color` defaults to the record or palette color. Record endpoint colors override global colors. The readout displays `from → to`.

`parts.items[i]` / `parts.by_id[id]` contain `{connector,from_dot,to_dot,label,value}`; `parts.baseline` and `parts.ticks` expose the axis.

## Slope chart

```lua
local chart = Layercake.components.slope_chart(scene, {
  start_label='2025',end_label='2026',min=-10,max=100,
  items={{id='north',label='North',start=20,finish=82}},
})
```

`items={}` contains `{id,label,start,finish,color}`; both values are required. The two columns share one vertical domain and connect each record's endpoints. Signed and zero values are supported. Domain defaults, clamping, `colors`, `selected_id` and `show_values=true` follow lollipop. `start_label='Before'` and `end_label='After'` are reactive. Endpoint labels sit outside the columns and fit their allotted bounds. Use a small number of separated records for readable endpoint labels; overlapping values intentionally share their actual positions.

`parts.items[i]` / `parts.by_id[id]` contain `{line,start_dot,end_dot,start_label,end_label}`. Component-level `parts.start_label` and `parts.end_label` are the column headings.

## Population pyramid

```lua
local chart = Layercake.components.population_pyramid(scene, {
  left_label='Returning',right_label='New',max=100,
  items={{id='young',label='18–34',left=65,right=82}},
})
```

`items={}` contains `{id,label,left,right,left_color,right_color}` with required nonnegative magnitudes. Zero produces a zero-width bar. Left bars extend leftwards, right bars extend rightwards, and labels occupy the center band. `max` defaults to the largest magnitude, or 1 for empty/all-zero input; it must be positive. Values beyond `max` are clipped to the bar extent. Global `left_color`/`right_color` default to theme info/accent; per-record side colors override them. `left_label='Left'`, `right_label='Right'`, `show_values=true`, and `selected_id` are reactive. Numeric labels are hidden when row height is too small; category labels are hidden below 12 pixels.

`parts.items[i]` / `parts.by_id[id]` contain `{left,right,label,left_value,right_value}`. `parts.left_label` / `parts.right_label` are the side headings.

## Bump chart

```lua
local chart = Layercake.components.bump_chart(scene, {
  columns={'Round 1','Round 2','Final'},max_rank=3,
  series={{id='mint',label='Mint',values={3,2,1}},
          {id='blue',label='Blue',values={1,1,2}}},
})
```

`columns={'Start','End'}` is a dense array with 2–24 labels; its length is fixed. `series={}` contains `{id,label,values,color}`. Each values array has exactly one finite rank per column. `max_rank` defaults to the number of initially declared series, with a minimum of 1; it must be at least 1. Ranks must fall in `[1,max_rank]`. Fractional ranks are supported for smooth transitions; rank 1 appears at the top. Ties and crossings are preserved. `colors` and `selected_id` are reactive. Series endpoint labels shrink to fit the right margin.

`parts.series[i]` / `parts.by_id[id]` contain `{line,points,label}`. `parts.columns` holds heading text nodes, and `parts.ranks` holds the initially declared rank labels.
