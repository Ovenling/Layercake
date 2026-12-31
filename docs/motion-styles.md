# Element motion styles

Reusable motion styles work directly on 2D visual nodes and groups. They build
reactive property bindings and sample the requested scene time; no frame callback,
wrapper group, or frame history is required.

```lua
local card = scene:group {x=100, y=120, width=400, height=240}
card:rectangle {width=400, height=240, radius=20, fill='#19334A'}
card:text {x=30, y=80, text='Hello', font_size=64, color='#FFFFFF'}

card:motion {
  {
    at=Layercake.seconds(.5), duration=Layercake.seconds(.8),
    style=Layercake.motion.entrance.slide {y=40},
  },
  {
    at=Layercake.seconds(1.3), period=Layercake.seconds(3),
    style=Layercake.motion.loop.float {y=10},
  },
  {
    name='leave', at=Layercake.seconds(5), duration=Layercake.seconds(.6),
    style=Layercake.motion.exit.slide {y=-40},
  },
}
card:motion {
  cue=card:cue('entrance:end'), duration=Layercake.seconds(.7),
  style=Layercake.motion.emphasis.pulse {amount=.12},
}
```

## Declarations and timing

`node:motion` accepts one animation table or a non-empty dense array of animation
tables. Every declaration requires a `style` from `Layercake.motion.entrance`,
`.exit`, `.emphasis`, `.loop`, `.layout`, `.media`, `.annotation`, `.morph`,
`.assembly`, or `Layercake.particles`. Both forms append animations and return the node,
so chaining also works:

```lua
card:motion {style=Layercake.motion.entrance.fade {}}
    :motion {at=Layercake.seconds(4), style=Layercake.motion.exit.fade {}}
```

A list is validated in full before any track, binding, anchor, or cue is added.
Constructors and declarations copy their inputs; descriptors and lists can be
reused across nodes without later parameter-table mutations changing the plan.
The former `:appear`, `:disappear`, and `:emphasize` methods and root-level style
namespaces are removed. The old continuous-motion constructors now live under
`Layercake.motion.loop`.

Declare motions during scene setup or sequence setup. Timing uses the node's
owning scene clock. `at` and `cue` are mutually exclusive; omitting both starts at
local time zero. Bare numeric `at`, `duration`, and `period` are fractions of the
scene duration. Use `Layercake.seconds(n)` for fixed seconds. Shared cues convert
correctly between nested scene clocks.

Content and authored properties stay on the node. Timing stays on each animation
record. Controls unique to a style stay inside its constructor. Numeric controls
and colors accept reactive values, such as
`Layercake.motion.loop.float {y=amplitude}` where `amplitude` is a `Layercake.state`.
Their range checks run when sampled. Named choices such as axis/direction stay fixed.
`period` is available for loops; `easing` is available for entrances, exits,
layout, media transitions, annotation strokes, morphs and assembly. Particle
trajectories use their own analytical timing.

## Composition and repeated events

Position and rotation contributions add to the authored values. Scale and opacity
contributions multiply them. Existing reactive authored properties continue to
sample their own clocks. Multiple emphasis events and loops compose with the
current entrance or exit pose.

An element can enter and exit repeatedly. At each sampled time, the entrance/exit
with the latest start supplies its visibility pose; a new event replaces the prior
one. Before the first event, that event supplies its initial pose. An entrance holds
its initial pose before starting, reaches the authored pose, and holds. An exit
stays fully hidden after finishing until a later entrance begins. Every visibility
event uses the authored pose as its reference. Declaration order only breaks ties
when visibility events start at exactly the same time.

Emphasis restores the authored pose when its duration ends. A loop runs
indefinitely, or holds its final sampled pose when an optional `duration` ends.
Fractional timing adapts when the composition duration changes.

Scaling and rotation use the node's authored anchor. If absent, an anchor at half
its authored width/height is supplied. Give groups dimensions that cover their
contents. A later plain `node:set` on an animated property replaces that binding,
as with other reactive properties.

## Cues and named tracks

Each declaration exposes `node:cue('<family>:start')` and
`node:cue('<family>:end')`, for example `entrance:end` or `exit:start`. Families
are `entrance`, `exit`, `emphasis`, `loop`, `layout`, `media`, `annotation`,
`morph`, `assembly`, and `particles`.
Numbered cues identify individual tracks, such as `emphasis:2:end`; the unnumbered cue refers to the most recently
declared track in that family. An indefinite loop has no end cue.

An optional `name='highlight'` adds `highlight:start` and `highlight:end` aliases.
Names must be unique per node, contain a non-whitespace character, and contain no
colons. Family names and `motion` are reserved. Retrieve cues after the declaration
that creates them. To synchronize with a track inside a batch, retrieve its cue
when that batch returns and append the dependent animation, as shown above, or
use a shared `scene:cue` for both declarations.

## Entrances and exits

The core entrance, exit, emphasis and loop preset formulas are sampled in Rust.
The Lua authoring API, reactive inputs, scene clocks and custom easing callbacks
keep their existing behavior. Numeric `from`/`to` interpolation is also native.

