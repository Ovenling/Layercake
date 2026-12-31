# Text entrances

`scene:text_entrance {…}` builds any of the twenty-one text entrance animations as
retained native geometry. It also works on groups and sequence stages. Create it
during composition or sequence setup. It samples that scene's clock automatically;
no frame callback is needed.
Backward seeks, frame stepping, repeats, and exports use the same absolute time.

```lua
return Layercake.composition {
  width=1536, height=1024, fps=60, duration_in_frames=240,
  setup=function(scene)
    scene:rectangle {width=1536,height=1024,fill='#f7f5ef'}
    scene:text_entrance {
      text='A clear beginning',
      subtext='Every detail, in its place.',
      x=240, y=360, width=1056, font_size=120, text_align='center',
      color='#101214', accent='#ff635d', start=.35, duration=.96, exit_at=2.0,
      subtext_gap=20,
      style=Layercake.text_entrance.line_led_reveal {
        mark_width=5, line_thickness=8, gap=16,
      },
    }
  end,
}
```

## Designs

| Style | Entrance | Default duration | Default stagger |
|---|---|---:|---:|
| `quiet_rise` | Lines rise through stationary horizontal clips and fade in | 640 ms | 90 ms per line |
| `elastic_pop` | Graphemes spring up, scale, and settle from small alternating rotations | 520 ms | 28 ms per grapheme |
| `ribbon_reveal` | Bands sweep right, reveal text, and contract to fitted highlights | 700 ms | 110 ms per line |
| `focus_bloom` | Words sharpen from blur as expanded tracking and scale settle | 800 ms | 100 ms per line |
| `flip_cascade` | Shaped graphemes rotate about their horizontal axes with perspective | 680 ms | 35 ms per grapheme |
| `echo_slide` | Lines glide right; coral and cyan echoes converge and disappear | 560 ms | 80 ms per line |
| `outline_fill` | Glyph contours draw on, then fill rises from below | 900 ms | 70 ms per line |
| `word_relay` | Words enter on consecutive beats, followed by an underline | 960 ms | 120 ms per word |
| `slice_assemble` | Alternating horizontal strips slide into exact alignment | 600 ms | 45 ms per strip |
| `line_led_reveal` | A small mark grows tall, expands from its center, then reveals text | 960 ms | Sequential phases |
| `sweep_relay` | Stationary header wipes right; delayed subheader reveals from the right | 840 ms overall | 80 ms per header line |
| `hinge_duet` | Header pivots down from its top edge; subheader unfolds from its bottom edge | 800 ms overall | 80 ms per header line |
| `cursor_conversation` | Graphemes type with carets; delayed subheader joins the sequence | 900 ms overall | 60 ms per header line |
| `arc_assembly` | Header words arrive along arcs from above-left; subheader mirrors from below-right | 900 ms overall | 90 ms per header word |
| `stretch_snap` | Tall, narrow words spring into their shaped proportions | 650 ms | 55 ms per word |
| `type_rush` | Words approach from apparent depth, sharpen and settle | 700 ms | 65 ms per word |
| `tracking_snap` | Wide glyph spacing contracts into the original shaped headline | 700 ms | 25 ms per glyph |
| `center_fold` | Two halves unfold from a vertical center hinge with perspective | 900 ms | 80 ms per line |
| `glyph_swirl` | Shaped graphemes spiral, turn, and scale into place | 900 ms | 25 ms per grapheme |
| `word_fan` | Words fan outward from lower pivots and settle into a headline | 900 ms | 80 ms per word |
| `outline_resolve` | Individually stretched outline letters travel, tighten, and fill in | 450 ms | 8.75 ms per grapheme |

`Layercake.text_entrance.styles` lists these names. Each name has a constructor,
such as `Layercake.text_entrance.quiet_rise {}`. Style descriptors are reusable
across nodes. Omitting `style` selects Quiet Rise. Explicit newlines set line
breaks. The builder shapes text once using the selected installed font, retains
kerning and grapheme boundaries, and disables discretionary/common ligatures
so independently animated units can settle into the original shaped layout.

