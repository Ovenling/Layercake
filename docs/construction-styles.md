# Morphing, assembly and particles

These families use the same `node:motion` records, batches, named cues and scene
clocks as [element motion](motion-styles.md). Declare them during setup. They
sample scene time directly, so repeated or backward seeks produce the same pose.
The `.styles` arrays enumerate each family's constructors. Particle constructors
live under `Layercake.particles`; morphs and assembly remain under `Layercake.motion`.

## Shape and SVG morphs

```lua
local square = Layercake.geometry.polyline({0,0,120,0,120,120,0,120}, true)
local diamond = Layercake.geometry.polyline({60,0,120,60,60,120,0,60}, true)
local shape = scene:path {
  x=80, y=120, width=120, height=120, data=square, fill='#65E1C2',
}
shape:motion {
  at=Layercake.seconds(1), duration=Layercake.seconds(1.5),
  style=Layercake.motion.morph.path {to=diamond},
}

local logo = scene:vector {
  src='logo.svg', x=300, y=120, width=240, height=240, capacity=32,
}
logo:motion {
  style=Layercake.motion.morph.svg {to='alternate-logo.svg', samples=128},
}
```

| Constructor | Target | Controls |
|---|---|---|
| `morph.path` | A Path node with native `Layercake.path()` data | Required native Path `to`; `samples=96` |
| `morph.svg` | A `scene:vector` group | Required SVG XML string or local filename `to`; `samples=96` |

Morphs default to 1 second with `out_cubic` easing. Before the first event, the
source is visible; after an event, its target holds. Later events start from the
previous morph's pose at their start time, including interruptions. Zero-duration
morphs switch to the exact target at their start. Path targets are copied when the
style is constructed; path morphs retain the node's authored fill and stroke.

Native paths must have closed contours. Contours are paired by position and area,
resampled by distance and aligned before interpolation. `samples` is a fixed
integer from 16 to 512 per contour. Native inputs keep their original coordinates.
The native `Path:clone()` method also provides an independent geometry snapshot.

`scene:vector` imports SVG paint operations into a fixed pool of ordinary Path
children. Source and target SVGs fit the same width/height, preserving aspect
ratio. Layers pair in paint order; unmatched layers grow/shrink and fade. Holes
and solid paint colors interpolate. Both endpoints preserve the original geometry.
The pool's `capacity` defaults to 32 (1–128) and must cover every source and target
painted layer. Strokes count as filled outline layers. Empty slots stay transparent;
assembly styles only address the source's painted layers.

SVGs support basic shapes, paths, transforms, internal references and text
outlines. Gradients, patterns, masks, filters, raster images, external references
and animated SVGs are rejected. Convert unsupported paint to filled paths first.
Different contour topology can pinch or cross during interpolation; this is
geometric matching, so author corresponding layers in matching paint order.

