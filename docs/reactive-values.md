# Reactive values

`Layercake.state` supplies timeline values directly to node properties, including
shader parameters. Bindings are sampled on each rendered frame; the renderer
sends property changes only when resolved values change.

```lua
local width = Layercake.state(100)
width:set {
  240,
  at = Layercake.seconds(1),
  duration = Layercake.seconds(0.4),
}
scene:rectangle {width=width, height=40}
```

Use `:get()` or a zero-argument call such as `width()` to read the value at the
current scene time. During setup these return the initial value; declaring a
future change does not mutate it. `width = 240` only reassigns a Lua variable.

## Scheduled setters

Declare every state change during setup. Supply one positional value **or**
`value=...`, and exactly one of `at` or `cue`:

```lua
local count = Layercake.state(10)
count:set {200, at=Layercake.seconds(5)}
count:set {
  value = 300,
  at = Layercake.seconds(6),
  duration = Layercake.seconds(0.8),
  easing = "out_cubic",
}
```

`duration` defaults to **zero**: the new value applies exactly at its start time
and holds. A positive duration animates from the value at that time. The default
easing is `out_cubic`; named curves, CSS cubic-bezier strings, and pure easing
functions work. Bare numeric `at` and `duration` values are fractions of the
state's owning scene duration; use `Layercake.seconds(n)` for fixed seconds.

Instant changes accept numbers, strings, booleans, and concrete tables, including
changes of type or table shape. Animated changes require finite numbers or
nonempty nested numeric tables with matching shapes at their chronological start.
Values must be concrete: use derived values for reactive calculations. Initial
and scheduled tables are copied, so later changes to the caller's tables do not
alter the timeline. Nil values, extra positional values, unknown options,
negative timing, and specifying both value forms are rejected. `false` and `0`
are valid values in either form.

A one-argument call is shorthand for this same setter:

```lua
count {200, at=Layercake.seconds(5)}
count {value=300, cue=reveal, duration=Layercake.seconds(0.8)}
print(count()) -- current value, not a reactive binding
```

A bare `count(200)` or `count:set(200)` is no longer supported. Calling with
explicit nil is a rejected setter, not a getter. The former `:to` and
`Layercake.state.animated` APIs have been removed; ordinary `Layercake.state`
supports both instant and animated changes through `:set`.

Changes are sorted by start time. An interrupting change starts from the
interpolated value at its start; repeating the same target restarts its duration.
Changes with identical start times apply in declaration order. Shape validation
uses chronological predecessors, so declarations may be written out of order.
The compiled segments are found by binary search during sampling. Relative
timings recompile when composition duration changes.

## Ownership and seeking

Create `Layercake.state(value)` inside scene setup. In `Layercake.edit`, each
scene's `build` callback owns its local state. In plain `Layercake.composition`,
the root `setup` owns it. Descendant sequences can use ancestor state; sibling
scenes cannot read, schedule, or bind each other's local state.

Use `Layercake.state.global(value)` for timeline data shared across scenes.
It can be declared outside setup and is adopted by the first composition that
uses it. It is shared across that composition's scenes, not across separate
compositions or renders. Its clock and relative timing use the entire composition.
Use scene cues to schedule global changes at a scene-relative moment.

For a sequence with its own state and animation clock, use scoped setup:

```lua
local total = Layercake.state.global(0)
return Layercake.composition {
  fps=60, duration_in_frames=600,
  setup=function(root)
    root:sequence {
      start=2, duration=4,
      setup=function(scene)
        local count = Layercake.state(0)
        local reveal = scene:cue {at=Layercake.seconds(1)}
        count:set {10, cue=reveal}
        total:set {10, cue=reveal} -- composition time 3 seconds
        scene:text {text="Count: " .. count}
        scene:rectangle {width=Layercake.state.tween(0, 300, 0.5), height=4}
      end,
    }
  end,
}
```