## Common node options

- `text` (required), optional `subtext`, `style` (a descriptor; defaults to Quiet Rise), `x`, `y`, `width` (default
  1100), `font_size` (default 160), `font_family`, `font_weight`, `font_style`,
  `font_stretch` (50–200%; default 75% for ribbon/sweep, 65% for slices, 100% otherwise),
  `letter_spacing`, `line_height`, `text_align` (`left`, `center`, `right`).
- `color`, `accent`, optional `line_colors` array, `layer_id`.
- `start` and `duration` are seconds relative to the owning scene; `stagger` is
  also seconds. Duration covers the entire entrance including staggering.
  For long text, increase duration or reduce stagger. A total stagger greater
  than or equal to duration is rejected rather than leaving characters hidden.
- `exit_at` optionally schedules an exit, in seconds relative to the same scene.
  It must be at or after `start + duration`. The text holds its settled state
  until then and plays a matching exit. `exit_duration` defaults to `duration`
  and can change its speed. Omit `exit_at` to hold
  indefinitely. After exiting, every title remains hidden on subsequent frames.
- `exit_mode` defaults to `opposite`, except Line-led Reveal defaults to `reverse`.
  Directional elements leave through the
  opposite side from where they entered. Quiet Rise, Elastic Pop, and Word Relay
  leave upward; Echo Slide leaves rightward; ribbons wipe away toward the right;
  slices depart toward their opposite sides; flips rotate through positive angles;
  Outline Fill clears upward and erases along the contour's forward direction.
  Line-led Reveal retracts subtext upward toward the rule first, then lowers the
  headline into its clip, contracts the rule toward its center, and shrinks its height.
  Focus Bloom's blur/scale and the centered rule contraction keep their natural
  reverse behavior. Stagger and phase timing still reverse. Set
  `exit_mode='reverse'` to retrace the exact entrance geometry instead.
- `fit=true` by default reduces font size to fit the specified width.
  `fit=false` preserves the authored size. There is no automatic line wrapping.
- Shared subheader typography and layout stay on the node: `subtext_font_family`,
  `subtext_font_size`, `subtext_font_weight`, `subtext_font_stretch`, `subtext_color`,
  `subtext_align`, and `subtext_gap`. Subheaders are supported by Line-led Reveal,
  Sweep Relay, Hinge Duet, Cursor Conversation, and Arc Assembly.

## Style constructor options

Put the following controls inside the matching `Layercake.text_entrance.<name> {…}`
constructor. Unknown controls and shared node options are rejected there;
style-specific controls are rejected on the outer node.

- `ribbon_reveal`: `padding` (default 16).
- `echo_slide`: `echo_color_1` (cyan), `echo_color_2` (coral).
- `outline_fill`: `stroke_width` (default 1.5).
- `slice_assemble`: `slices` (default 4, between 2 and 32).
- `stretch_snap`: `stretch` (default `2.8`, range `1`–`6`) controls initial
  vertical stretch and reciprocal horizontal compression; `overshoot` (default
  `.1`, range `0`–`.5`) controls the settling spring. The default exit stretches
  words upward. Explicit reverse mode retraces their entrance.
- `type_rush`: `depth` (default `4`, range `1`–`12`), `blur` in pixels (default
  `18`, range `0`–`64`), and `overshoot` (default `.08`, range `0`–`.5`).
  The default exit grows words past the camera while fading; reverse mode
  retreats. Scale stays finite throughout the exit.
- `tracking_snap`: `tracking` (default `.65`, range `0`–`4`) adds initial spacing
  in em units around the line center. Glyphs settle into their original shaped
  positions. The default exit contracts them inward; reverse mode spreads them
  outward. It exposes `parts.glyphs`; stagger is per glyph across all lines.
