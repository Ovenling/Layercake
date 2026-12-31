# Radar typography

`scene:radar_text {…}` builds a repeating scan with independently fading word
detections. Each word appears in full, sharp and immediately visible, when the
leading scan line reaches its center. It then loses opacity and gains blur,
disappears, and becomes sharp again on the next pass.

```lua
scene:radar_text {
  width=960, height=540, font_family='Source Serif 4 Display',
  font_size=58, color='#fff2e9', sweep_color='#f20b75',
  period=3, fade_duration=2.1, max_blur=18,
  words={
    {text='SIGNAL', x=480, y=100},
    {text='ACQUIRED', x=680, y=245, font_size=48},
    {text='AFTERIMAGE', x=330, y=420, font_size=42},
  },
}
```

The component has a transparent background and works in scenes, groups and
sequences. `Layercake.components.radar_text(parent, options)`, themed factories
and deferred `Layercake.add:radar_text {…}` definitions are also available.

| Option | Default | Meaning |
|---|---|---|
| `words` | Required | Dense array of 1–128 word records. |
| `width`, `height` | `960`, `540` | Fixed local canvas dimensions in pixels. |
| `x`, `y`, `opacity`, `name` | Normal node defaults | Component placement, fade and Preview name. |
| `font_family`, `color` | Theme values | Shared text family and color. |
| `font_size`, `font_weight` | `48`, `600` | Shared integer font size (1–4096) and weight (1–1000). |
| `start` | `0` | First scan start, in nonnegative scene-local seconds. |
| `period` | `3` | Positive seconds per revolution. |
| `fade_duration` | `.75 * period` | Positive seconds from detection until invisible; at most `period`. |
| `max_blur` | `14` | Blur at disappearance, from 0 to 64 pixels. |
| `center_x`, `center_y` | `.5`, `.5` | Normalized scan origin, from 0 to 1. |
| `start_angle` | `-90` | Degrees; −90 points up, 0 points right. |
| `clockwise` | `true` | Reverse the sweep when false. |
| `show_scan` | `true` | Show the beam, trail and rings. False animates words alone. |
| `sweep_color` | Accent or text color | Beam, trail and ring color. |
| `rings` | `3` | Faint ring count, an integer from 0 to 8. |
| `extend_scan` | `false` | Extend the beam and detections beyond the outer circle to every canvas corner. |

By default, the scan stops at the largest circle, whose radius is
`.45 * min(width, height)`. Words with centers outside that circle remain
invisible. Set `extend_scan=true` for full-canvas reach. The same radius applies
when `rings=0` or `show_scan=false`; hiding graphics does not change detections.
Whole labels may overhang the circle when their centers are inside it.
Both modes repeat continuously for the lifetime of the scene.

Each word record requires `text`, `x` and `y`. Its coordinates place the center
of its visible ink in local canvas pixels, inside the canvas. Optional
`font_size`, `font_weight`, `color` and `rotation` override shared settings.
A multiword string is one atomic detection. Explicitly position separate
records when individual words should appear at different scan angles.

Before `start`, and until a word's first scan intersection, it stays invisible.
The complete word snaps to opacity 1 and blur 0 at detection; there is no
fade-in or letter-by-letter wipe. Over `fade_duration`, opacity follows squared
decay and blur increases linearly. It stays invisible after that interval until
the next scan. A word at the exact scan origin uses phase zero.

The beam and every word's most recent hit are calculated from absolute local
time. Direct, repeated and backward seeks therefore show the same result.
Shapes and nodes are retained across frames. The owning scene controls the
effect's lifetime; the scan continues repeating for as long as it is visible.

The result exposes `root`, `layout` and `parts`. `parts.words` contains word
groups in input order; `parts.beam`, `parts.scan`, `parts.trail` and
`parts.rings` expose the scan graphics. Keep final public styling on the
component options when it should survive reactive updates.