`sequence:setup(function(scene) ... end)` is also supported. A returned function
is registered as that sequence's frame callback. State cells and changes must
be declared during setup (global cells may also be constructed at module scope).
State setters in frame callbacks are rejected. Pure animated helpers and derived
values may be created during scene evaluation. Local state and helpers declared
outside setup/evaluation report an error; use global state for module-level data.

State values and helpers retain the clock of their creation scope. An expression
created in root setup and attached to a child still uses root time. Creating it
in the child's scoped setup uses child time. Pure derived values retain their
creation scope and read dependencies using those dependencies' own clocks.

Every render evaluates only the requested frame. First-time late seeks, backward
seeks, repeated requests, and fractional samples use the same timeline sampling.
There is no mutable-state replay, checkpoint cache, or per-frame state history.
Constant states and globals also sample directly. Setup runs once at time zero,
even when the first requested frame is near the end.

Ordinary Lua closure variables, random generators, external side effects, and
node-property mutations are not restored or replayed. Keep frame callbacks pure:
calculate properties from the supplied time or timeline values. Rendering,
video decoding, and expensive shaders can still affect seeking speed.

## Shared cues and element appearance

A shared cue synchronizes an element's appearance and a state change:

```lua
local reveal = scene:cue {
  name = "Reveal", -- optional Preview marker
  at = Layercake.seconds(2),
}
local count = Layercake.state(10)
local text = scene:text {text="Hello"}
text:motion {style=Layercake.motion.entrance.fade {}, cue=reveal, duration=Layercake.seconds(0.5)}
count:set {200, cue=reveal, duration=Layercake.seconds(0.8)}
scene:text {text="Count: " .. count}
```

Changing the cue's declaration moves both animations together. Cue references
are opaque timing values, not callbacks or runtime events. They retain the clock
and duration of their declaring scene and may be shared across sequences in the
same composition. Times convert into the consuming state's clock using nested
sequence `time_origin`. A cue from another composition is rejected.

`scene:cue {at=..., name=...}` works on the root scene or a sequence. Bare numeric
`at` values are fractions of that scene's duration; `Layercake.seconds(n)` uses
seconds. Cue times must be inside their declaring scene. A named cue on a
sequence supplies its local time to property tracks. Tracks and `sequence:enter` also accept
a shared cue reference as `at` (`enter` accepts `cue` too). Their existing bare
numeric times and durations remain seconds.

`Layercake.motion.entrance.fade {}` fades from opacity 0 to the element's authored opacity
(or 1), over 0.5 seconds with `out_cubic` easing. It works on text and other child
elements and accepts `at`, custom numeric `from`/`to` tables, `duration`, and
`easing`:

```lua
text:motion {
  style = Layercake.motion.entrance.fade {},
  at = Layercake.seconds(2),
  duration = Layercake.seconds(0.5),
  from = {opacity=0, y=120},
  to = {opacity=1, y=100},
}
count:set {
  value = 200,
  cue = text:cue("entrance:start"),
  duration = Layercake.seconds(0.8),
}
```

Declare `:motion` before retrieving `entrance:start` or `entrance:end`.
Reusable [element motion styles](motion-styles.md) provide entrances, exits,
emphasis events, and loops through one `:motion` method, accepting either a single
declaration or an array. An element can enter and exit repeatedly. A motion
creates reactive bindings; a later plain node `:set` on those properties replaces
them. Node setters keep their existing property-table syntax. `at` and `cue` are
mutually exclusive; omitted motion timing starts at local scene time zero.

`Layercake.seconds(n)` lives directly on `Layercake`; the former
`Layercake.state.seconds` method has been removed. It produces an explicit timing
value. `Layercake.animation.seconds(frames, fps)` remains the separate
frames-to-seconds conversion helper.

## Animation without frame callbacks

```lua
local breath = Layercake.state.bounce(0.8, 1.6, 0.2)
scene:rectangle {width=100*breath, height=40}
scene:shader {
  source=Layercake.bg.ink_weather {glow=breath},
  width=1920, height=1080,
}
```

