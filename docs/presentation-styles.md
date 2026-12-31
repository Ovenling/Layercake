# Layout, media and annotations

All three families use `node:motion`, with the same single-record/list forms,
scene clocks, named cues and chaining as [element motion](motion-styles.md).
Declare them in setup. These transitions sample time directly, including on
backward seeks. A later transition in the same channel starts from the preceding
transition's pose at its start time, even if it interrupts that transition.

## Layout transitions

```lua
local cards = scene:group {x=80, y=200}
for index, name in ipairs {'a', 'b', 'c', 'd'} do
  cards:rectangle {name=name, width=120, height=80, fill='#65E1C2'}
end
cards:layout('stack', {direction='row', gap=16})
cards:motion {
  {
    at=Layercake.seconds(1), duration=Layercake.seconds(.8),
    style=Layercake.motion.layout.grid {columns=2, gap=16},
  },
  {
    at=Layercake.seconds(3), duration=Layercake.seconds(.8),
    style=Layercake.motion.layout.reorder {order={'d','c','b','a'}, gap=16},
  },
}
```

| Constructor | Controls |
|---|---|
| `layout.grid` | Native grid options; `columns=2` by default; optional named `order` |
| `layout.reorder` | Required `order`; native stack options; `direction='row'` by default |
| `layout.reflow` | Required `kind='grid'`, `'stack'`, `'align'` or `'distribute'`; native options and optional `order` |
| `layout.expand` | Target `width` and/or `height`; `anchor='top_left'` or `'center'` |
| `layout.move` | Any target `x`, `y`, `width`, `height` in the element's parent coordinates |

Group styles animate immediate children in place, without adding wrappers or
changing paint order. Named orders must include every child exactly once; child
names must be unique. Each child needs positive explicit width and height.
Target layouts use the children's authored sizes and the existing native layout
calculators. Stretch alignment changes their bounds; it does not scale a group's
contents. Use responsive child bindings when contents must resize with a group.

Set an initial layout with a one-shot `group:layout(...)`. Group layout motions
require `auto=true` to be disabled on that container. Numeric position, size, gap
and padding controls accept reactive values; choices and orders stay fixed.
Element entrances, emphasis and loops continue to compose with child layout
positions. Default duration is `.8` seconds, with `out_cubic` easing.

## Media presentation

`scene:media` creates a fixed Clip viewport containing a natural-size Image or
Video. The returned viewport accepts ordinary effects and element motions;
media camera styles affect the source inside it.

```lua
local view = scene:media {
  src='photo.jpg', x=80, y=120, width=640, height=360, fit='cover',
}
view:motion {
  at=Layercake.seconds(1), duration=Layercake.seconds(3), easing='linear',
  style=Layercake.motion.media.pan_zoom {scale=1.25, x=-30, y=10},
}

local page = scene:media {
  src='screenshot.png', width=400, height=300, fit='width',
}
page:motion {duration=Layercake.seconds(4), style=Layercake.motion.media.scroll {}}
```

Viewport width and height are fixed positive numbers. `fit` is `'cover'` (default),
`'contain'`, `'width'` or `'height'`; width-fit begins at the top of a screenshot.
Relative sources resolve beside the composition and declared assets work normally.
Use `kind='video'` and `playback={...}` for the existing video timing/audio options.

| Constructor | Controls |
|---|---|
| `media.pan_zoom` | `scale=1.15`, `x=0`, `y=0`; zoom around the viewport center, then translate; targets are relative to the initial fitted source |
| `media.scroll` | Non-negative `x=0`, `y=available vertical overflow`; offsets are absolute from the source's top/left and must fit the available scroll range |
| `media.frame` | Source rectangle `x=0`, `y=0`, required positive `width`, `height`; `fit='contain'` or `'cover'`; rectangle must be inside the source |
| `media.parallax` | On a group, `x=0`, `y=0`; optional `depths={...}` from 0 to 1, one per immediate child; defaults to increasing depths |
| `media.sequence` | Required dense `sources` array, `fps=12`, `loop=true`; matching natural image dimensions |

