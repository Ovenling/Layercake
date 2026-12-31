# Instrument components

These are native retained builders exposed as `Layercake.components.<name>(parent, options)` and `scene.add:<name>(options)`. All use ordinary shapes and text; their geometry works in the software and Vulkan scene paths. Values are authored: none reads system time, sensors, battery state or device orientation.

All return `root`, stable `parts` and `:set_state(patch)`. Content/status options below accept Layercake state values/expressions. Patches merge transactionally: invalid values throw and leave prior bindings intact. All numbers must be finite. Common construction options are `x=0`, `y=0`, `opacity`, `name`, `width`, `height`. Width/height and explicitly marked structural options cannot change through `set_state`. Set `root` properties directly for animated placement. Colors follow the component theme; construction-only face styling is noted below.

```lua
local M = Layercake
local seconds = M.state.tween {
  from=10*3600, to=11*3600, duration=M.seconds(5), easing='linear'
}
scene.add:analog_clock {seconds=seconds,show_seconds=false}
```

## `analog_clock`

Defaults: `width=220`, `height=220`; both must exceed 40. The circular face fits the smaller bound. Reactive `seconds=0` is authored seconds since any chosen midnight and wraps over 12 hours, including negative values. All three hands are continuous: hours include minutes/seconds, and minutes include seconds. `show_seconds=true` can be set to `false` to hide the second hand. For real-time playback, use `seconds=Layercake.state.derived(function(ctx) return start_seconds+ctx.time end)`; the component imposes no playback speed. `hand_color=theme.foreground`, `second_color=theme.accent`. `face_color=theme.surface` is construction-only. Parts: `face`, `ticks[1..60]` clockwise from twelve, `numbers[1..12]`, `hour`, `minute`, `second`, `hub`. The hand path's endpoint changes directly from the sampled authored value.

## `thermometer`

Defaults: `width=140`, `height=280`, reactive `value=20`, `min=-20`, `max=50`, `unit='°C'`, `decimals=0`, `color=theme.accent`. Width must exceed 80 and height 100. `max > min`; value must lie within the domain. Units are display text (at most 16 UTF-8 bytes); no conversion is performed. Decimals is an integer 0–3. Five ticks include the domain endpoints. Parts: `tube`, `fill`, `bulb`, `ticks[1..5]`, `labels[1..5]` bottom to top, `value`. The liquid fill height maps the domain linearly; the bulb is always visible.

## `battery_indicator`

Defaults: `width=260`, `height=110`, structural `segments=5` (1–32). Width must be at least 120 and height must exceed 60, with enough width for positive segment widths after padding and gaps. Reactive `charge=1` must be 0–1; `charging=false` shows a crisp native vector lightning shape when true, with separate space beside the percentage. `color` defaults to theme.error at charge ≤20%, otherwise theme.accent; `inactive_color=theme.surface_alt`. Complete segments light fully, the next segment lights fractionally via opacity, and empty segments use the inactive color. This is an authored indicator, without an implicit charging animation. Parts: `body`, `terminal`, `segments[i]`, `value` (rounded percentage), `charging`.

## `compass`

Defaults: `width=240`, `height=240`; both exceed 70. Reactive `heading=0` accepts any finite degrees, normalizes modulo 360, and rotates the needle clockwise from north. The cardinals stay fixed: north at top, east at right. This is a heading pointer, not a rotating compass card. `needle_color=theme.accent`, `tail_color=theme.muted`. `face_color=theme.surface` is construction-only. Parts: `face`, `ticks[1..32]`, `cardinals[1..4]` (`N,E,S,W`), `needle`, `tail`, `hub`, `value` (rounded three-digit heading).

## `segmented_display`

Defaults: `width=420`, `height=120`, structural `digits=6` (1–32). Width and height must exceed 20. Reactive `value='0'` accepts a number or string (at most 128 bytes). Numbers use fixed `decimals=0` (integer 0–8). Strings preserve authored digits and spaces, permit a leading minus and a single decimal after a digit. Examples: `'-12.3'`, `'007'`, `'  42'`. Scientific notation and letters are rejected. Each non-decimal character consumes one slot, including minus/spaces; overflow throws. Values align to the right and vacant slots stay dim. `color=theme.accent`, `inactive_color=theme.surface_alt` are reactive.

Parts: `digits[i].segments[1..7]` in standard `a,b,c,d,e,f,g` order (top, upper right, lower right, bottom, lower left, upper left, middle), and `digits[i].decimal`. Digits and decimal nodes remain allocated across all value changes. Decimal points occupy a dedicated dot alongside their preceding character and do not consume a slot.