The whole outward-and-return cycle occupies 20% of the scene duration,
so it repeats five times. `bounce` is an alias for `ping_pong`; it is not
a physical bouncing easing curve.

Numeric `at`, `duration`, and `period` values are **fractions of the
owning scene's duration**. Use `Layercake.seconds(n)` for fixed seconds.
Fractional timing requires `duration_in_frames` on the composition or a
sequence with a duration.

```lua
scene:text {
  text="Hello",
  y=Layercake.state.oscillate {center=180, amplitude=8, period=Layercake.seconds(3)},
  opacity=Layercake.state.tween {from=0, to=1, at=0.1, duration=0.15, easing="out_cubic"},
}
```

| Helper | Behavior |
| --- | --- |
| `Layercake.state.tween(from, to, duration)` | Moves once, then holds. Default duration: 0.2. |
| `Layercake.state.progress {at=0, duration=1}` | Clamped progress from 0 to 1; defaults to the whole scene. |
| `Layercake.state.ping_pong(from, to, period)` | Repeated outward-and-return motion. Default period: 0.2. |
| `Layercake.state.bounce(...)` | Alias for `ping_pong`. |
| `Layercake.state.bump(from, to, duration)` | One smooth outward-and-return motion, then holds at `from`. |
| `Layercake.state.oscillate {center=0, amplitude=1, period=0.2}` | Sine motion, beginning at the center moving upward. Also accepts `from` and `to`. |
| `Layercake.state.ramp {from=0, rate=1, at=0}` | Steady movement. Rate is units per second, useful for rotation. |
| `Layercake.state.pulse {from=0, to=1, period=0.2, duty=0.5}` | Repeating on/off value; begins at `to`. |
| `Layercake.state.noise {center=0, amplitude=1, frequency=1, seed="state", octaves=2}` | Deterministic smooth random movement. Frequency is per second. |
| `Layercake.state.time()` | Scene time in seconds. |

`tween`, `ping_pong`, and `bump` also accept a table with `from`, `to`,
`at`, and `duration` (`period` for looping motion). `tween`, `progress`,
`ping_pong` (and `bounce`) and `bump` accept existing Layercake
easing names or functions.
Looping helpers accept `phase` in cycles; 0.25 offsets the motion by a quarter
cycle. Before `at`, they hold their starting phase.

## Easing for bumps

Omitting `easing` preserves the original sine motion. An explicit easing shapes
normalized distance from `from` to `to`, mirrored on the return. The peak stays
at half the duration; the value returns to `from` when the duration ends.
`easing="linear"` produces straight ramps in both directions.
Custom curves should map 0 to 0 and 1 to 1 to preserve endpoints and continuity.
`oscillate` retains its fixed sine wave and does not accept custom easing.

```lua
local press = Layercake.state.bump {
  from=0, to=14, duration=Layercake.seconds(.4), easing="out_cubic",
}
local emphasis = Layercake.state.bump {
  from=1, to=1.2, duration=0.2,
  easing=function(t) return t*t end,
}
```

Built-in easing families each have `in_`, `out_`, and `in_out_` variants:
`quad`, `cubic`, `quart`, `quint`, `sine`, `circ`, `expo`, `back`, `elastic`,
and `bounce`. For example: `in_quint`, `out_elastic`, `in_out_bounce`.
`linear` and `smoothstep` are also available (32 curves total).
The functions are available through `Layercake.animation.easing` and work
wherever an easing name is accepted, including state helpers and animation tracks.

`back` briefly moves past an endpoint; `elastic` overshoots and oscillates;
`bounce` makes several rebounds while staying within the endpoint range.
Overshoot is preserved, so these curves can produce values beyond `from` and `to`.
Use bounded curves when the target property requires a restricted range.
These are fixed standard curves; strength, period, and bounce count are not options.