Camera styles also accept ordinary Image nodes; their explicit dimensions form
the logical source rectangle. Sequences accept Image nodes or image viewports.
A non-looping sequence holds its last image. Omit `duration` for an indefinite
sequence; supplying it freezes the frame selected at that duration. Before its
start, the original image remains visible. Sequence timing uses `fps`, while
camera/parallax interpolation uses the declaration's easing and duration.
Parallax offsets compose with layouts and child motions. Default transition
duration is `.8` seconds; sequences have no default end cue.

## Precise annotations and optional hand-drawn pen strokes

```lua
local circle = scene:annotation {
  kind='circle', x=80, y=200, width=120,
  color='#FFDA66', stroke_width=3,
}
circle:motion {
  {duration=Layercake.seconds(.8), style=Layercake.motion.annotation.draw {}},
  {at=Layercake.seconds(3), style=Layercake.motion.annotation.erase {}},
}

local handDrawn = scene:annotation {
  kind='arrow', x=260, y=260, width=180, height=40,
  hand_drawn=true, roughness=1.8, seed=7,
}
```

`hand_drawn=false` is the default. Circles/ellipses use native exact shapes;
arrows and leaders use exact straight segments. `hand_drawn=true` uses a single
solid pen stroke with gentle, aperiodic curves and slightly uneven outlines.
It has no grain, dashes or pencil texture. Circles remain recognizable with subtle
asymmetry. Corners and leader bends vary slightly. Rust samples the noise and
builds each seeded SVG path once, so playback and seeking keep the same
outline. `roughness` controls
geometric irregularity (0–12), with proportionally larger corner variation;
zero restores precise geometry. `seed` accepts a string or number and defaults
to `'annotation'`.

| `kind` | Geometry and controls |
|---|---|
| `'arrow'` (default) | Shaft from local `(0,0)` to `(width,height)`, with an open head; `width=160`, `height=0`, `head_size=12` |
| `'circle'` | `width=160`, `height=width`; both must be equal and positive |
| `'ellipse'` | Independent positive width and height |
| `'highlight'` | Rectangle with an optional hand-drawn outline and matching fill; `fill_opacity=.14`, `radius=0` for precise corners |
| `'callout'` | An angled leader and label; required `text`, `label_width=200`, `label_height=48`, optional `label_fill`, `text_color`, `font_size=20`, `font_family` |

Common controls include `x`, `y`, `name`, `color='#FFDA66'`, `stroke_width=3`,
`opacity`, `effects`, `rotation`, `scale` and anchors. Builders return ordinary
groups, so entrance/emphasis/loop motions apply to the entire annotation.
Annotations are complete and visible until a motion is declared. A first `draw`
motion hides its stroke before starting. `annotation.draw {}` and
`annotation.erase {}` animate progress between exact zero/one endpoints. Label
reveal follows the final portion of the leader; highlight fill follows progress.
Repeated draws and erases continue from the current timeline pose. Both styles
accept declaration-level easing and default to `.8` seconds.

### Contents after drawing and static annotations

Set `reveal_content_after_draw=true` to keep the highlight fill, callout label
and children added to the annotation hidden until its draw motion finishes,
then fade them in over 160 milliseconds.
Add children directly with the usual node builders; their coordinates are local
to the annotation, and their own opacity and motion bindings are preserved.

```lua
local block = scene:annotation {
  kind='highlight', x=80, y=200, width=240, height=80,
  hand_drawn=true, reveal_content_after_draw=true,
}
block:text {
  x=16, y=20, width=208, height=40, text='Read n', font_size=24,
}
block:motion {
  at=Layercake.seconds(1), duration=Layercake.seconds(.8),
  style=Layercake.motion.annotation.draw {},
}
```

The fade starts at the exact end of the draw, including zero-duration draws.
Contents hide when an erase starts, and fade in again after a later draw.
Drawing an already complete outline does not restart an ongoing content fade.
An overshooting easing cannot reveal them early. Without a draw/erase motion,
the annotation and its contents are visible from the start. The option defaults
to `false`, preserving the existing fill/label behavior and always-visible children.

Set `animate=false` to keep an annotation complete and visible even when the
same code declares `annotation.draw` or `annotation.erase` motions. This also
keeps delayed contents visible. Draw/erase timing cues remain available; other
motions, such as moving or pulsing the whole annotation, still apply.

```lua
local staticBlock = scene:annotation {
  kind='highlight', width=240, height=80,
  hand_drawn=true, animate=false,
}
```
