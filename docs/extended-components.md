# Charts, media, audio, measurements, formulas, and live tables

These builders belong to `Layercake.components` and are also available from
`Layercake.components.with_theme { ... }`. Each returns `{root, parts}` and
supports `:set_state { ... }`. Numeric values, cells, coordinates, arrays, and
selection properties accept `Layercake.state` values. Geometry is sampled
from the timeline, so direct, reverse, and repeated seeks produce the same result.

Dimensions and structure are declared when the component is built. Declare every
item ID up front; items can subsequently be omitted and restored, but unknown IDs
are rejected. Column definitions, histogram boundaries, carousel content, audio
mode/count/analysis, and formula tree structure are fixed. Use explicit IDs when
changing the order of items. Without an ID, the original array index is its identity.

## Waterfall chart

```lua
local change = Layercake.state(0)
change:set {58, at=Layercake.seconds(.4), duration=Layercake.seconds(2)}
local chart = Layercake.components.waterfall_chart(scene, {
  width=600, height=300, min=0, max=160, suffix="k",
  items={
    {id="opening", label="Opening", kind="total", value=70},
    {id="new", label="New sales", value=change},
    {id="churn", label="Churn", value=-18},
    {id="closing", label="Closing", kind="subtotal"},
  },
})
```

The default `kind="delta"` adds a signed value to the running total. `subtotal`
and `total` draw from zero to the current total; an explicit `value` sets that
running total. `start_value` defaults to zero. An omitted `min`/`max` uses the
current data extent; use explicit limits to keep an animated chart's scale fixed.
Customize `positive_color`, `negative_color`, `total_color`, `connector_color`,
per-item `color`, `gap`, `show_values`, `grid`, `axis_decimals`, and the usual
number formatting properties (`decimals`, `suffix`, `number_format`, `format`).
`parts` exposes `bars`, `connectors`, `labels`, `values`, and `axes`.

## Funnel chart

```lua
Layercake.components.funnel_chart(scene, {
  width=420, height=320, label_color="#101923",
  items={
    {id="visit", label="Visit", value=1000},
    {id="trial", label="Trial", value=400},
    {id="paid", label="Paid", value=120},
  },
})
```

Counts must be non-negative. Stage widths share the largest count (or explicit
`max`). Each trapezoid tapers into the next stage. Percentages compare with the
first stage; drop-off labels compare adjacent stages. Zero counts are supported.
`values` is an alias for `items` and accepts numbers. Customize `colors`, per-stage
`color`, `label_color`, `gap`, `show_percent`, `show_dropoff`, and number formatting.
`parts` exposes `stages`, `labels`, `values`, and `dropoffs`.

## Scatter and bubble plots

```lua
Layercake.components.scatter_plot(scene, {
  width=520, height=300, x_min=0, x_max=100, y_min=0, y_max=100,
  bubble=true, value_max=100, size_range={10, 50},
  trail_duration=1.2, trail_samples=18,
  points={{id="atlas", label="Atlas", x=x, y=y, value=volume, color="#79e3be"}},
})
```

Coordinates, labels, values, and colors are reactive. `size` on a point overrides
its diameter in pixels. With `bubble=true`, `value` maps through a square root to
`size_range` (default `{8,40}`); `value_max` defaults to 100. With bubbles disabled,
the minimum size is the fixed dot diameter. Trails sample the preceding timeline
window analytically. Set `trail_duration=0` to disable them. Customize `trail_width`,
`show_labels`, `colors`, `grid`, and `axis_decimals`. Plot content is clipped at the
axes. `parts` exposes `points`, `labels`, `trails`, `axes`, and `x_ticks`.

## Histogram

```lua
Layercake.components.histogram(scene, {
  samples=response_times, bins={0,20,40,60,80,100}, max_count=20,
  highlight={from=60, to=100}, highlight_color="#ffd17d",
})
```

`bins` accepts a bin count (1–64; default 8) or strictly increasing boundaries.
For a count, boundaries use the initial sample extent or explicit `min`/`max` and
remain fixed. Bins are left-inclusive and right-exclusive, except that the last
bin includes its upper boundary. Samples outside the boundaries are ignored.
Each sample can be a number or `{value=..., weight=...}` with a non-negative weight.

`density=true` divides frequency by included weight and bin width, so bin areas
sum to one. `max_count` fixes the vertical scale; otherwise it follows the largest
frequency/density. `highlight` selects bins that overlap a range. Customize `color`,
`gap`, `show_values`, `decimals`, `bin_decimals`, and `axis_decimals`.
`parts` exposes `bars`, `labels`, `values`, `axes`, and `boundaries`.

## Media carousel and card deck

