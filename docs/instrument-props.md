# Instruments and dashed outlines

`speed_gauge`, `hourglass`, and `dashed_outline` are built-in `add` components.
They also work through `Layercake.components`, themed factories, and deferred
child definitions. Each returns `root`, `parts`, `layout`, `children`, `add`, and
an atomic `set_state(patch)` method. Invalid patches leave the previous state
intact. Native parts remain editable.

All three accept `x=0`, `y=0`, `opacity=1`, and `name=''`; those fields can change
through `set_state` or a `Layercake.Value`. Width and height are fixed after
construction. Every dimension must be finite and at most 4096 pixels. The
capture size of an outline is also subject to the renderer's graphics limits.

Dedicated LuaLS option/state types provide completion and errors for incorrect
control values, nested speed-range records, and state patches. The ref plugin
infers literal child names; attachment validity and numeric ranges are checked
at runtime.

## Speed gauge

```lua
local speed = Layercake.state.derived(function(ctx)
  return 100 + 80 * math.sin(ctx.time)
end)
local gauge = scene.add:speed_gauge {
  width=360, height=320, value=speed, max=200, unit='km/h',
  start_angle=180, sweep_angle=180,
  ranges={
    {from=0, to=120, color='#83dfbf'},
    {from=120, to=170, color='#f2cb77'},
    {from=170, to=200, color='#ef8f92'},
  },
}
gauge:set_state {start_angle=135, sweep_angle=270}
```

Angles are degrees clockwise from the right: 0 points right, 90 down, 180 left,
and 270 up. The dial can be a half-circle, a full circle, or a custom arc;
negative sweeps run counterclockwise. Full circles suppress the duplicated
endpoint label. The numeric readout sits below the dial.

| Mutable option | Default | Contract |
|---|---|---|
| `value` | `min` | Must lie inside `min..max`; no hidden smoothing |
| `min`, `max` | 0, 240 | Finite, `max > min`, span at least 1e-9 |
| `start_angle` | 135 | -36000..36000 |
| `sweep_angle` | 270 | Signed; absolute value 15..360 |
| `unit` | `'km/h'` | UTF-8, at most 32 characters; `''` hides its text |
| `decimals` | 0 | Integer 0..2 |
| `ranges` | Three theme-colored bands | Dense array, at most 16; count fixed |
| `show_labels`, `show_ranges` | true | Boolean |
| `show_value`, `show_unit` | true | Boolean |
| `face_color`, `track_color` | Theme surface, border | Color string |
| `needle_color`, `tick_color` | Theme error, foreground | Color string |
| `text_color`, `muted_color` | Theme foreground, muted | Color string |

Each range has `from`, `to`, and optional `color`; `to > from` and both ends
must be within the gauge domain. The default bands cover 0–50%, 50–75%, and
75–100% of the domain. Use `ranges={}` for no bands. Range values/colors can
change together, but the number of range parts is fixed. Change domain and value
in one state patch when the old value would fall outside the new domain.

Construction-only settings: `width=320` (minimum 160), `height=280` (minimum
160), `major_ticks=9` (2..25), and `minor_ticks=3` (0..8 per major interval).
Optional `font_size` sets the fitted readout size (integer 8..128);
`font_family` must be nonblank, and `font_weight` is an integer 1..1000.

Useful parts: `face`, `track`, `ranges[]`, `ticks[]`, `labels[]`, `needle`
(rotating group), `pointer`, `hub`, `value`, `unit`, and `content`.

## Hourglass

```lua
local glass = scene.add:hourglass {
  x=400, width=200, height=300,
  at=.5, duration=6, sand_color='#efc775',
}
-- A direct, fully seekable pose:
glass:set_state {progress=.65}
```

With no explicit progress, the upper reservoir drains from local `at` through
`at + duration`, and the lower mound gains the same sand area. Glass walls are
curved, the sand surface follows their profile, and the falling stream/grains
stop at the full and empty endpoints. It holds the full pose before starting
and the empty pose after completion. It does not automatically flip or loop.

| Mutable option | Default | Contract |
|---|---|---|
| `at` | 0 | Local start in seconds, 0..86400 |
| `duration` | 6 | Seconds, .001..86400 |
| `progress` | Omitted | 0..1, overrides the clock and freezes a complete pose |
| `sand_color` | Theme warning | Color string |
| `glass_color` | Theme info | Color string |
| `frame_color` | Theme muted | Color string |

