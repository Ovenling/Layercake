# Typography components

`Layercake.components.text_on_path(parent, options)` and `Layercake.components.word_cloud(parent, options)` are native retained builders in the default `add` namespace. They also work through `Layercake.components.with_theme(...)`. Both return `{root, parts}` and `component:set_state(patch)`. Reactive fields accept Layercake states, derived states, and states nested inside records. Each sample depends on composition time; forward playback, backward seeks, and repeated frames produce the same geometry. No node is created after setup.

`set_state` resolves and validates the entire resulting source before publishing it. A rejected patch retains the preceding source and node handles. Construction also validates the complete initial content before attaching scene nodes, so invalid content leaves the parent unchanged. Width, height, typography, placement styles, capacities, and the fixed fields below cannot change through `set_state`. Topology changes require a new component. Common construction options are `x=0`, `y=0`, `name`, `opacity`, `font_family=theme.font_family`, `font_weight=600`, `font_style='normal'`, and `font_stretch=100`. Constructor `x`, `y`, and `opacity` support ordinary Layercake states for wrapper movement and fades. Change wrapper transforms through `component.root:set(...)`; component `set_state` patches only the content fields listed below and does not rebind root transforms.

## `text_on_path`

Pass nonempty one-line `text` and either a native `Layercake.path()` or `preset='circle'`. A supplied path is cloned at setup, so subsequent edits to the source path do not alter the component. Curves, polylines, and circles use native constant-distance path sampling. Use a continuous contour for a continuous baseline; disconnected contours visibly jump between segments.

| Option | Default | Behavior |
| --- | --- | --- |
| `width`, `height` | `640`, `360` | Fixed root dimensions, each positive and at most 100000px. The root does not clip the path or letters. |
| `text` | Required | Fixed string, 1–256 Unicode graphemes. Combining marks and joined emoji remain together; native text shaping chooses fallback fonts. Color-only glyphs require available vector outlines to render as paths. |
| `font_size` | `32` | Fixed integer, 1–512px. Native glyph outlines preserve shaping and ascent. |
| `path` | — | Fixed native path; length must be positive, finite, and at most 1e9px. Mutually exclusive with `preset`. |
| `preset` | — | Fixed `'circle'`. |
| `radius` | `min(width,height)*.35` | Fixed positive circle radius, at most 1e9px. |
| `cx`, `cy` | Root center | Fixed circle center in local coordinates. |
| `start_angle` | `-90` | Fixed circle start, in degrees; clockwise from the right, range ±360000. The circle starts at its top by default. |
| `offset` | `0` | Reactive baseline distance in **pixels**, range ±1e9. Positive values move along the path. |
| `spacing` | `0` | Reactive extra pixels between graphemes, range 0–1000000. |
| `normal_offset` | `0` | Reactive signed distance perpendicular to the tangent, range ±1000000px. Positive is below a rightward horizontal baseline. |
| `align` | `'start'` | Reactive `'start'`, `'center'`, or `'end'` for the complete text span, before adding `offset`. |
| `overflow` | `'wrap'` for circle, otherwise `'hide'` | Fixed policy. Wrap takes each glyph center modulo path length. Hide suppresses a whole glyph when its advance extends outside the path. Error rejects a sample whose complete text span exceeds the path. Wrapping can overlap letters if the text is longer than the circumference. |
| `color` | `theme.foreground` | Reactive glyph fill. |
| `show_path` | `false` | Fixed boolean; creates an optional baseline part. |
| `path_color`, `path_width` | `theme.border`, `1` | Fixed baseline stroke and positive stroke width. |

Parts are `glyphs[i]={root,ink,text}` and `by_id[tostring(i)]` pointing to those same records. Grapheme index supplies the fixed string ID. `root` is positioned at the glyph's advance center and rotates with the tangent; `ink` shifts the native outline by half its advance and by negative ascent so the path coincides with the glyph baseline. `text` is the grapheme string. `parts.path` exists only with `show_path=true`.

```lua
local M=Layercake
local baseline=M.path():move_to(30,170):cubic_to(170,20,430,300,610,140)
local title=M.components.text_on_path(scene, {
  text='Follow the curve',path=baseline,width=640,height=360,
  font_size=32,offset=M.state.time()*24,spacing=2,show_path=true,
})
title:set_state{normal_offset=-4,color='#83dfbf'}
```