```lua
Layercake.components.media_carousel(scene, {
  width=1100, height=360, card_width=350, card_height=280,
  index=current_index, visible_items=3, spacing=375, depth=.12,
  items={
    "first.png",
    {id="second", src="second.png", caption="A second view"},
    {id="custom", caption="Native card", content=function(slot, info)
      slot:rectangle {width=info.width, height=info.height, fill="#243748"}
      slot:text {text="Hello", x=24, y=24, width=280, height=50}
    end},
  },
})
```

`index` is continuous and one-based; animate it to move between cards. `style` is
`"carousel"` or `"deck"`; `orientation` is `"horizontal"` or `"vertical"`. `spacing`
is the distance between centers. `depth` reduces scale with distance from the
active card; `rotation_step` rotates neighboring cards. `visible_items` bounds
visibility with a fade at the edges; `wrap=true` wraps card distances. `show_captions`
can be disabled. Cards are rounded and the overall component is clipped.

Items accept plain image paths, `{src, caption, id, kind="image"|"video", fit}`, or
custom `content` callbacks. `fit` defaults to `"cover"`. Content is created once;
index, ordering among declared IDs, and captions can change. Overlapping cards use
native z ordering. Declare remote sources as composition assets as usual.
`parts` exposes `items`, `by_id`, and `captions`; each item contains `root`, `mask`,
`content`, `caption`, and, when applicable, `media`.

## Audio visualizer

```lua
Layercake.components.audio_visualizer(scene, {
  mode="spectrum", count=3, analysis="track.analysis.json",
  bands={"low","mid","high"}, smoothing=.06,
})

Layercake.components.audio_visualizer(scene, {
  mode="waveform", count=160, analysis="track.analysis.json",
  window=3, channel="rms", color="#79e3be",
})
```

Generate analysis with the existing native tool:

```sh
layercake-analyze-audio track.wav --output track.analysis.json --fps 60
```

`analysis` is a local JSON path or its loaded table. Analysis is sampled at scene
seconds, or reactive `source_time`; `offset` shifts its default start. Outside the
source duration, values are zero. Available bands are `low`, `mid`, `high`, `rms`,
and `peak`. Native analysis contains **three frequency bands**, not a full FFT.
Its waveform mode draws the RMS/peak **envelope**, not signed PCM samples.

For arbitrary frequency bins, use `values={...}` containing numbers or
`{frequency=...,value=...}` records and supply a fixed `count`. `min_frequency` and
`max_frequency` filter those records. For a signed waveform, provide signed numeric
`values` with `mode="waveform"`. Values accept reactive state; absent slots are zero.

`smoothing` averages a preceding window in seconds without playback history.
`max` (default 1) and `gain` control amplitude. `window` controls an analyzed
waveform's visible seconds; `channel` is `rms` or `peak`. Customize `color`, `colors`,
`gap`, `radius`, `labels`, `show_labels`, and `line_width`. The visualizer does not
play audio; add the source to the composition's `audio` separately.
`parts` exposes `bars`, `labels`, `wave`, `envelope`, and `baseline`.

## Measurement overlay

```lua
Layercake.components.measurement_overlay(scene, {
  from={120,100}, to={120+card_width,100}, offset=-24,
  units="px", decimals=0,
})
Layercake.components.measurement_overlay(scene, {
  kind="ruler", from={120,320}, to={560,320}, offset=0,
  tick_count=23, major_every=5, min=0, max=440,
})
Layercake.components.measurement_overlay(scene, {
  kind="angle", vertex={100,100}, from={200,100}, to={100,200}, radius=40,
})
```

Points accept `{x,y}` or `{x=...,y=...}`, including reactive coordinates. The default
`kind="dimension"` measures endpoint distance, multiplied by `scale` (default 1).
`offset` moves the dimension along its left-hand normal. `extension_lines=false`
and `arrows=false` disable those decorations. Zero-length dimensions hide arrows.
Extension guides start 4 px from each measured endpoint toward the dimension and
continue 6 px past the arrow line, following the sign of `offset`.
`units` defaults to `"px"`; `label` overrides the generated label. Use `decimals`
and `number_format` for precision and formatting.

Dimension labels are centered on the arrow line. The shaft breaks around the
measured text bounds with `label_padding=8` pixels of clearance. The gap follows
changing values, font settings, and horizontal, vertical, or diagonal dimensions.
Long labels hide the shaft if they occupy its whole length; an empty label keeps
the shaft continuous. `font_family` and `font_weight` control label typography.
`label_background_color` defaults to transparent; `label_background_radius`
defaults to 0 px and must be finite and nonnegative. These options style value
and ruler labels and support reactive values and `set_state`. Dimension shafts
retain real gaps when backgrounds are requested.

