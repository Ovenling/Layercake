# Interaction props

Three retained native components demonstrate touch, keyboard input, and voice
notes. They use editable paths, shapes, and text and work with both
software and Vulkan rendering. Each constructor is available through
`Layercake.components`, themed factories, and `scene.add`.

All three return `root`, `parts`, `layout`, `set_state`, and bound `add`.
The root contains a canvas-sized `parts.content` clip. Geometry is reconstructed
from the parent's local clock; repeated and reverse seeks preserve native parts.

## Shared options

`x`, `y`, `opacity`, `name`, `width`, `height`, `font_size` (default 16),
`font_family`, and `font_weight` follow the component conventions. Canvas size and
font configuration are fixed after setup. Width and height are limited to 4096.
All coordinates and times must be finite.

`at=.5` starts the animation in local seconds. `duration=4` controls its length;
`progress` optionally overrides time with a value from 0 to 1. `at` accepts
0–86400 and `duration` accepts .001–86400. A completed animation holds its final
state. `title` and these colors are reactive: `color`, `muted_color`, `accent`,
`surface_color`, `secondary_color`, and `border_color`. Their defaults come from
the component theme. Additional styling is described below.

Structural schedules and inputs are copied at setup. `set_state` can change
styling, labels, timing, and progress while fixed fields retain their original
values. Invalid construction is rejected before native nodes are attached;
invalid patches leave the prior state intact. Unknown options are rejected.

## Gesture demonstrator

```lua
local gesture = scene.add:gesture_demonstrator {
  width=640, height=420, duration=5,
  kind="pinch", distance=.6, to_distance=.18,
  title="Zoom with two fingers", accent="#8BE2CB",
}
```

The default canvas is 640×420, with a 280×240 minimum. With no gesture input it
shows swipe, pinch, rotate, and two-finger drag in four equal intervals.
`kind` selects one gesture for the entire duration: `"swipe"`, `"pinch"`,
`"rotate"`, or `"two_finger_drag"`.

For a sequence, supply `gestures` instead of `kind`:

```lua
gestures = {
  {kind="swipe", at=0, duration=2, from={.2,.5}, to={.8,.5}},
  {kind="rotate", at=2.2, duration=2, center={.5,.5}, angle=120},
}
```

The dense array accepts 0–64 nonoverlapping records ordered by `at`. Every
interval must fit within the component duration. Event `at` is relative to the
component's `at`. An empty array displays an idle demonstration area.
Coordinates are normalized to the inset touch area. Per-gesture defaults are:

| Option | Default | Meaning |
| --- | --- | --- |
| `from`, `to` | `{.22,.52}`, `{.78,.52}` | Swipe or drag endpoints; each coordinate 0–1. |
| `center` | `{.5,.5}` | Pinch or rotate center. |
| `distance`, `to_distance` | `.5`, `.18` | Starting/ending finger separation; .02–1. |
| `start_angle`, `angle` | `-60`, `120` | Initial angle and rotation sweep, in degrees; -360–360. |

These fields may be supplied at the component level when `kind` is used.
Schedules and gesture geometry are fixed after setup. `contact_radius` defaults
to 3.5% of the smaller canvas dimension, capped at 48 pixels, and accepts 2–48 pixels. `show_trails`
and `show_grid` default to true. A contact is down from 8% to 88% of its interval;
motion runs from 12% to 78%, followed by a visible release ring. Trajectories
persist through the final hold. The target card visibly follows the gesture.
For pinches, its scale follows the ratio of current to starting finger
separation; expanding and stationary fingers expand and preserve the artwork
respectively. Large expansions are capped to keep the target inside the board.

`parts` exposes `background`, `board`, `grid`, `target`, `target_card`,
`target_art`, `contacts[1..2]`, `rings[1..2]`, `trails[1..2]`, `guides[1..2]`,
`title`, `counter`, `status`, `track`, and `progress`.

## Keyboard visualizer

```lua
local keyboard = scene.add:keyboard_visualizer {
  layout="iso", duration=4,
  presses={
    {at=.5, duration=1.5, "Control"},
    {at=1, "C"},
    {at=2.5, "Control", "V"},
  },
  labels={Meta="Super", RightMeta="Super"},
  key_colors={Enter="#304966"},
  active_color="#A8C6FF",
}
```

`layout` selects a fixed physical arrangement:

| Layout | Keys | Default canvas | Minimum canvas | Arrangement |
| --- | ---: | --- | --- | --- |
| `"tkl"` (default) | 87 | 880×390 | 480×220 | ANSI tenkeyless, including function, system, navigation, and arrow keys. |
| `"full"` | 104 | 1080×390 | 600×220 | ANSI full size with a 17-key numpad. |
| `"iso_tkl"` | 87 | 880×390 | 480×220 | Six-sided, two-row Enter with a full-width left Shift. |
| `"iso"` | 104 | 1080×390 | 600×220 | Six-sided Enter, full-width left Shift, and a 17-key numpad. |
| `"compact"` | 61 | 720×320 | 360×190 | Five ANSI rows, with Escape replacing the backtick key and no separate function/navigation clusters. |
| `"split"` | 62 | 920×430 | 540×260 | Two separated, oppositely angled halves with staggered columns and four thumb keys on each side. |

F12 and Backspace share the same right edge on the four conventional layouts.
Numpad Enter and plus span two rows; numpad zero spans two columns. Split
retains every ANSI alphanumeric/modifier key and adds Escape. Its left thumb
cluster contains the backtick, minus, equals, and Space keys; the right contains
the two bracket keys, Menu, and Enter. Layout and canvas dimensions
are fixed after setup.

`presses` is a fixed dense array of 0–128 records ordered by `at`. Every record
has required `at`, optional positive `duration` (default .3 seconds), and 1–16
distinct key strings as its positional entries. Events may overlap;
a key stays down while any of its intervals is active. Intervals are inclusive
at the start and exclusive at the end, and must fit the component duration.
An event at zero waits for the component's `at`; an explicit `progress` override
selects the authored pose independently of that start time.
The default schedule demonstrates Ctrl+C followed by Ctrl+V. Empty `presses`
keeps all keys released. The status puts modifiers before ordinary keys.

To hold Control before pressing C, give them separate intervals, as in the
example above: Control is down from .5 to 2 seconds and C from 1 to 1.3 seconds.
These times are relative to the component's own `at`. Keys in the same record
share the same start and duration.

Key names describe the keys directly:

| Group | IDs |
| --- | --- |
| Letters/numbers | `A`–`Z`, `0`–`9` (all strings) |
| Function/system | `Escape`, `F1`–`F12`, `PrintScreen`, `ScrollLock`, `Pause` |
| Punctuation | `backtick`, `minus`, `equals`, `left_bracket`, `right_bracket`, `backslash`, `semicolon`, `apostrophe`, `comma`, `period`, `slash` |
| Editing | `Backspace`, `Tab`, `CapsLock`, `Enter`, `Space` |
| Modifiers | `Shift`, `RightShift`, `Control`, `RightControl`, `Alt`, `RightAlt`, `Meta`, `RightMeta`, `Menu` |
| Navigation | `Insert`, `Home`, `PageUp`, `Delete`, `End`, `PageDown`, `Up`, `Left`, `Down`, `Right` |

The table above describes the ANSI tenkeyless inventory. Full-size layouts add
`NumLock`, `NumpadDivide`, `NumpadMultiply`, `NumpadMinus`, `NumpadPlus`,
`NumpadEnter`, `NumpadDecimal`, and `Numpad0`–`Numpad9`. Compact and split omit the function/system and navigation
clusters described above; compact uses `Escape` instead of the backtick key, while
split has both. A key must exist in the selected layout to appear in `presses`,
`labels`, or `key_colors`; absent IDs are rejected before nodes are created.
`plus` is an accepted alias of `equals`, addressing the main equals/plus key.
Use `NumpadPlus` for the separate numpad key. For example,
`{at=.5, "Control", "plus"}` and `{at=1, "backslash"}` use ordinary word names.

Press records accept `at`, `duration`, and dense integer entries with the names
above. Duplicate keys, holes, and unknown fields are rejected. A press or
label/color map cannot address the same key through both `plus` and `equals`.

`labels` and `key_colors` are reactive maps from valid key IDs to text/colors.
`idle_color`, `active_color`, and `active_text_color` default to
`secondary_color` (theme `surface_alt` when absent), theme `accent`, and theme
`background`. Individual `key_colors` take precedence over the idle fallback.
An explicit `font_weight` applies to key labels, title, badge, and status;
without it, each retains its normal or pressed weight. `show_status=true`
controls the chord caption. Pressed keycaps lower slightly and change color.

`parts.keys[id]` contains `root`, `shadow`, `background`, and `label`.
`layout.kind` is the selected layout and `layout.key_order` is its ordered list
of unique IDs. `layout.keys[id]` provides the idle `x`, `y`, `width`, `height`,
`rotation`, and `shape` (`"rounded_rectangle"` or `"iso_enter"`). `points` are
key-local vertices; `corners` are the rotated vertices in component coordinates;
`bounds` contains their axis-aligned `x`, `y`, `width`, and `height`. ISO Enter
uses six vertices and a native `Path` for both its background and shadow. Other
keycaps use native rounded rectangles. The root rotates around the key center.
Other parts are `background`, `title`, `badge`, and `status`.