Glyphs rotate individually without deforming their outlines. Tight curvature or excessive spacing can make adjacent letters diverge or collide. `overflow='hide'` tests advance intervals rather than clipping glyph ink. Font, text, and path are fixed to preserve retained grapheme topology.

## `word_cloud`

Supply a dense fixed `words` array of 1–48 records `{id, text, weight=0, max_weight=component.max_weight, color}`. IDs must be unique nonempty strings. Text must be a nonempty one-line string with visible vector ink. Record count, order, IDs, text, and each record's `max_weight` remain fixed. `weight` and `color` may be reactive; weight is finite and in `[0,word.max_weight]`. A word's declared ceiling is in `[0,component.max_weight]` and defaults to the component-wide maximum. Lower fixed ceilings reserve proportionally smaller envelopes, allowing a dense weighted layout while still accommodating every permitted future weight. A zero ceiling keeps a word at the readable minimum. Zero weight uses the minimum readable size and retains the word.

| Option | Default | Behavior |
| --- | --- | --- |
| `width`, `height` | `640`, `360` | Fixed positive bounds, each at most 100000px. All word ink remains inside them. |
| `shape` | `'grid'` | Fixed layout outline: `'grid'`, `'cloud'`, `'ellipse'`, or a native `Layercake.Path` in local component coordinates. Custom paths are cloned at setup. |
| `shape_children` | — | Fixed callback defining a static filled outline from vector children, described below. Mutually exclusive with explicit `shape`. |
| `min_font_size` | `16` | Fixed integer, 8–512px; never reduced to make an impossible layout fit. |
| `max_font_size` | `48` | Fixed integer from `min_font_size` to 512px. Requested maximum; may be reduced uniformly during setup to fit every word. |
| `max_weight` | `100` | Fixed positive global weight scale, at most 1e9. Each word may declare a lower fixed `max_weight`; exceeding either ceiling is rejected. |
| `padding` | `5` | Fixed 0–1000px margin around each maximum-size ink envelope. Two neighboring envelopes reserve twice this margin between their ink. |
| `color` | `theme.accent` | Reactive fallback fill; a record's reactive color takes precedence. |

Native text shaping measures each maximum-size word's actual ink. The default `'grid'` preserves the original deterministic rectangle packing and its pixel positions. It sorts by envelope area with original order as its tie break. Shaped layouts first try exact padded contact positions against all already placed envelope edges, ordered from the center out, then a finer 48×36 fallback lattice. Spatial bins bound collision work. The rounded `'cloud'` preset unions puffy elliptical lobes, including a curved lower lobe; it adds no rendered outline or backdrop. The **complete padded maximum-size ink rectangle** must lie inside the filled native outline. Exact native rectangle containment preserves holes and concave edges; checking only a word's center or corners would not suffice. Setup tries the requested maximum and at most 16 smaller sizes for a shaped layout, or 24 for grid. Every word keeps its own measured envelope and stationary center for its entire lifetime. If even the minimum size cannot pack, construction fails with an actionable layout error; words are never silently omitted. The bounded packing heuristic may reject a dense, disconnected, or narrow layout that a different packing could fit. Use more space, fewer words, smaller minimum text, or less padding.

Effective text size is `min_font_size + (effective_max_font_size - min_font_size) * sqrt(weight/component.max_weight)`. Each word scales inside the maximum ink envelope for its own declared ceiling, so arbitrary valid weight changes cannot overlap, clip, or move its center. Omitting per-word ceilings deliberately reserves space for future global maximum weights; an all-small cloud then has more negative space. Declare each animated word's actual upper bound to pack smaller terms around larger ones without jitter. Placement is horizontal, with no random seed or history-dependent packing. Shaped layouts never clip glyphs into an outline or silently fall back to the outline's bounding box. Outlines may extend outside the component, but every padded word must also remain inside the declared component bounds.

