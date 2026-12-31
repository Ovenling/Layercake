# Outline Resolve

`Layercake.text_entrance.outline_resolve {…}` animates a word from stretched,
moving outlines into solid type. Each shaped grapheme has its own horizontal
and vertical stretch. In the two widest slots, a narrow band in the right stem
extends horizontally, preserving the left profile and forming rectangular
sections. Other letters have a smaller uniform horizontal stretch. Height relaxes
early; the dynamic letter advances tighten later while the fill fades in.
The repeating eight-position deformation pattern
includes a tall bar that extends below the baseline before settling.

```lua
scene:text_entrance {
  text='DIAMONDS', x=100, y=350, width=1720,
  font_family='Inter Display', font_size=270, font_weight=900,
  font_stretch=65, text_align='center', color='#d8dbe4',
  start=0, duration=.6, stagger=.00625,
  style=Layercake.text_entrance.outline_resolve {
    stretch_x=4, stretch_y=6, travel=1, stroke_width=1.2,
    settle_at=.9, fill_start=.82,
  },
}
```

| Style control | Default | Meaning |
|---|---:|---|
| `stretch_x` | `4` | Maximum initial advance-width multiplier, 1–8 |
| `stretch_y` | `6` | Maximum initial vertical stretch, 1–12 |
| `travel` | `1` | Horizontal travel in layout widths, 0–3 |
| `stroke_width` | `1.2` | Outline width in local canvas pixels, .25–12 |
| `settle_at` | `.9` | Fraction of total duration when all geometry reaches its target, .2–1 |
| `fill_start` | `.82` | Fraction of total duration when filling begins, 0–.99 |
| `outline_color` | line color | Optional outline color, including alpha |

The default duration is .45 seconds, with .00875 seconds of stagger per grapheme
in physical left-to-right order across each line. Total stagger must fit before
`duration * settle_at`; impossible timings and invalid controls/colors are
rejected before allocating nodes. `fill_start` can precede `settle_at` for a fill
that overlaps the final tightening, or follow it for an outline-only hold.
Outline opacity fades as the fill grows. To hold outlines until the end, set
`fill_start` near `.99`; to remove travel, use `travel=0`.

The paths themselves deform before stroking, so the outline stays thin under
unequal horizontal and vertical stretch. Layout accounts for the expanded
advances of preceding graphemes and preserves final kerning and RTL placement.
The original whole-line path replaces the moving pieces at rest, preserving
native coverage, counters, combining characters, and required ligatures.

Common typography, placement, explicit line breaks, line colors, fit, and timing
options follow [text entrances](text-entrances.md). Subheaders are unsupported.
The default exit removes the fill, grows the outlined letters, and moves right.
`exit_mode='reverse'` retraces entry to the left. Omit `exit_at` to hold the
solid word. Saved groups and nested sequences use their captured local clocks;
seeks and repeated exports do not replay the animation.

For an optional disappearance, pass these common fields on `scene:text_entrance`:

```lua
exit_at=1.05,       -- after the entrance and a short hold
exit_duration=.85,
exit_mode='opposite', -- or 'reverse' to retrace entry
```

The result exposes `parts.lines`, moving `parts.glyphs` groups,
`parts.outlines`, `parts.fills`, and `parts.settled` whole lines. There is no
implicit clipping to the layout width: oversized letters can leave the frame.
Use an explicit parent clip when needed.

After [building with GPU tests enabled](../README.md#build-and-test),
run the scene and graphics suites with

```sh
devenv shell -- ctest --test-dir build-native -R '^(engine-scenes|engine-gpu)$' --output-on-failure
```