- `center_fold`: `fold_angle` (default `75`, range `1`–`85` degrees) and
  `perspective` (default `2`, range `1`–`8` times visible line width, with a
  minimum distance of 1024 pixels). Each line unfolds from its visible horizontal
  midpoint; the default exit folds toward the viewer. Reverse mode folds away
  along the entrance path. Stagger is per line. `parts.folds` holds two projected
  paths per line; `parts.settled` holds the original whole shaped lines.
- `glyph_swirl`: `radius` (default `160`, range `0`–`2048` pixels), `turns`
  (default `.75`, range `0`–`3` revolutions), and `tilt` (default `45`, range
  `0`–`180` degrees). Graphemes follow deterministic elliptical spirals with
  alternating initial rotations. The default exit spirals outward while growing;
  reverse mode retraces the entrance. Stagger is per grapheme across all lines.
  `parts.glyphs` holds the moving groups and `parts.settled` the whole shaped lines.
  Both new styles switch to the original line paths at rest, preserving native
  kerning, required ligatures, and antialiased coverage without split seams.
- `word_fan`: `spread` (default `50`, range `0`–`85` degrees) and `radius`
  (default `180`, range `0`–`2048` pixels) control the initial fan. Words are
  ranked by their physical horizontal centers, so RTL and mixed-direction lines
  spread toward the correct sides. A single word still tilts. The entrance grows
  from 82% scale; the default exit grows toward 125% while fanning upward with
  opposite rotations. Reverse mode retraces the entrance. Stagger is per shaped
  word across all lines. `parts.words` holds moving groups and `parts.settled`
  the original whole lines used at rest. This style does not accept subheaders.
- `outline_resolve`: `stretch_x` (1–8, default 4), `stretch_y` (1–12, default 6),
  `travel` (0–3 layout widths, default 1), `stroke_width` (.25–12 pixels, default
  1.2), `settle_at` (.2–1, default .9), `fill_start` (0–.99, default .82), and
  optional `outline_color`. Height collapses before width tightens; solid fill
  arrives late. Stroke width stays constant while geometry stretches. It exposes
  `parts.glyphs`, `parts.outlines`, `parts.fills`, and `parts.settled`. The default
  exit grows outlined letters toward the right; reverse mode retraces entry.
  See [Outline Resolve](outline-resolve.md) and its word and sentence examples.

Stretch Snap and Type Rush preserve shaped word spacing and explicit line breaks.
Their total `duration` includes word staggering across every line. They expose
`parts.words`, support custom exit durations, and do not accept subheaders.

- `line_led_reveal`: `mark_width` (default 5), `line_thickness` (default 8),
  `gap` (default 16). Height grows during the first 12.5% of duration; width
  expands from the center during the next 25%; the headline rises during the
  next 37.5%; optional subtext reveals downward during the final 25%.
  The rule stays at the same vertical position throughout. The headline clip
  ends at its top edge, and the separate subtext clip starts at its bottom edge.
  Omit `subtext` to omit the lower clip and text entirely. Subtext controls:
  `subtext_gap` (default 20), `subtext_font_size`, `subtext_font_family`,
  `subtext_font_weight`, `subtext_color`.
- `sweep_relay`: `subtext` supplies the subheader. Each header line wipes from
  left to right, staggered by `stagger`; its duration is `duration` minus the
  total line stagger (760 ms for two lines at the defaults). The subheader reveals
  right to left after `subtext_delay` (220 ms at default duration) for
  `subtext_duration` (440 ms). Default delay/duration scale with overall `duration`;
  explicit values are seconds and must fit within it. `subtext_align` defaults to
  `right`; `subtext_gap` to 20 below the header's visible ink bounds;
  `subtext_font_size` to 23% of fitted header size;
  family, weight and color can use the same `subtext_*` options above. Subheader
  fonts default to regular-width weight 500. Both texts stay anchored as their
  independent clips move. Default exits wipe the header away rightward and
  subheader leftward; `exit_mode='reverse'` retracts their reveals.
  Omit `subtext` to use the header alone. The three paired styles below also accept `subtext`.

