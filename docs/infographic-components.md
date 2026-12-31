# Infographic charts

Four native retained chart builders are available under `Layercake.components` and `scene.add.charts`: `area_chart`, `streamgraph`, `parallel_coordinates`, and `polar_area_chart`.

Each accepts `{}` with useful authored defaults and returns `{root, parts, set_state}`. Native nodes are created once; valid patches and arbitrary seeks preserve handles and identities. `parts.content` clips all content to the declared bounds. Initial semantic validation precedes attachment, and rejected `set_state` patches preserve the previous source and geometry. State sampling depends only on composition time, including reverse and repeated frames.

Common construction options are `width=640`, `height=360`, `x=0`, `y=0`, `opacity`, `name`, `font_family=theme.font_family`, and `font_weight=600`. Width must be 240–100000px and height 180–100000px. Font weight is a fixed integer 1–1000; optional fixed `font_size` is an integer 8–64px. Labels otherwise request 10–14px and fit to their rectangles. Constructor placement and opacity accept states. Rebind wrapper transforms through `component.root:set(...)`; content patches do not rebind root placement.

Reactive common content fields are `progress=1` in `[0,1]` and `selected_id=nil`. Selection must name a declared item or series; others dim to 25% opacity. Arrays are dense, with unique nonempty string IDs. Record counts/order/IDs, axis identities, and sample counts stay fixed; labels, colors and valid values can change reactively. Numeric formatting measures the actual native font and available gutter. Decimal/scientific candidates retain nonzero values and distinguish small ranges; y-axis rounding error stays within 2% of one tick interval. Labels that cannot fit without losing numerical meaning reject clearly. Numerical domains must be finite and ordered, with a finite positive span.

## Sampled series

`area_chart` and `streamgraph` take `series={{id,label=id,color,values={...}},...}` with 0–16 series. Each has 0 or 2–128 numerical samples, and every declared series shares the same sample count. Samples connect by straight segments at uniform horizontal positions. Empty data stays empty; no measurements are invented.

The plot reserves 48px left, 24px right, 24px top, and 40px bottom. Reactive `x_min=0` and `x_max=max(1,sample_count-1)` describe the uniformly sampled horizontal domain.

| Builder | Domain and semantics |
| --- | --- |
| `area_chart` | Reactive `y_min=-100`, `y_max=100`; the domain must contain zero. Signed samples fill between their value and the **zero baseline**. `progress` scales each signed value from zero. Multiple series overlay with translucent fills and separate strokes. Out-of-domain samples reject rather than clamp. |
| `streamgraph` | Reactive positive `max=100` bounds the **total stacked magnitude at each sample**. Values are nonnegative; each complete stack is centered around the plot midline. Band thickness is proportional to value and progresses from zero. Ratios normalize before addition to avoid overflow for large finite magnitudes. All-zero bands have empty fills. The y-axis describes displacement from the stack midline in the same units. |

Both expose `series[i]` and `by_id[id]`, containing `area`, `line`, and `label`. Shared parts are `baseline`, `grid[1..5]`, `ticks[1..5]`, and `x_labels[1..2]`. Series legends hide when their individual cells are narrower than 48px. Default records are North `{20,35,60,45,70,50}` and South `{15,25,15,30,20,35}`; pass `series={}` for an empty plot.

```lua
local M=Layercake
local area=M.components.area_chart(scene, {
  y_min=-10,y_max=10,x_min=0,x_max=2,
  series={{id='signal',label='Signal',values={-8,0,10}}},
})
area:set_state{series={{id='signal',label='Signal',values={-4,5,8}}}}
local stream=M.components.streamgraph(scene, {
  max=100,series={{id='a',label='A',values={20,40,10}},{id='b',label='B',values={30,10,60}}},
})
```

## Parallel coordinates

`parallel_coordinates` accepts `axes={{id,label=id,min=0,max=100},...}` with 2–12 axes, and `items={{id,label=id,color,values={axis_id=value,...}},...}` with 0–64 lines. Every item supplies exactly the declared axis IDs; missing/unknown IDs and out-of-domain values reject. Each axis has its own reactive numerical domain and units. Axes and items retain their counts/order/IDs. Reactive label text and values update the retained nodes.

`progress` reveals the data layer horizontally through `parts.plot`. Native axis lines are allocated **before** that layer, so every intersection circle paints above the vertical axes. Endpoint captions use measured formatting and bind the fitted font size to their 50px native slots. This preserves their numerical origins and data coordinates.

Optional direct line labels use the following construction options:

| Option | Default | Meaning |
| --- | --- | --- |
| `show_labels` | `false` | Enable visible labels from each item's `label` (or ID). This is fixed because it reserves a right gutter. |
| `label_width` | `112` | Fixed width of each direct label, 64–256px. The last axis moves left to leave this gutter and a 16px leader gap. |

Labels use 20px rectangles with 4px separation. A deterministic ordering and bounded least-squares separation place them near their final-axis endpoints, including coincident endpoints. Leader paths connect each label back to its actual line. The chosen layout must satisfy `height >= 64 + 24 * line_count` and leave at least 48px between axes after reserving the label gutter. Insufficient height/width rejects before attachment with an actionable message. Ordinary three-to-eight-line charts fit the default bounds. Label text uses native fitting rather than overlapping adjacent labels. Direct labels fade with `progress`; line coordinates remain independently controlled by their values.

Parts are `axes[i]` and `axes_by_id[id]` with `line`, `label`, `minimum`, and `maximum`; and `items[i]` / `by_id[id]` with `line`, `points[axis_index]`, `label`, and `leader`. Direct label/leader handles exist in both modes and are hidden when `show_labels=false`. They remain editable native parts.

```lua
local chart=M.components.parallel_coordinates(scene, {
  show_labels=true,label_width=112,
  axes={{id='speed',label='Speed / %',min=0,max=100},{id='hours',label='Hours',min=10,max=20}},
  items={
    {id='alpha',label='Alpha',values={speed=50,hours=18}},
    {id='beta',label='Beta',values={speed=80,hours=15}},
  },
})
```

Default axes are Speed 0–100, Quality 0–10, Cost 0–1000, and Impact 0–100, with three authored alternatives. Custom axes require corresponding items or `items={}`.

## Polar area

`polar_area_chart` takes 1–16 `items={{id,label=id,value=0,color},...}` with reactive positive `max=100`. Values are finite, nonnegative, and at most `max`. Every item occupies an equal-angle sector with radius `radius * sqrt(value/max * progress)`. Thus a quarter value has half radius and a quarter of the filled area. Zero values create empty sector paths. Angles do not encode shares of a total.

Construction options are `radius=min(width,height)*.32` (8px to `min(width,height)/2-20`), `start_angle=-90` degrees, and **`gap_angle=0`**. Adjacent default sectors share exactly the same radial edge: no geometric gap is inserted. Positive gaps remain available up to 40% of one sector's angular width. These options stay fixed through patches.

Reference rings mark one-third, two-thirds and the full maximum area using square-root radii. Parts are `items[i]` / `by_id[id]` with `sector` and perimeter `label`, plus `rings[1..3]`. Defaults are Design 75, Build 45, Test 90 and Learn 60.

```lua
local polar=M.components.polar_area_chart(scene, {
  max=100,gap_angle=0,
  items={{id='a',label='A',value=25},{id='b',label='B',value=100}},
})
polar:set_state{items={{id='a',label='A',value=50},{id='b',label='B',value=80}}}
```