## CSS cubic-bezier curves

Paste the CSS function as an easing string:

```lua
local width = Layercake.state.tween {
  from=100, to=300, duration=0.2,
  easing="cubic-bezier(0.25, 0.1, 0.25, 1)",
}
```

Or create a reusable Lua function:

```lua
local curve = Layercake.animation.cubic_bezier(0.25, 0.1, 0.25, 1)
local press = Layercake.state.bump {from=1, to=1.2, duration=0.2, easing=curve}
```

CSS keywords `ease`, `ease-in`, `ease-out`, and `ease-in-out` also work.
These follow the [CSS easing specification](https://www.w3.org/TR/css-easing-1/#cubic-bezier-easing-functions):
x control points must be within `[0,1]`; y control points may overshoot.
All four numbers must be finite. Evaluation solves the curve's x coordinate
for input progress, and direct function calls outside `[0,1]` use endpoint tangents.
Strings accept decimal or exponent notation and are parsed once per unique string.
Pass just the function value, without a CSS property name or trailing semicolon.
CSS expressions such as `var()` and `calc()` are not supported.
The shared easing resolver supports these strings in state helpers, property
tracks, and entrances wherever named curves are accepted. `oscillate` remains
its fixed sine wave.

## Shared values and derived values

Arithmetic with `+`, `-`, `*`, `/`, `^`, `%`, `//`, and unary `-` preserves bindings.
Concatenation with `..`, length with `#`, and field/index access also preserve bindings.
Use `:map(fn)` to transform one value, or `Layercake.state.derived(fn)` for
calculations using several values. Ordinary Lua `math.sin(value)` and comparisons
do not unwrap reactive values automatically.

```lua
local progress = Layercake.state.progress()
scene:rectangle {width=progress*600, height=4}
scene:text {
  text=progress:map(function(p) return string.format("%d%%", p*100) end),
}
local size = Layercake.state.derived(function() return 20 + progress:get()^2*80 end)
```

```lua
local count = Layercake.state(10)
scene:text {text="Count: " .. count}
scene:rectangle {width=count^2, height=count//3, rotation=count%360}

local position = Layercake.state {x=10, y=20}
scene:rectangle {x=position.x, y=position.y, width=20, height=20}
position:set {value={x=40, y=60}, at=Layercake.seconds(1)} -- fields follow the scheduled value

print(count())       -- shorthand for count:get(); reads a snapshot
count {25, at=Layercake.seconds(1)} -- shorthand for :set; returns count
print(tostring(count)) -- current value as a plain string, not a binding
```

`#state` produces a reactive length: strings use Lua's byte length, and tables
use Lua's sequence length (avoid holes). Nested access such as `position.point.x`
and `color[1]` creates read-only derived bindings. Replace the parent table to
update its fields; assigning `position.x = 40` is not a supported state update.
State method names (`get`, `set`, `map`) and metamethod names are reserved for
field access. Use `record:map(function(v) return v.get end)` for a colliding key.
Internal storage names such as `value` and `sample` are ordinary accessible fields.
Calling a derived value with an argument fails, just like its `:set` method.
An explicit `nil` argument is a setter call and is rejected; only a call without
arguments reads the value.

Derived callbacks should be pure. Cyclic dependencies and nonfinite resolved
numbers are rejected. ShaderToy uniform types remain fixed after compilation.

Bindings can appear inside property tables, including shader uniforms and
numeric vectors. `shader:set_params` preserves other parameter bindings.
Setting a property to a plain value replaces its binding; `:unset` removes it.
For built-in shaders, the full `:set {uniforms=...}` retains its existing
replacement semantics.

Animated values use their creation scene's clock and duration. Descendants can
consume them without changing that clock. See ownership and seeking above for
direct timeline sampling.
The existing `:animate` and frame callback APIs remain available. Avoid
driving the same property with both a binding and a property track; the
property setter replaces its binding.