The three paired style constructors support `header_duration`, `subtext_delay`,
and `subtext_duration`. Their common node options include `subtext_align`
(defaults to `text_align`) and `subtext_gap`
(default 24, measured between visible glyph bounds). Typography options are
`subtext_font_family`, `subtext_font_size` (30% of fitted header size by default),
`subtext_font_weight` (400), `subtext_font_stretch` (100) and `subtext_color`.
Subheaders are optional and stay in a separately addressable `parts.subtext` node.
Default phase durations and delays scale with overall `duration`; explicit values
are seconds. Every phase plus its total stagger must fit within overall duration.

- `hinge_duet`: 620 ms per header line, subheader 420 ms after 220 ms. Header
  rotates from −90° around its visible top edge; subheader from +90° around its
  visible bottom edge. Default exits continue through the opposite angles.
- `cursor_conversation`: header types over 720 ms; subheader over 600 ms after
  300 ms. Carets lead complete grapheme reveals and disappear on settle. Default
  exit erases the prefix first, leaving each remaining glyph in its original
  position; explicit reverse mode removes the suffix first. Carets are available
  in `parts.carets`; shaped glyph paths in `parts.glyphs`.
- `arc_assembly`: each header word takes 620 ms; subheader words take 480 ms
  after 180 ms with `subtext_stagger` (default 50 ms). `arc_x` and `arc_y`
  default to 45% of fitted header size, and `arc_angle` to 12°. Subheader arcs
  use 60% of those distances and two-thirds of the angle. Default exits continue
  to below-right for the header and above-left for the subheader. Word nodes are
  exposed in `parts.words`. The final layout preserves shaped word spacing.

Use `exit_mode='reverse'` to retrace any of these entrances exactly. All phases,
carets, projected paths and arc positions sample absolute scene time, including
backward/repeated seeks and custom exit speeds.

The result exposes `root`, `parts`, `style`, `duration`, optional `exit_at` and
`exit_duration`, `exit_mode`, fitted `font_size`,
shaped text `width`, and total `height`. Parts include `lines`, `clips`, `glyphs`,
`ribbons`, `echoes`, `slices`, `settled`, `outlines`, `fills`, and (when applicable) `line`, `subtext`,
`words`, `carets`, `folds`, and `underline`. These are ordinary scene nodes, so they can be styled or placed
inside other retained groups.

## Shaped paths

`Layercake.text.shapes(text, font_options)` accepts a single line and returns
`path`, `width`, `height`, `ascent`, `line_ascent`, `ink_bounds` (`x`, `y`, `width`, `height`),
resolved `font_family`, plus `glyphs` and `words` arrays. Each unit
has `text`, `x`, `width`, and a native `path` local to its horizontal origin.
`ascent` is the requested font's metric ascent; `line_ascent` is the shaped
line's ascent, including fallback fonts. Bounds and paths use the shaped line's
origin. To match a top-aligned editable Text node with the same font options,
translate shaped geometry vertically by `ascent - line_ascent`.
Both glyph and word records also expose `cursor_start` and `cursor_end`: the
original logical cursor positions in line coordinates. These can decrease for
right-to-left text; `x` is their minimum and `width` is their absolute difference.
Use the cursor fields for caret placement, rather than assuming left-to-right
advances. When a grapheme or word boundary falls inside a ligature, the engine
intersects the glyph outline with the requested span. It sorts the two cursor
positions before clipping right-to-left runs. The whole-line `path` retains
the complete outline.
`path:rotate_x(degrees, center_x, center_y, perspective)` returns a new projected
path without modifying the source (default perspective distance 1024).
These utilities keep the flip and outline entrances vector based.
