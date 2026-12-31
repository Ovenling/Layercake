# Mirror Title

`scene:mirror_title {…}` creates a shaped headline with a vertically flipped
reflection that fades downward. The reflection drifts gently from side to side.
It also works on groups, saved sequence stages, themed component factories,
and deferred `add` children.

```lua
scene:mirror_title {
  text='ANOTHER SIDE.', x=70, y=260, width=1140,
  font_family='Source Serif 4 Display', font_size=144, font_weight=500,
  text_align='center', color='#fff2e9',
  gap=20, reflection_opacity=.55, reflection_scale=.7,
  drift=5, period=3,
}
```

| Option | Default | Meaning |
|---|---:|---|
| `text` | required | Nonempty single line with visible glyph outlines |
| `width` | `960` | Layout width, 1–100000 pixels |
| `font_size` | `96` | Integer size, 1–512 pixels before fitting |
| `font_weight` | `500` | Integer weight, 1–1000 |
| `font_family`, `color` | theme | Font and foreground; source alpha is preserved |
| `fit` | `true` | Scale down visible ink to fit width |
| `text_align` | `'left'` | `'left'`, `'center'`, or `'right'` |
| `gap` | `8` | Gap below the title's visible ink, 0–100000 pixels |
| `reflection_opacity` | `.35` | Reflection alpha multiplier, 0–1; zero hides it |
| `reflection_scale` | `.75` | Vertical compression, .1–1 |
| `drift` | `2` | Horizontal drift amplitude, 0–64 pixels; zero gives a static reflection |
| `period` | `4` | Seconds per drift cycle, at least .001 |
| `start` | `0` | Scene-local drift start, at least zero |

The title and reflection are visible before `start`, with the reflection at its
rest position. Motion uses captured parent-local absolute time, so backward
seeks and repeat renders agree. Newlines, carriage returns, Unicode line and
paragraph separators, invalid controls, and text without visible outlines are
rejected before allocating scene nodes. Unknown options are rejected too.
Common placement options are `x`, `y`, `opacity`, `name`, and `layer_id`.

The returned handle exposes `root`, `parts.title`, and `parts.reflection`.
Both parts use the original shaped path. The reflection's gradient changes alpha
within the glyphs, preserving counters and antialiased edges.
`layout` contains `width`, `height`, `ink_width`, fitted `font_size`, `gap`, and
`reflection_height`. Height covers the visible title, gap, and compressed
reflection. Drift may extend beyond the horizontal layout by `drift` pixels;
there is no implicit clip.

Reproducible API, arbitrary-seek, and software pixel checks:

After [building with GPU tests enabled](../README.md#build-and-test),
run the scene and graphics suites with

```sh
devenv shell -- ctest --test-dir build-native -R '^(engine-scenes|engine-gpu)$' --output-on-failure
```