`kind="ruler"` uses fixed `tick_count` and `major_every`, plus `min`/`max` labels.
`kind="angle"` measures the smaller angle between rays; `reflex=true` uses the
counterclockwise sweep in screen coordinates, which can exceed 180°. Angles use
degrees (`units="°"` by default). Geometry is exact vector geometry. Customize
`color`, `label_color`, `stroke_width`, `arrow_size`, and `font_size`.
`parts` exposes `shaft`, `extensions`, `arrows`, `value`, `ticks`, and `labels`.

## Formula block

Use `latex` for mathematical typesetting:

```lua
Layercake.components.formula_block(scene, {
  width = 520, height = 160, font_size = 36,
  alignment = 'center', fit = true,
  latex = [[v = \frac{d}{t} + x_i^2 + \sqrt{y}]],
})
```

The bundled RaTeX engine handles fractions, scripts, roots, scalable
delimiters, matrices, sums, integrals, standard operators, colors, and
cancellation notation. It typesets offline and caches native vector outlines.
No browser or TeX installation is needed. `display = true` is the default;
`display = false` uses inline math sizing for limits and scripts. Math glyphs
use bundled TeX fonts; the surrounding component labels use the theme font.

For custom components, `Layercake.text.latex(source, options)` returns `width`,
`height`, `baseline`, native path/color layers in `paths`, and tagged bounds in
`by_id`. Options are `font_size` (default 30), `display` (default true), and
`textcolors`, an optional ID-to-color map. A `false` color restores authored
paint under a differently colored parent tag. Recoloring reuses cached outlines.

`latex`, `font_size`, `display`, alignment, fitting, colors, and term selections
can be reactive or updated with `:set_state`. Changing the string can change
the equation structure. Lua long strings `[[...]]` preserve LaTeX backslashes.
Use `[=[...]=]` if the expression contains `]]`.

For term controls, wrap a subexpression in `\id{name}{math}` (also accepted
as `\cssId`):

```lua
Layercake.components.formula_block(scene, {
  latex = [[x + \id{plus}{3} - \id{minus}{3} = 9 - 3]],
  highlight = 'plus', cancel = {'plus', 'minus'},
  cancel_progress = progress,
})
```

IDs start with a letter and contain up to 64 letters, digits, underscores,
periods, colons, or hyphens. Declare every ID in the initial expression; later
expressions may omit declared IDs. Highlights and cancellation strokes follow
the tagged expression's visible bounds, including tags within fractions.
`parts` exposes `content`, `paths`, `terms`, and `by_id`; named term handles
contain `root`, `highlight`, and `cancellation`. `color` sets the default math
color; authored `\textcolor` and `\color` take precedence for their terms.
An active highlight's `text_color` overrides those authored colors. The nearest
styled tag wins for nested terms, while LaTeX background colors stay intact.

### Highlight styles

Both LaTeX and descriptor formulas support shared and per-term styles:

```lua
highlight = {'x', 'y'},
highlight_style = '#ff0000',
```

A color string is shorthand for `text_color`, both in `highlight` entries and
in `highlight_style`. Use an explicit `{background_color = '#ff0000'}` for a
background override; `{background_color = false}` disables the fill. String
colors leave inherited background settings intact. An ID-to-style map gives
each selected term its own overrides. An empty style table uses the shared style.
Omit a term to deselect it.

```lua
highlight = {x = '#ff0000', y = '#00ff00', z = {}},
highlight_style = '#0000ff',
```

```lua
highlight = {
  x = {text_color = '#ff0000', background_color = '#ffffff'},
  y = {},
},
highlight_style = {
  text_color = '#ffffff', background_color = '#000000',
  opacity = 1, padding_x = 8, padding_y = 5, radius = 6,
  border_color = '#405868', border_width = 1,
},
```

Per-term fields override the shared style; omitted fields inherit it. IDs omitted
from `highlight` remain unselected. Lists and maps can be mixed, for example
`highlight = {'z', x = '#ff0000', y = '#00ff00'}`. Keyed entries take precedence
over list entries for the same ID. A single ID also selects a term.

| Style field | Default | Meaning |
|---|---|---|
| `text_color` | unchanged | Math glyph/rule color; `false` restores authored/default paint |
| `background_color` | theme warning | Background color; `false` makes the fill transparent |
| `opacity` | `0.18` | Background and border opacity from 0 to 1; text remains opaque |
| `padding_x`, `padding_y` | `4`, `3` | Padding around the term in formula coordinates |
| `radius` | `4` | Background corner radius |
| `border_color` | `false` | Optional border color |
| `border_width` | `1` | Border thickness when a border color is set |

