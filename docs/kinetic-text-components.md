# Kinetic text components

Four retained vector builders are available as `scene.add:typewriter_text { ... }`,
`:scramble_text`, `:text_highlighter`, and `:text_cylinder`, or through
`Layercake.components` and `components.with_theme`. The internal module is
`layercake.kinetic_text_components`. All four accept `{}` and use the component
theme's fonts and colors. They create their complete native node pool once.

Constructor properties can be Layercake states. Animation is sampled from the
requested time, including backward and repeated seeks. `component:set_state`
validates a patch before publishing it; a rejected patch preserves the preceding
view and retained handles. Every authored or themed color is normalized with the
native color validator during the pure view: invalid colors fail before root
attachment or roll back a patch before paint is published. Wrapper `x`, `y`, and `opacity` retain the usual native
constructor-state behavior. Use those native constructor states for wrapper
motion; `set_state` controls the builder-specific view properties below.

## Shared multiline layout

Typewriter, scramble and highlighter use the same measured layout:

| Option | Default | Meaning |
|---|---|---|
| `text` | Builder-specific example | Fixed UTF-8 text; CRLF/CR normalize to LF. |
| `width`, `height` | `640`, `360` | Fixed viewport dimensions, minimum 32 × 24. |
| `padding` | `24` | Fixed inset on all sides. |
| `font_family` | Theme font | Fixed native font family. |
| `font_size` | `42` | Fixed integer pixel size, 8–256. |
| `font_weight` | `500` | Fixed integer weight, 1–1000. |
| `font_style` | `'normal'` | Fixed `'normal'`, `'italic'`, or `'oblique'`. |
| `font_stretch` | `100` | Fixed integer percentage, 50–200. |
| `letter_spacing` | `0` | Fixed native spacing in pixels, −5–50. |
| `line_height` | Native maximum line height × 1.15 | Fixed advance; must fit a complete native line. |
| `wrap` | `'word'` | Fixed `'word'`, `'grapheme'`, or `'none'`. Long words fall back to grapheme wrapping. |
| `text_align` | `'left'` | Fixed `'left'`, `'center'`, or `'right'`. |
| `vertical_align` | `'top'` | Fixed `'top'`, `'center'`, or `'bottom'`; overflowing content starts at the top. |
| `caret_width` | max(2, font size × .045) | Fixed reserved cursor width, .5–64 px. |
| `color` | Theme foreground | Reactive target glyph fill. |
| `scroll_x`, `scroll_y` | `0`, `0` | Reactive nonnegative scroll in content pixels. |

Text is limited to 16,384 bytes, 512 logical graphemes and 64 laid-out lines.
Grapheme shaping is native: combining marks and emoji ZWJ sequences occupy one
slot. Authored LF occupies one invisible logical slot; soft wrapping adds no
slots and preserves spaces. Indices refer to this normalized text, starting at
one. The same font shapes the whole final line, preserving contextual positioning.
Bidi text uses the native logical cursor start/end, which may move leftward.
Required ligatures, such as Arabic Lam-Alef, retain whole-line shaping while
each revealed grapheme owns only the native split-run portion of the glyph;
revealing half a two-grapheme ligature does not paint the whole ligature.

A native clip enforces the padded viewport; text can intentionally extend past
its bounds when scrolling or using `wrap='none'`. The viewport must hold at least
one complete native line. A large font never silently shrinks in these three
builders. Text, font, alignment, dimensions and wrapping are fixed because they
define the retained layout. To change them, construct a new component.

Each exposes `parts.viewport`, `parts.content`, `parts.text`,
`parts.lines[i].root` / `.full`, and `parts.glyphs[i]` with `{root, text, index, line}`.
Glyph `root` is an editable native path, including empty slots for spaces and LF.
Each line also retains its original whole-line path in `.full`. Completed
typewriter/settled scramble lines and all highlighter text paint that original
outline once, hiding their individual glyph paint. This avoids antialias seams
or duplicate alpha at required-ligature splits. Use `.full` to edit completed
line paint; glyph paths remain available for partial animation and geometry.
Typewriter and scramble also expose `parts.by_id[tostring(index)]`. Bindings own
animated properties; edits to other native properties remain possible.