The public maps and `key_order` enumerate canonical names, including `equals`.
Lookups through `plus`, punctuation strings, and physical IDs still resolve to
the same handles without duplicating entries. Keycap labels retain their normal
symbols unless overridden through `labels`.

LuaCATS describes mixed records with named fields followed by an integer index:

```lua
---@class Layercake.KeyboardPress
---@field at number
---@field duration? number
---@field [integer] Layercake.KeyboardKey
```

The Layercake LuaLS addon supplies key-name suggestions inside positional
strings as well as named-field completion and invalid-key diagnostics. It
adds explicit indices only to LuaLS's virtual text; user files stay unchanged.
Standalone tables can use `---@type Layercake.KeyboardPress` or
`---@type Layercake.KeyboardPress[]`. Typed `<const>` locals work too.
Punctuation suggestions insert word names such as `backslash` and `apostrophe`
without requiring escaped strings.
Positional completion applies to literal-only key records. Records containing
computed keys retain ordinary type checking without a virtual rewrite, preserving
their implicit indices and any final multi-return expression.

## Voice note

```lua
scene.add:voice_note {
  layout="card", speaker="Maya Chen", initials="MC", total_seconds=18,
  transcript="The little details are what make it feel human.",
  samples={0,.3,-.6,.9,-.5,.2,0}, count=72,
  at=.5, duration=6,
}
```

`layout` selects one of four fixed arrangements. Each preserves the avatar,
speaker, play/pause control, waveform, playhead, elapsed and total clocks, and
optional transcript as editable native parts.

| Layout | Default canvas | Minimum canvas | Transcript default | Arrangement |
| --- | --- | --- | --- | --- |
| `"card"` (default) | 640×280 | 320×180 | Visible, 2 lines | Spacious horizontal card. |
| `"compact"` | 520×180 | 300×150 | Hidden, 1 line when enabled | Tighter horizontal rows. |
| `"vertical"` | 300×440 | 220×320 | Visible, 3 lines | Centered speaker, waveform, and playback control. |
| `"minimal"` | 560×150 | 300×120 | Hidden, 1 line when enabled | A short inline player. |

Avatar initials are centered using visible glyph bounds, including descenders.
Long speaker/title text is fitted and truncated within its region; transcripts
fit the layout's line limit. Enabling a transcript preserves the dedicated
waveform and control regions, including at the minimum canvas size.

`count=72` fixes the number of waveform bars; 8–256 are supported. `samples` is a reactive dense
array of 0–65536 signed amplitudes in [-1,1]. Each bar uses the peak absolute
amplitude of its source interval; shorter inputs are repeated across adjacent
bars. Empty samples produce a silent flat envelope. Without source data, a
deterministic illustrative waveform is shown.

An audio-derived envelope can use the existing native analysis output:

```sh
layercake-analyze-audio recording.wav --output recording.analysis.json --fps 60
```

```lua
scene.add:voice_note {
  analysis="recording.analysis.json", channel="rms",
  speaker="Maya Chen", duration=6,
}
```

`analysis` is a fixed local JSON path or loaded table with positive `duration`
and a dense `frames` array. Each frame has strictly increasing `time`, plus
`rms` and/or `peak` amplitudes in [0,1]. Up to 65536 frames are accepted.
Missing RMS is zero; missing peak uses RMS. `channel` is `"rms"` (default) or
`"peak"`. The envelope is interpolated across the full recording. Analysis
timestamps mark interval starts, so the final frame's value is held through
`duration`; a recording shorter than one analysis frame still has a waveform. Choose
`samples` or `analysis`; they cannot be combined.

`total_seconds` sets the displayed source duration, defaulting to analysis
`duration` or 24 seconds. It accepts 0–86400. The playhead and elapsed time
advance together over the animation's `duration`; a six-second animation can
therefore summarize a longer voice note. `speaker="Alex Morgan"`, the speaker's
first character as `initials`, and a short example `transcript` are the default
content. `show_transcript` follows the layout defaults above; `show_playhead`
defaults to true. `played_color`
and `unplayed_color` default to theme accent and border.

This component is silent: it does not read PCM, play the recording, or attach an
audio track. Analysis is derived from a file by the native command above. Add
the original source to the composition's `audio` separately when sound is
wanted; use matching timing if playback must stay synchronized.

`parts` exposes `background`, `bars`, `playhead`, `avatar`, `button`, `play`,
`pause`, `title`, `speaker`, `initials`, `elapsed`, `total`, and `transcript`.
`layout.kind` identifies the arrangement. `layout.regions` exposes the avatar,
button, waveform, and each text region as `x`, `y`, `width`, and `height`;
`layout.waveform`, `layout.avatar`, and `layout.button` are direct aliases.
Layout, canvas dimensions, bar count, and analysis data are fixed after setup.