For manual sampling, `Layercake.geometry.morph(from,to,options)` also accepts
native Paths or dense arrays of `{data=nativePath, fill=color}` layers in addition
to SVG sources. See the [native morph guide](../README.md#experimental-svg-morphing)
for limits and the lower-level API.

## Assembly and connecting paths

```lua
local logo = scene:vector {src='logo.svg', width=240, height=240}
logo:motion {
  name='build', duration=Layercake.seconds(1.8),
  style=Layercake.motion.assembly.scatter {
    distance=80, rotation=35, stagger=.12, seed='logo',
  },
}

local line = scene:path {
  data=Layercake.path():move_to(0,0):line_to(180,0),
  fill='#00000000', stroke='#FFD477', stroke_width=3,
}
line:motion {
  cue=logo:cue('build:end'), duration=Layercake.seconds(.6), easing='linear',
  style=Layercake.motion.assembly.connect {},
}
```

| Constructor | Target and behavior | Controls |
|---|---|---|
| `assembly.scatter` | Group children assemble from seeded radial offsets, with scale, rotation and a fade | `distance=96`, `rotation=30` degrees, `scale=.6`, `stagger=.06`, `seed='assembly'` |
| `assembly.cascade` | Group children arrive in paint order from one edge, with scale and a fade | `direction='bottom'` (`left`/`right`/`top`/`bottom`), `distance=48`, `scale=.94`, `stagger=.06` |
| `assembly.connect` | A stroked Path, or group of stroked Paths, draws each stroke to its authored `trim_end` | `stagger=.06` |
| `assembly.diagram` | Group children build in paint order: annotations draw, stroked Paths connect, other pieces scale and fade | `stagger=.12`, `scale=.94` |

Default duration is 1.2 seconds with `out_cubic` easing. `stagger` uses seconds
and is clamped to fit all children inside the declared duration. Child motions
run for the remaining span after the stagger offsets, so the last child settles
at the group's end cue. Positions, paint order and authored transforms are
preserved at the settled endpoint. These styles affect immediate children; a
nested group is one piece. Set dimensions/anchors on pieces that scale or rotate.

Each event assembles from the authored final pose. Before the first event its
pieces are hidden; the completed pose holds. A later assembly event restarts the
assembly. Motion on an individual child continues to compose with group assembly.
For a connector with arrowheads, put shaft and head segments in one stroked Path,
or use a group of stroked Paths with the desired stagger.

For self-building diagrams, add blocks and connections in their drawing order:

```lua
local diagram = scene:group {width=400, height=240}
local block = diagram:annotation {
  kind='highlight', width=220, height=60,
  reveal_content_after_draw=true,
}
block:text {x=16, y=16, width=188, height=28, text='Read the input', font_size=20}
diagram:path {
  data=Layercake.path():move_to(110,70):line_to(110,120),
  fill='#00000000', stroke='#FFD477', stroke_width=3,
}
-- Add the next block, then its connection, and so on.
diagram:motion {
  duration=Layercake.seconds(2), easing='linear',
  style=Layercake.motion.assembly.diagram {stagger=.3},
}
```

Annotations retain precise or optional hand-drawn geometry. With
`reveal_content_after_draw=true`, contents fade in for 160 ms after that block's
draw completes. `animate=false` annotations stay visible throughout. The group's
end cue marks the final stroke completion; its final content fade can extend
160 ms beyond it. Other annotation options retain their usual behavior.

## Particle presets

```lua
scene:particles {
  x=80, y=160, width=640, height=360,
  duration=Layercake.seconds(8),
  style=Layercake.particles.smoke {count=80, seed=7},
}
```

Put the initial preset directly in `scene:particles`. It accepts `style`, `at`
or `cue`, and `duration`; timing follows the same rules as `:motion`. `name`
names the field. Its initial event exposes `particles:start` and `particles:end`
cues on the returned field. You can append further presets or element animations
with `:motion`:

```lua
local field = scene:particles {
  x=80, y=160, width=640, height=360, capacity=128,
  at=Layercake.seconds(1), duration=Layercake.seconds(3),
  style=Layercake.particles.confetti {count=72, seed='celebration'},
}
field:motion {
  at=Layercake.seconds(5), duration=Layercake.seconds(2),
  style=Layercake.particles.burst {count=48, colors={'#65E1C2','#FFD477'}},
}
```

The new one-table `scene:particles {width=...,height=...}` builder returns a fixed
Clip viewport with a retained particle pool. Width and height are fixed positive
numbers. `count` in the style sets the particle count (fixed integer 1–512).
With an inline style, capacity defaults to that count, or the preset's default
count when omitted. An explicit `capacity` (1–512) must cover every scheduled
preset's count; reserve extra slots if a later preset needs more. Without an
inline style, the field defaults to `capacity=128` and accepts presets through
`:motion`. Timing options require an inline style.
Particles use local viewport coordinates, and are clipped to its bounds. The
field accepts ordinary effects, entrances, emphasis and loops.

| Constructor | Choreography | Default count / size / lifetime |
|---|---|---|
| `particles.confetti` | Colorful rectangular pieces launch upward, spin, flutter and fall | 72 / 6 px / 2.8 s |
| `particles.sparks` | Thin streaks launch in a fan, follow gravity and fade quickly | 48 / 3 px / .8 s |
| `particles.dust` | Slowly drifting, softly fading motes cycle across the field | 36 / 3 px / 2.8 s |
| `particles.snow` | Falling flakes sway horizontally and cycle through the field | 64 / 4 px / 4 s |
| `particles.trails` | Shrinking dots follow a moving head with a timed lag | 40 / 12 px / .8 s |
| `particles.burst` | A radial pop expands with drag, shrinks and fades | 48 / 7 px / 1.2 s |
| `particles.smoke` | Soft translucent puffs rise, spread, grow and dissipate in a continuous plume | 32 / 44 px / 3 s |
| `particles.custom` | Shaped emitters, weighted images and optional Lua appearance/behavior hooks | 32 / 12 px / 2 s |

See [custom particles](particles.md) for the full constructor, emitter shapes,
image probabilities, callback context and motion controls. `Layercake.particles.styles`
enumerates the seven presets and `custom`; `Layercake.motion.particles` is removed.

A preset defaults to 4 seconds. `at`, `duration` and cues use the same timing DSL
as other motions. Particles are hidden at and before the start, and at and after
the end. Confetti, sparks and burst emit one event; repeat their motion records
for repeated events. Dust, snow, trails and smoke remain active across the span. A
zero-duration preset stays hidden. Sampling uses analytical trajectories and
seeded randomness, with no frame integration and no growing pool.

Common constructor controls are `count` (fixed integer 1–512), `seed` (fixed
string/number), `size` (.1–128), `lifetime` (.05–60 seconds), and
`colors` (a fixed dense array of 1–16 color strings). Numeric controls except
`count` accept reactive values.
Each preset has a built-in palette. All controls and path inputs are copied.
For one-shot presets, `count` is the number emitted. Continuous presets reuse
those slots, so `count` bounds simultaneous particles rather than total emissions
over the entire duration. Fade-in and fade-out can make some slots invisible.

`speed` is launch speed for confetti/sparks, radial speed for burst, fall speed
for snow, and drift amplitude for dust. Default speed adapts to field bounds for
confetti/sparks/burst/snow. `spread` is the fan's angular half-width for
confetti/sparks and horizontal sway in pixels for snow. `gravity` affects
confetti/sparks. `speed` ranges from 0 to 4096, `spread` from 0 to 180, and
`gravity` from -4096 to 4096. Presets reject controls that do not affect their
trajectory. Trails follow a built-in figure-eight; optional `path=nativePath` follows that path from
start to end across the declared duration, using its local coordinates. Each
dot lags the head by part of `lifetime`. Trails accept no speed, spread or gravity
control; traversal is set by the duration. Particle presets reject declaration
easing because their trajectories follow physical or time-based motion.

### Smoke

```lua
scene:particles {
  width=640, height=360,
  duration=Layercake.seconds(8),
  style=Layercake.particles.smoke {
    seed=7, count=32, size=40, lifetime=3,
    speed=90, spread=60, turbulence=12, density=.28,
    colors={'#A8AFB9','#CDD2D8'},
  },
}
```

Smoke emits continuously near the bottom center of the field. Puffs rise,
widen with age, drift sideways and fade smoothly before the pool slot is reused.
Soft radial gradients retain each color's alpha; named SVG colors, `#RRGGBB` and
`#AARRGGBB` colors are supported. Gradients are cleared when a later preset
replaces smoke.

In addition to the common controls, smoke accepts:

| Control | Default | Meaning |
|---|---|---|
| `speed` | `height*.85/lifetime` | Upward speed in pixels per second, with slight seeded variation; 0–4096 |
| `spread` | `min(48,width*.2)` | Maximum sideways drift in pixels, with a narrow emission source; 0–180 |
| `turbulence` | 12 | Amplitude of gentle billowing motion in pixels; 0–128 |
| `density` | .28 | Maximum opacity of each puff before lifetime/global fades; 0–1 |

These controls accept reactive numeric values. `size` is the nominal puff
diameter: puffs begin smaller and expand to about twice that size over a lifetime.
Emission is evenly staggered across the fixed `count` slots; a plume builds from
the source at its start. At the declared end it fades to an exact hidden endpoint,
like the other presets. Repeated and backward seeks include the same emission
cycles, sizes, colors and trajectories.

The latest-started preset replaces the previous preset on the same field.
Use separate fields to layer simultaneous events. For a native emitter without
a clipping field, use `node:particle_emitter(options, attributes)`. For direct
sampling, use `Layercake.particles.particle_emitter(options)`.