## Typewriter

```lua
local writer = scene.add:typewriter_text {
  text = 'An idea takes shape.\nOne character at a time.',
  width = 640, height = 280, font_size = 40,
  progress = Layercake.state.derived(function(ctx)
    return math.min(1, ctx.time / 5)
  end),
}
writer:set_state { caret_color = '#85dec5', blink = false }
```

`progress` defaults to 1 and accepts 0–1, revealing
`floor(progress × logical_graphemes)` slots. Decreasing it erases deterministically.
The caret uses the revealed unit's true native cursor end; after LF it moves to
the next line's logical start. `parts.caret` is a retained rectangle.

| Reactive option | Default |
|---|---|
| `show_caret` | `true` |
| `caret_color` | Theme accent |
| `auto_scroll` | `true`; follows the caret after applying authored scroll |
| `blink` | `true` |
| `blink_period` | `1` second; .05–60 |
| `blink_duty` | `.5`; 0–1 of each period |
| `blink_offset` | `0` seconds |

Blinking uses absolute composition time. It does not reset on playback/seek or a
progress patch. `auto_scroll=false` gives full authored control of the viewport.

## Scramble

```lua
scene.add:scramble_text {
  text = 'DECODE THE SIGNAL', font_family = 'DejaVu Sans Mono',
  seed = 'signal-7', rate = 14,
  progress = Layercake.state.derived(function(ctx)
    return math.min(1, ctx.time / 6)
  end),
}
```

`progress` defaults to 1. It settles non-whitespace graphemes in logical order;
spaces and LF stay intact and do not consume settling progress. Unsettled glyphs
choose from fixed `alphabet` (default `ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789`).
It must contain 1–128 visible graphemes on one line. Each replacement is shaped
once, then centered and scaled to the target advance with its native baseline.
Settled glyphs restore the exact original native path and placement.

Reactive `seed` defaults to integer 1; it accepts integers 0–2,147,483,646 or
nonempty strings of at most 256 bytes. `rate` defaults to 12 changes per second
(0–60); `time_offset` defaults to 0 seconds. `scramble_color` defaults to theme
accent. Substitutions are a stateless function of seed, logical index, and
`floor((time-time_offset)*rate)`. No global random generator or playback history
is used. Identical seed, options and time produce identical native paths.

## Highlighter

```lua
local marked = scene.add:text_highlighter {
  text = 'Native text.\nEditable motion.',
  ranges = {
    { id = 'first', from = 1, to = 6, color = '#dfbc80', progress = .7 },
    { id = 'second', from = 14, to = 21, color = '#85dec5' },
  },
  progress = 1,
}
marked:set_state {
  ranges = {
    { id = 'first', from = 1, to = 6, progress = 1 },
    { id = 'second', from = 14, to = 21, progress = .5 },
  },
}
```

`ranges` defaults to one range covering the complete nonempty text; empty text
has no ranges. Up to 64 dense records require unique nonempty string IDs and
inclusive `from`/`to` grapheme indices. Count, IDs and order are fixed; endpoints,
colors, opacity and progress can change. Each record's optional `progress`
overrides the component `progress` (default 1). Both are bounded 0–1.

A marker advances by measured cursor distance across the logical selection,
including spaces; LF consumes no distance. Partial RTL glyphs advance from the
native logical cursor start toward its end. Selected visual intervals merge
within each line; discontinuous Bidi selections remain separate bands. The
component constructs native rounded path bands behind the glyph layer rather
than using a rectangle spanning unrelated text.

