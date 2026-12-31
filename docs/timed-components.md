# Captions and sequence diagrams

`Layercake.components.caption_track` and `sequence_diagram` create ordinary
native nodes. Both return a component with `root`, `parts`, and
`:set_state { ... }`. Inputs can contain animated state or derived values.
The component samples the current time directly, so seeking backwards gives
the same result as playing forwards. In a sequence, timing uses the sequence's
local clock. Set `time` to supply a reactive clock, or `time_offset` to subtract
an offset from that clock. Times are seconds.

Use `Layercake.components.with_theme { ... }` for shared colors and fonts.
`x`, `y`, `width`, `height`, and root `opacity` follow the component conventions;
the initial width and height establish the component's bounds. Animate the root
or individual `parts` with the normal node API.

## Caption track

```lua
local subtitles = Layercake.components.caption_track(scene, {
  x = 120, y = 540, width = 1040, height = 150,
  font_size = 32,
  highlight_color = "#FFD17D",
  cues = {
    {
      start = 0.5, finish = 2.5,
      speaker = "Ada",
      text = "Make every word count.",
      words = {
        {start = 0.5, finish = 0.9, text = "Make "},
        {start = 0.9, finish = 1.3, text = "every "},
        {start = 1.3, finish = 1.7, text = "word "},
        {start = 1.7, finish = 2.5, text = "count."},
      },
    },
  },
})

subtitles:set_state {show_speaker = false, font_size = 36}
```

Each cue has `start`, `finish`, and literal UTF-8 `text`, plus optional `speaker`
and `words`. Instead of `finish`, use `["end"]` or `duration`. Words use the same
timing fields. Word times are absolute within the component clock, must lie
inside their cue, and the concatenated word strings must equal the cue text.
Keep spaces in the word strings, as in the example. Cue and word arrays must be
ordered by start time. Overlapping cues are allowed; their text appears on
separate lines and distinct active speaker names are joined with ` · `.

Starts are inclusive and finishes exclusive. During a gap between word timings,
the whole cue remains visible with no highlighted word. Without `words`, the
cue appears as plain timed subtitles. `highlight_words = false` disables word
color and scaling. Text is escaped before producing rich text, so `<`, `&`, and
other markup characters display literally.

| Option | Default | Purpose |
|---|---|---|
| `width`, `height` | `640`, `144` | Fixed outer bounds |
| `font_size`, `font_weight` | `32`, `600` | Caption typography |
| `font_family`, `color` | Theme font, foreground | Base text style |
| `text_align` | `"center"` | `"left"`, `"center"`, or `"right"` |
| `line_height` | `0` | Pixel line height; zero uses native spacing |
| `padding_x`, `padding_y` | `20`, `12` | Inner spacing |
| `fill`, `radius`, `background_opacity` | Theme surface, `10`, `0.9` | Caption panel |
| `show_speaker` | `true` | Display active speaker names |
| `speaker_font_size`, `speaker_color` | `14`, theme muted | Speaker typography |
| `speaker_height`, `speaker_gap` | `24`, `4` | Speaker row and gap |
| `highlight_color` | Theme warning | Active word color |
| `active_word_scale` | `1` | Active word font-size multiplier |
| `highlight_words` | `true` | Enable timed word highlighting |
| `word_animation` | `"none"` | `"rise"` starts future words dimmed and raises each spoken word |
| `rise_distance`, `rise_duration` | `16`, `0.18` | Logical-pixel offset and ease-out duration in seconds; capped to the word's duration |
| `unspoken_opacity` | `0.6` | Future-word opacity, from 0 to 1 |
| `time`, `time_offset` | Local clock, `0` | Playback clock |

Text automatically wraps within the padded width. Explicit newlines are
preserved. Choose a height that accommodates the intended lines; overflowing
text is clipped. Panel and text disappear when no cue is active. Omitting
`speaker`, or disabling `show_speaker`, gives the text that row's space.