State values can drive every mutable field. Clock-derived and explicit progress
produce the same pose, including inside nested sequences. To animate progress
manually, bind a `Layercake.Value` or update it in a scene callback. Fixed
dimensions default to 200×300, with minima 80×120. Font options are not accepted.

Useful parts: `glass`, `glass_fill`, `upper_sand`, `lower_sand`, `stream`,
`grains[]`, `frame` (group), `frame_parts[]`, and `content`.

## Dashed outline

```lua
local add = Layercake.add
local outline = scene.add:dashed_outline {
  width=640, height=360,
  color='#ffffff', dash_color='#1b2638', stroke_width=12, dash_width=3,
  dash_length=12, gap_length=8, speed=36,
  children={
    add:rectangle {ref='card', x=40, y=80, width=220, height=160,
      radius=20, fill='#347eaa'},
    add:ellipse {ref='disc', x=200, y=130, width=150, height=150,
      fill='#347eaa'},
    add:hourglass {ref='timer', x=420, y=30, width=160, height=280},
  },
}
outline.children.disc:set {x=180}
outline.add:text {ref='label', x=40, y=10, text='MOTION', font_size=44}
outline:set_state {speed=-24, color='#f2cb77'}
```

The children are composited first. A **continuous visible band** follows their
combined visible alpha silhouette, with smaller contrasting dashes moving
through its centre. It follows holes, disjoint islands, masks, and physical source
edges. An overlap does not gain an internal border. Animated children update
the silhouette; the outline never feeds back into its own capture. Empty or
fully transparent content produces no stroke.

| Mutable option | Default | Contract |
|---|---|---|
| `color` | Theme accent | Continuous band color; use wrapper `opacity` to fade |
| `dash_color` | Automatic contrast | Inner dash color; defaults to light or dark against the band |
| `stroke_width` | 10 | Continuous band width, 1..24 pixels, centered on the contour |
| `dash_width` | 0 (automatic) | Chooses `min(3, stroke_width*.4)`; explicit widths must be .25..`stroke_width-.5` |
| `dash_length` | 12 | Nominal centerline length, 1..256 pixels |
| `gap_length` | 8 | 0..256 pixels; 0 produces a continuous inner stripe |
| `speed` | 36 | Signed pixels per local second, -100..100; 0 freezes |
| `dash_offset` | 0 | Signed phase in pixels, -1000000..1000000 |

Dash lengths and gaps stay fixed as children move; a changing perimeter never
rescales the entire pattern. A closed loop can have a partial dash at its origin.
Contour geometry is smoothed spatially before measuring arc length, preventing
subpixel raster bends from accumulating into dash-position jumps.
The narrower dashes have rounded ends and remain
inside the band; their movement never cuts gaps into the outline or changes its
alpha coverage. Fixed dimensions default
to 640×360; the minimum is 1×1. Leave `ceil(stroke_width/2)+2` transparent pixels
between artwork and the capture boundary when its exterior stroke must remain
visible. Native canvas bounds still clip content and its outline.

`children` accepts ordinary ordered deferred definitions. Refs are available in
`outline.children`; nested refs work normally. Both `outline.add` and
`outline.parts.content.add` append inside the filtered content. The root's raw
node methods remain available for ordinary editing.

The backing filter is also public as `Layercake.fx.dashed_outline`. It has the
same visual controls, plus the normal `amount=1`, `phase=0`, and
`time_offset=0` shader controls. Its defaults are a white band and dark dashes.
Native effect parameters clamp at rendering time; component state additionally
rejects incompatible explicit band/dash widths atomically. The wrapper uses its
own local clock and the theme accent; the filter alone uses the native shader
clock. Both software and Vulkan rendering are supported; GPU rendering uses the
existing contour compute pipeline without CPU alpha readback.

Isolated open vector strokes use their authored centreline: dashes enter at the
path's start, move forward, and disappear at its end, continuously repeating.
Negative speed reverses that direction. Their continuous band has `stroke_width`,
and the smaller marks have `dash_width`. A line that overlaps other visible
content stays in the combined silhouette so intersections never gain internal
borders. Filled paths, closed strokes, images, multi-subpath artwork, and groups
with independent mask stacks use silhouette tracing. Widths, spacing and speed
use capture pixels even when an individual child is scaled. Stroke-color alpha
and child opacity both fade the finished track.

A closed contour's origin is its topmost/leftmost traced segment. Smooth
deformations can change the arc length to downstream dashes; merging/splitting
islands or moving that origin can restart the phase. Rendering remains
deterministic when seeking in either direction.
