# Glint Text

`scene:glint_text {…}` gives a shaped headline a repeating highlight and small
four-point starbursts. The shine is painted into a single native path, preserving
letter counters, antialiased edges and the text color's alpha. Starbursts sit on
glyph contours and can extend beyond the ink.

```lua
scene:glint_text {
  text='BRILLIANCE.', x=70, y=306, width=1140,
  font_family='Source Serif 4 Display', font_size=148,
  color='#bd3c78', shine_color='#fff2e9',
  start=.35, period=2, strength=1,
  band_width=150, angle=-25, sparkles=6, sparkle_size=18,
  text_align='center',
}
```

| Option | Default | Meaning |
|---|---|---|
| `text` | Required | Nonempty single-line text with visible outlines. |
| `width` | `960` | Positive layout width in pixels. |
| `font_family`, `color` | Theme values | Family and base ink color. |
| `font_size`, `font_weight` | `96`, `500` | Integer size 1–512 and weight 1–1000. |
| `fit` | `true` | Scale oversized visible ink to fit the width. |
| `text_align` | `left` | `left`, `center` or `right` within the layout width. |
| `shine_color` | White | Highlight and starburst color. Its alpha scales shine strength. |
| `strength` | `.8` | Strength from 0 to 1. Zero leaves ordinary text. |
| `start` | `0` | Nonnegative scene-local seconds before the first sweep. Base text is already visible. |
| `period` | `3` | Seconds per repeating pass, at least `.001`. |
| `band_width` | `.4 * fitted_font_size` | Positive width of the moving highlight in pixels. |
| `angle` | `-20` | Sweep normal angle in degrees, −60 to 60; 0 sweeps horizontally. |
| `sparkles` | `4` | Integer starburst count 0–16. Set 0 for shine alone. |
| `sparkle_size` | `.12 * fitted_font_size` | Positive starburst radius in pixels. |

Placement uses `x`, `y`, `opacity`, `name` and `layer_id`. Text height follows
the visible ink. The result exposes `root`, `parts.ink`, `parts.sparkles` and
`layout` (`width`, `height`, `ink_width`, fitted `font_size`). Shape geometry and
nodes are retained; gradient handles and starbursts sample absolute local time.
Repeated and backward seeks therefore reproduce the same frame.

Flat `Layercake.components.glint_text(parent, options)`, themed factories and
deferred `Layercake.add:glint_text {…}` definitions are supported.