| Reactive option | Default |
|---|---|
| `highlight_color` | Theme accent; overridden by range `color` |
| `highlight_opacity` | `.55`; overridden by range `opacity`, both 0–1 |
| `highlight_height` | Font size × .72, at most the line advance |
| `highlight_offset` | Font size × .08 below the baseline |
| `highlight_padding_x` | `3` px per band side, 0–64 |
| `highlight_radius` | `2` px, 0–64 and clamped to each band |

`parts.bands` paints before `parts.text`. Each
`parts.ranges[i]` / `parts.by_id[id]` exposes its native `band` path. No range
silently clips its authored indices; invalid ranges fail before attachment or
roll back a patch. The padded viewport clips the whole composition consistently.

## Cylinder

```lua
scene.add:text_cylinder {
  width = 640, height = 360, radius = 190, perspective = 950,
  font_size = 52, repeat_count = 3,
  lines = {
    { id = 'one', text = 'SHAPE / MOTION', color = '#dfbc80' },
    { id = 'two', text = 'PURE / TIME', phase = 18 },
  },
  rotation = Layercake.state.time() * 40,
}
```

The cylinder maps each measured grapheme around a vertical drum. Its projected
horizontal scale is `max(0,cos(angle)) × perspective/(perspective-depth)`;
vertical scale is `perspective/(perspective-depth)`, with
`depth=radius*cos(angle)`. Native `z_index` follows depth. Back faces have zero
opacity; front faces fade by `depth_opacity + (1-depth_opacity)*cos(angle)`.
A full 360° turn returns to the same geometry.

| Option | Default | Mutability / limits |
|---|---|---|
| `width`, `height` | `640`, `360` | Fixed, minimum 64 × 64. |
| `padding` | `24` | Fixed clip inset. |
| `lines` | Three short authored examples | 1–12 dense `{id,text,color?,phase?}` records. IDs, order and text fixed; colors/phases reactive. Single-line UTF-8 strings, at most 2048 bytes each. |
| `font_*`, `letter_spacing` | Shared defaults; font size `56` | Fixed. |
| `min_font_size` | `12` | Fixed integer 8–requested font size. |
| `radius` | Padded width × .36 | Fixed; 1–padded width × .45. |
| `perspective` | Radius × 5 | Fixed; at least radius × 3. |
| `repeat_count` | `3` | Fixed integer 1–8, same phrase repeated around each ring. |
| `gap` | `24` | Fixed empty circumference per repeated phrase, in pixels. |
| `line_gap` | `12` | Fixed vertical world-space gap. |
| `rotation` | `0` | Reactive degrees, −1e12–1e12. |
| Line `phase` | `0` | Reactive degree offset, same bounds. |
| `depth_opacity` | `.3` | Reactive minimum front-face opacity, 0–1. |
| `color` | Theme foreground | Reactive fallback; default rows use accent/info/success. Explicit line colors override it. |

A bounded integer font search fits every line's actual ink to its circumference
slot and the viewport for all rotations, including maximum perspective growth.
It preserves one common readable size and fails clearly if the minimum cannot
fit. It never drops words or scales a nominally readable font below the declared
minimum. The pool is bounded to 1536 glyph copies. Empty individual lines are
allowed; an empty lines array is rejected.

`parts.font_size` records the fitted native size. `parts.viewport` and
`parts.content` own the clip/content. `parts.lines[i]` and
`parts.lines_by_id[id]` expose `glyphs` and `copies[copy].glyphs`.
`parts.glyphs` is the flat retained pool; `parts.by_id['lineId:copy:glyph']`
addresses a glyph `{root,text,line,copy,index}`. All native glyphs share one depth
layer so nearer rows/copies can paint over farther ones correctly.

## Verification

`tests/fixtures/lua/kinetic_text_components.lua` checks native Unicode/RTL carets,
wrapping, seeded equality, exact settled outlines, range geometry/paint order,
cylinder perspective/backfaces, validation, patch rollback and absolute-time
sampling over a 240-frame composition.