With `word_animation = "rise"`, each timed word starts 16 px below its baseline
at 60% opacity, rises and brightens when spoken, and stays raised afterward.
Only the active word has the highlight color. `highlight_words = false` disables
that color and scaling while keeping the rise animation. Leave enough lower
padding for the initial offset. See [rising caption words](captions.md#raising-words-as-they-are-spoken)
for details and manual track integration.

The component uses the native [caption engine](captions.md). Import SRT directly:

```lua
Layercake.components.caption_track(scene, {
  width = 1000,
  cues = Layercake.captions.load_srt("subtitles.srt"),
})
```

Use `Layercake.captions.group` to create pages from existing word timestamps.
SRT supplies cue timings; word highlighting requires word timestamps supplied
separately. The component does not invent them. `:set_state {cues = ...}` can
replace the entire track without creating more scene nodes. Invalid updates
leave the previous component state intact. Limits are 4096 cues and 2048 words
per cue.

`parts` exposes `content` (a clip), `background`, `speaker`, and `text` (one
RichText node). The active captions reuse these nodes. Properties managed by
the component are reactive; use `:set_state` to change them.

## Sequence diagram

```lua
local diagram = Layercake.components.sequence_diagram(scene, {
  x = 80, y = 160, width = 1120, height = 500,
  participants = {
    {id = "client", label = "Client", subtitle = "browser"},
    {id = "api", label = "API"},
    {id = "db", label = "Database"},
  },
  messages = {
    {id = "request", from = "client", to = "api",
      text = "GET /items", at = 0.5},
    {id = "query", from = "api", to = "db",
      text = "SELECT items", at = 1.2},
    {id = "rows", from = "db", to = "api",
      text = "Rows", kind = "return", at = 2},
    {id = "response", from = "api", to = "client",
      text = "200 OK", kind = "return", at = 2.8},
  },
  activations = {
    {id = "handle", participant = "api", from = "request", to = "response"},
    {id = "read", participant = "db", from = "query", to = "rows"},
  },
  loops = {
    {id = "retry", from = "query", to = "rows",
      participants = {"api", "db"}, label = "loop / retry", at = 1},
  },
  notes = {
    {id = "cache", participants = {"client"}, row = 2.5,
      width = 160, height = 40, text = "Cache response", at = 3.4},
  },
})
```

Participants can be strings, or records with `id`, `label`, optional `subtitle`,
`fill`, and `color`. Their order sets equally spaced lifelines. Message endpoints
reference those IDs. Message records accept:

| Field | Meaning |
|---|---|
| `id` | Stable string or number; defaults to the string form of the array index |
| `from`, `to` | Participant IDs; equal IDs create a self-call |
| `text` (or `label`) | Literal text above the arrow |
| `kind` | `"call"` (solid, filled head), `"return"` (dashed, open head), or `"async"` (solid, open head) |
| `row` | Positive row number; defaults to array position; fractional rows allowed |
| `at` | Optional draw start time; omit for an always visible message |
| `duration` | Draw duration; defaults to `draw_duration`; zero shows immediately |
| `color` | Override the kind's theme color |

Timed arrows draw first, then their labels fade in over `label_fade_duration`.
The destination arrowhead appears when drawing completes. Messages stay visible
after their arrival. `animate = false` makes all arrows, activation bars, loops,
notes, and labels fully visible at every time. `numbered = true` prefixes labels
with their current array position. `selected_id` emphasizes a message with the
selection color and a thicker line.
Message labels accept `label_background_color` (transparent by default) and
`label_background_radius` (0 px, finite and nonnegative). These options support
reactive values and `set_state`, and apply to the text above message arrows.
Participant headers, notes, and loop tabs keep their own styling.

Activation records reference a `participant` and declared message IDs `from` and
`to`. Their row range must run forwards. A timed bar grows from the first
message's arrival to the last message's arrival, then stays visible. `depth`
(integer 0–16) offsets nested activations, and `fill` overrides its color.
Arrows attach to the deepest activation covering their row. Self-calls turn
toward available horizontal space and return to the same activation edge.

Loop records reference message IDs `from` and `to`, optional `participants`
(defaults to all), `label`, `padding`, `color`, and `at`. They draw a surrounding
frame with a fitted title tab. Notes specify `participants` (defaults to all),
`text`, `row` (defaults to their index plus 0.5), optional `width`, `height`,
`fill`, `color`, and `at`. Their position is centered over the selected lifelines
and clipped to the diagram's body. Loops and notes with `at` fade in; without it
they are always visible.

| Option | Default |
|---|---|
| `width`, `height` | `720`, `460` |
| `padding`, `header_height` | `20`, `54` |
| `participant_width` | Smaller of `140` or participant spacing minus `12` |
| `participant_fill` | Theme surface |
| `row_height`, `scroll_offset` | `64`, `0` |
| `font_size`, `font_weight`, `font_family` | `14`, `500`, theme font |
| `lifeline_color`, `lifeline_dash` | Theme border, `"5 5"` |
| `line_width`, `arrow_size`, `return_dash` | `2`, `7`, `"6 4"` |
| `activation_width`, `activation_fill` | `12`, theme alternate surface |
| `self_width`, `self_height` | Up to `44` and `22`, limited by participant/row spacing |
| `draw_duration`, `label_fade_duration` | `0.35`, `0.12` |
| `selection_color`, `note_fill` | Theme warning, alternate surface |
| `animate`, `numbered` | `true`, `false` |
| `time`, `time_offset` | Local clock, `0` |

The body begins 12 pixels below the participant headers. The first row is
60 pixels into that body. `scroll_offset` shifts rows by multiples of
`row_height`, while headers remain fixed. Text uses native fitting and wraps or
ellipsizes within its allotted space. Use explicit rows to leave room for notes
and longer self-calls. Compact custom row heights need enough room for their
message labels and loop tabs.

Declare collection IDs when constructing the component. Messages, activations,
loops, and notes can later be reordered, omitted, and restored with reactive
arrays or `:set_state`. An activation or loop hides when either anchor message
is omitted. Participants can be reordered and relabeled, but their initial IDs
and count stay fixed. New IDs require a new component. Capacities are 16
participants, 128 messages, 64 activations, 32 loops, and 64 notes. Invalid
updates roll back.

`parts` exposes `content`, `participants` and `participants_by_id` (each with
`header`, `label`, `subtitle`, `lifeline`), `messages` and `by_id` (each with
`line`, `arrow`, `label`), `activations` and `activations_by_id` (rectangles),
`loops` and `loops_by_id` (`frame`, `tab`, `label`), and `notes` and `notes_by_id`
(`background`, `text`). These handles retain their identity when collections
are reordered or hidden.
