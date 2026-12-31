# Text selectors

Text selectors apply animator properties to characters, words, or rendered
lines. Ranges use unit boundaries: `0–1` selects the first unit, `1–2` the
second. For a single unit, use the one-based shorthand `selector = 2`.

For timed highlighting, assign timestamps directly to `selector`:

```lua
scene:text {
  text = 'Readable captions follow\nevery spoken word.',
  selector_unit = 'word',
  selector = {
    .4, 1.05, 1.6, 2.3, 2.7, 3.5, 4.3,
    4.7, 4.82, 4.94, 5.1, 5.3, 5.52, 6.2,
  },
  animate_background_color = '#ef393b',
  selector_background_transition = 'move', -- or 'fade'
}
```

The timestamps select each rendered unit in order, then clear, then repeat.
For six words, the seventh timestamp clears and the eighth selects the first
word again. Selection holds between timestamps and after the final timestamp.
Before the first timestamp, nothing is selected. The cycle uses the actual
rendered count, including wrapping and `max_lines`.

All three table forms are supported:

```lua
-- Sequential timestamps: advance through units, clear, repeat.
selector = { .4, 1.05, 1.6 }

-- Explicit units: each key names a unit; key 0 clears.
selector = { [1] = .4, [2] = 1.05, [3] = 1.6, [0] = 4.3 }

-- Repeated selections: a unit can have several timestamps.
-- Single timestamps and timestamp arrays can be mixed.
selector = {
  [1] = { .4, 4.7 },
  [2] = { 1.05, 4.82 },
  [3] = 1.6,
  [0] = { 4.3, 6.2 },
}
```

Lua numeric keys require brackets: `[1] = .4`. A dense table with keys `1..N`
and one timestamp per key is identical to the sequential list form, including
its cycling behavior. Sparse keys, key `0`, or timestamp arrays use explicit
unit selection instead. Explicit entries are ordered by time; they hold until
another entry selects a different unit or clears it.

Timestamps are non-negative seconds on the owning scene's clock;
`Layercake.seconds(...)` is also accepted. Sequential timestamps must increase
strictly. Explicit schedules cannot select different units at the same timestamp.
Schedules support the same animator properties, fade/move backgrounds, local
sequence clocks, and independent or backward seeks as reactive selectors.
Use `:set {selector = 2}` to replace a schedule with a static selection, or
`:unset('selector')` to return to range selection.

Existing numeric and reactive selectors remain available:

```lua
local word = Layercake.state(1)
word:set {value = 2, at = Layercake.seconds(0.5)}
word:set {value = 3, at = Layercake.seconds(0.9)}
word:set {value = 0, at = Layercake.seconds(1.4)}

scene:text {
  text = 'Make every word', width = 600,
  color = '#ffffff',
  selector_unit = 'word',
  selector = word,
  -- For word > 0: selector_start = word - 1, selector_end = word
  animate_background_color = '#ef393b',
  animate_background_radius = 8,
  selector_background_transition = 'move', -- or 'fade'
  selector_background_duration = 0.18, -- seconds
}
```

The full sentence stays visible. Its highlight follows the first, second, then
third word, before fading away when `selector` becomes `0`. Use a timestamp
schedule for speech synchronization, or state when selection needs other logic.

| Property | Default | Meaning |
|---|---|---|
| `selector_unit` | Unset; `'word'` when shorthand is supplied | `'character'`, `'word'`, or `'line'` |
| `selector` | Unset | One-based unit number, reactive number, or timestamp schedule; overrides range fields |
| `selector_start` | `0` | Start boundary in units |
| `selector_end` | Rendered unit count | End boundary in units |
| `selector_offset` | `0` | Shifts the range; wraps around the unit count |
| `selector_smoothness` | `0` | Combined width, in units, of the two edge blend regions |

Characters are grapheme clusters, so a combining mark stays with its character.
Words are separated by whitespace, with punctuation attached. Lines include
automatic wrapping. Units have equal selector width regardless of their visual
width; selection is evaluated at each unit's center.

Equal range endpoints select nothing. A range at least as wide as the unit count
selects everything. Start greater than end wraps: with four words, `3–1` selects
the fourth and first words. Negative offsets wrap too. An out-of-range shorthand
selects nothing; fractional shorthand values blend adjacent units. Use
`:unset('selector')` to return to range selection.

## Selected-unit backgrounds

| Property | Default | Meaning |
|---|---|---|
| `animate_background_color` | Transparent | Selected-unit fill color, including alpha |
| `animate_background_radius` | `8` | Corner radius in pixels; `0` gives square corners |
| `animate_background_padding_x` | `8` | Horizontal padding in pixels |
| `animate_background_padding_y` | `4` | Vertical padding in pixels |
| `selector_background_transition` | `'fade'` | `'fade'` or `'move'` |
| `selector_background_duration` | `0.18` | Transition duration in seconds; `0` snaps |

`fade` fades the old units out while the new units fade in. `move` keeps one
rounded box and moves and resizes it to the next selection, including across
wrapped lines. Selecting a range in move mode encloses the whole selected range.
Clearing the selection fades the remaining box away. Static selection is visible
immediately.

Automatic transitions sample timestamp schedules and authored reactive selector
bindings over the recent timeline. Scheduled timestamps and sequence-local clocks work when rendering
frames independently, in order, or after seeking backward. Rapid changes blend
the recent selections so an interrupted move continues smoothly. Assigning
concrete values from a frame callback updates immediately; use scheduled state
or timestamp schedules for automatic transitions. Background style properties
can also be reactive.

Backgrounds use the actual rendered unit bounds and sit behind the glyphs, above
any [joined text background](text-backgrounds.md). Padding and rounding also work
when the text wraps. Overlapping padded fills use the strongest selection alpha,
so translucent backgrounds keep their color as highlights crossfade. Software
and Vulkan share the same geometry.

## Smoothness

At `0`, every selected unit receives the full animator effect. Positive
smoothness blends the effect from zero at the range boundaries toward full
strength inside. Half the value is used at each edge: `2` creates a one-unit
blend region at both ends. Units outside the range stay unchanged.
If the two regions overlap, the selection may never reach full strength.
Selecting the full range gives every unit full strength.

The blend applies to each whole unit: a word receives one color or transform.
Animating the selector range or offset moves this blend through the text over
time. Smoothness controls spatial selection strength; background duration
controls the time taken to fade or move after the selected unit changes.
For highlighting exactly the current spoken word, use smoothness `0`.

Animator properties include `animate_color`, `animate_opacity`, `animate_scale`,
`animate_rotation`, `animate_x`, `animate_y`, and `animate_tracking`. Normal node
properties provide their unselected values. A [joined text background](text-backgrounds.md)
stays attached to the original line layout while the glyphs animate.

To migrate older normalized `0–1` selectors, multiply ranges, offsets, and
smoothness by the unit count. For older `0–100` selectors, multiply by the unit
count and divide by `100`.