Colors accept hexadecimal values and native color names. Numeric dimensions are
nonnegative and at most 16384; padding, radius, and border thickness scale with
formula fitting. `highlight`, `highlight_style`, and their nested fields can be
reactive or changed with `:set_state`. Invalid styles preserve the previous state.
Set `highlight_style.background_color` to override the theme warning color.
Descriptor group/fraction text colors apply to their children and rules; a nearer
named child's text color overrides its parent's.

Each expression supports 16384 UTF-8 bytes, 64 named terms, 32 distinct colors,
and 4096 vector primitives. Undefined commands, invalid formulas, unsupported
glyphs, and invalid state updates report errors. RaTeX accepts math expressions,
including AMS environments, colors, cancellation and local commands. Its
command set and the spacing of KaTeX fonts can differ from older releases.
External TeX packages cannot be installed into the renderer.
Authored macros are local to an expression. Use reactive `latex` to substitute
values; the `substitutions` map belongs to descriptor formulas.

Existing descriptor formulas remain available. Choose `latex` or `terms` for
each formula; the formula's input mode is fixed:

```lua
Layercake.components.formula_block(scene, {
  width=520, height=160, font_size=36, alignment="center",
  terms={
    "v =",
    {type="fraction", numerator={{id="distance", text="d"}}, denominator="t"},
    "+", {type="script", base="x", sup="2", sub="i"},
    "+", {type="root", value="y"},
  },
  substitutions={distance=distance}, highlight="distance",
})
```

`cancel` accepts a single term ID, an array of IDs, or an ID-to-boolean map,
drawing a diagonal stroke over each selected term. Animate `cancel_progress` from zero to one to draw those
strokes; `cancellation_color` overrides the theme error color. `fit = true`
uniformly scales a formula down to fit its width and height. For timed rows,
step notes, and automatic equation fitting, use
[`math_derivation`](explainer-components.md#math-derivation).

Terms are strings, numbers, or descriptors:

| Type | Fields |
|---|---|
| `text` (default) | `text` or `value`, optional `id`, `color`, number formatting |
| `fraction` | `numerator`, `denominator` (one term or a sequence), optional `fraction_gap` |
| `script` | `base`, optional `sup` and `sub` (one term or a sequence) |
| `root` | `value` (one term or a sequence) |
| `group` | `terms`, optional `left` and `right` delimiters |

Every descriptor can have a unique `id`. `substitutions` replaces declared text
terms by ID with strings or numbers, including reactive values. `highlight` accepts
the selectors and styles described above. Layout uses native font shaping,
baseline alignment, fraction rules, and radical paths. Formula structure stays
fixed while substitutions and highlights change. `alignment` is `left`, `center`,
or `right`; customize `gap`, `font_family`, `font_weight`, `color`, and
`highlight_style`. Descriptor formulas use native text and shape nodes.
Fractions place the divider relative to the visible glyph bounds on both sides.
`fraction_gap` controls that spacing in pixels, on the formula or an individual
fraction descriptor; it defaults to the larger of 2 pixels and 10% of the
fraction's font size.
`parts` exposes `content`, `terms`, and `by_id`; term handles include `root`,
`highlight`, `children`, and `text` or `rule` as appropriate.

## Reactive data table

```lua
Layercake.components.data_table(scene, {
  width=520, row_height=48, visible_rows=4,
  columns={{key="name",title="Name"}, {key="score",title="Score",align="right"}},
  rows={
    {id="ada", name="Ada", score=ada_score},
    {id="bo", name="Bo", score=bo_score},
  },
  sort={column="score",descending=true},
  reorder_duration=.4, highlight_duration=.7,
})
```

Use a record for each column and row. Rows can also use
`{id=..., cells={...}}`; `cells` accepts indexed or named values. Column records
accept `key`, `title`, `width`, `align`, `color`, and number formatting. Remaining
width is shared among columns without an explicit width.

Reactive cells update their text and briefly highlight changes; numeric animations
stay highlighted while moving and fade when they settle. `sort` accepts a column
index or key, with optional `descending=true`. Sort configuration itself may be
reactive. Ties use stable IDs; absent values sort last. Row positions animate
through crossings for `reorder_duration` seconds. Recent crossings are resolved
from eight analytic intervals, so extremely fast reversals within one interval
can be missed. Set `animate_sort=false` for immediate order changes.

`highlight_changes=false` disables change highlighting; `highlight_duration=0`
also disables it. `scroll_offset` is measured in rows. `selected_id` selects by
identity. Customize `fill`,
`header_fill`, `header_color`, `change_color`, `radius`, and `font_size`.
The rounded table clips its body independently of its fixed header.

`parts.headers` and `parts.rows[i][column]` remain available. New handles include
`row_groups`, `highlights`, `body`, and `by_id[id]={root,cells,highlights,background}`.
These components build every declared row, including rows outside the viewport.