Parts are `words[i]={root,ink}` and `by_id[id]` referencing the same records. A word's `root` exposes its current ink rectangle through `x`, `y`, `width`, and `height`. Its `ink` is the native shaped outline, with translation and scale bindings. Handles and native identities survive all valid patches. Shaped layouts additionally expose `parts.outline`, an inspectable native Path snapshot of the setup outline; grid layouts omit it. This snapshot is not a rendered child, and changing it does not repack the component.

```lua
local cloud=M.components.word_cloud(scene, {
  width=600,height=260,min_font_size=16,max_font_size=52,
  words={
    {id='motion',text='Motion',weight=80,max_weight=100,color='#83dfbf'},
    {id='native',text='Native',weight=M.state.time()*10},
    {id='flow',text='Flow',weight=45,max_weight=50},
  },
})
cloud:set_state{words={
  {id='motion',text='Motion',weight=60,max_weight=100},
  {id='native',text='Native',weight=90},
  {id='flow',text='Flow',weight=20,max_weight=50},
}}
```

Replace complete records when patching `words`; omitted record fields take their documented defaults. Invalid counts, sparse arrays, duplicate IDs, changed text, negative or excessive weights, changed per-word ceilings, and impossible layouts fail validation. Shapes are generated once at the requested maximum size and retained, so there are no external dependencies or per-frame text shaping costs.

### Custom outlines and vector children

A native filled path can express holes or concavities. Paths are used in component-local pixels without implicit fitting or stretching:

```lua
local outer=M.path():move_to(0,0):line_to(500,0):line_to(500,280):line_to(0,280):close()
local hole=M.path():move_to(210,80):line_to(290,80):line_to(290,200):line_to(210,200):close()
local cloud=M.components.word_cloud(scene, {
  width=500,height=280,shape=outer:subtracted(hole),
  words={{id='a',text='Shape',weight=90},{id='b',text='Space',weight=50}},
})
```

Alternatively, `shape_children` receives a collector with familiar vector methods. These calls define filled silhouette geometry during setup; they do not attach rendered scene nodes:

```lua
local cloud=M.components.word_cloud(scene, {
  width=600,height=320,
  shape_children=function(shape)
    local lobes=shape:group{x=30,y=20,rotation=-5,anchor_x=250,anchor_y=120}
    lobes:ellipse{x=0,y=70,width=230,height=180}
    lobes:ellipse{x=130,y=0,width=270,height=250}
    lobes:rectangle{x=100,y=140,width=380,height=120,radius=40}
    shape:path{data='M 480 120 L 560 160 L 480 230 Z'}
  end,
  words={{id='a',text='Vector',weight=80},{id='b',text='Words',weight=50}},
})
```

Supported methods are `:ellipse{width,height,...}`, `:rectangle{width,height,radius=0,...}`, `:path{data=Path_or_SVG,...}`, and `:group{...}` returning a nested collector. Ellipse and rectangle dimensions must be positive; rectangle radius is nonnegative and clamped to half its smaller side. Each supports static `x=0`, `y=0`, `rotation=0` in degrees, `scale_x=1`, `scale_y=1`, `anchor_x=0`, and `anchor_y=0`. Anchors use native pixel coordinates; transforms compose from the child through its enclosing groups. Nonuniform and negative scales are supported; zero scales are rejected. Native Path data is cloned. SVG data must parse as a valid filled path. Child paths retain their fill geometry, including holes; all vector children are unioned, so another child overlapping a hole can fill it.

The callback runs once. It accepts at most 128 children including groups, with group depth at most 16. A callback must be synchronous and static; Layercake states in child attributes are rejected. Paint fields `fill`, `stroke`, `stroke_width`, and `name` are accepted as decoration and do not affect silhouette geometry. Other properties and unsupported methods such as `:image`, `:video`, `:text`, or `:mesh` fail clearly. A child-record table alternative is not part of this API. Use a native Path when subtraction or more complex geometry is needed.

`shape` and `shape_children` remain fixed through `set_state`. Empty outlines, outlines with no filled area inside the component, unsupported shapes/children, and impossible readable layouts fail before any retained scene node is attached. Mutating an original supplied Path after construction does not alter placement. Valid weight/color changes continue to use the same retained nodes and stationary centers for every seek order.