`Layercake.motion.entrance` and `Layercake.motion.exit` offer the same six style names. Lists are
available as `Layercake.motion.entrance.styles` and `Layercake.motion.exit.styles`.
Default duration is 0.5 seconds. Default easing is `out_cubic` for appearance and
`in_cubic` for disappearance. Both families accept `easing` overrides.

| Style | Controls | Behavior |
|---|---|---|
| `fade {}` | None | Fade from/to transparent. |
| `slide {}` | `x=0`, `y=40` | Move from/to this pixel offset, with a fade. Use a negative offset to move toward the opposite side. |
| `scale {}` | `scale=.8` (0–4) | Scale from/to this multiplier, with a fade. |
| `flip {}` | `axis='x'` (`x`/`y`), `angle=90` (0–90°) | 2D foreshortening around the selected axis, with a fade. |
| `reveal {}` | `direction='left'` (`left`/`right`/`top`/`bottom`), `feather=0` (0–256 pixels) | Reveal/retract through a local rectangular clip. Requires positive node width and height. |
| `collapse {}` | `axis='both'` (`x`/`y`/`both`) | Expand from/collapse to zero scale on the selected axes, with a fade. |

Reveal direction names the edge from which the content becomes visible. Exits
retract toward that edge. These clips follow node transforms and work on individual
nodes, ordinary groups, and groups with effects. Child effects and group effects
retain their normal ordering. Hidden endpoints are transparent and settled
endpoints remove the reveal clip entirely.

Custom numeric `from`/`to` endpoint tables are available on declarations with an
entrance or exit `fade {}` style. Omitted endpoints use the authored value; entrance
`from` defaults to `{opacity=0}`, and exit `to` defaults to `{opacity=0}`. Endpoints
are finite numeric snapshots. These custom declarations replace the preset's
property interpolation. Other styles reject endpoint tables. Text entrance
choreography remains under `Layercake.text_entrance`.

## Emphasis

`node:motion` accepts styles from `Layercake.motion.emphasis`; its `.styles` array
lists the five presets. Default duration is 0.7 seconds. All begin and end at the
authored pose. Repeated events can be scheduled on the same node.

| Style | Controls | Behavior |
|---|---|---|
| `pulse {}` | `amount=.12` (0–2), `cycles=1` | Enlarge briefly, then return. |
| `shake {}` | `x=12`, `y=3` (0–256 pixels), `cycles=6` | Shake with an envelope that eases back to rest. |
| `bounce {}` | `height=24` (0–512 pixels), `bounces=2` | Bounce upward and return to the authored position. |
| `flash {}` | `opacity=.2` (0–1), `cycles=3` | Briefly lower opacity in pulses, then restore it. |
| `spotlight {}` | `radius=16` (0–256 pixels), `strength=.65` (0–1), `color='#FFF1A0'` | Add a temporary halo after the authored effect stack. |

Cycle/bounce counts are integers from 1 to 32. Spotlight preserves the existing
effects array and removes its halo after completion. Leave space for the halo
inside an isolated group's bounds.

## Continuous motion

`node:motion` accepts styles from `Layercake.motion.loop`; its `.styles` array lists
the five presets. Default period is 3 seconds. An optional `duration` limits the
motion. `phase` is a cycle offset, default zero.

| Style | Controls | Behavior |
|---|---|---|
| `float {}` | `x=0`, `y=12` pixels, `phase=0` | Oscillate around the authored position. |
| `breathe {}` | `amount=.04` (0–2), `phase=0` | Smoothly grow and return once per period. |
| `orbit {}` | `radius_x=24`, `radius_y=24` (0–4096 pixels), `phase=0` | Follow an ellipse; the authored position is its starting point. |
| `sway {}` | `angle=4` (0–180°), `phase=0` | Rotate back and forth around the anchor. |
| `scroll {}` | `x=160`, `y=0` pixels, `phase=0` | Translate by this distance each period, then wrap the offset. |

Scroll moves the authored content; use repeated content inside a viewport clip
for a seamless ticker. Float, breathe, and sway start at the authored pose when
phase is zero. Orbit always starts at the authored position. Nonzero phase can
choose an initial pose for the other loops.

## Layout, media and annotation styles

See [presentation styles](presentation-styles.md) for layout reflow/reordering,
media cameras/sequences/parallax, and precise or seeded hand-drawn annotations.
These use the same `:motion` records, batches, named cues and scene clocks.

## Morphing, assembly and particle presets

See [construction styles](construction-styles.md) for native shape/SVG morphing,
logo assembly, staggered pieces, connecting paths, self-building diagrams and
seven bounded particle choreographies, including soft smoke plumes. These also
use `:motion`, named cues, scene clocks and deterministic seeking. Particle fields
can declare their initial `style`, `at` or `cue`, and `duration` directly in
`scene:particles {}`. Set `count` in the preset; the initial pool sizes itself to
that count unless you reserve a larger `capacity`. Particle constructors live in
`Layercake.particles`; [custom particles](particles.md) add shaped emitters,
weighted images and Lua appearance/sampling hooks.
