# Outline Tunnel

`scene:outline_tunnel {…}` puts a solid shaped headline in front of repeating
outline copies that expand and fade. It works on groups, saved sequence stages,
themed component factories, and deferred `add` children.

```lua
scene:outline_tunnel {
  text='ECHO ON.', x=70, y=300, width=1140,
  font_family='Inter Display', font_size=164, font_weight=800,
  text_align='center', color='#fff2e9', outline_color='#ee8fb8',
  echoes=4, spread=2.3, strength=.9, stroke_width=3, period=3, start=.2,
}
```

| Option | Default | Meaning |
|---|---:|---|
| `text` | required | Visible single-line text |
| `width` | `960` | Layout width, 1–100000 pixels |
| `font_size` | `96` | Integer font size, 1–512 before fitting |
| `font_weight` | `500` | Integer weight, 1–1000 |
| `font_family`, `color` | theme | Font and foreground |
| `outline_color` | text color | Outline color, including its own alpha |
| `fit` | `true` | Scale down visible ink to fit width |
| `text_align` | `'left'` | `'left'`, `'center'`, or `'right'` |
| `echoes` | `4` | Integer outline copy count, 1–8 |
| `spread` | `1.6` | Additional scale per expansion, 0–4; maximum scale is `1 + spread` |
| `strength` | `.45` | Outline opacity multiplier, 0–1; zero leaves the original headline |
| `stroke_width` | `1.5` | Constant screen-space outline width, .1–20 pixels |
| `period` | `4` | Seconds per expansion, at least .001 |
| `start` | `0` | Scene-local echo start, at least zero |

The main title is visible before `start`. Echo opacity ramps in over the first
20% of a period, and each expansion wraps while invisible. Motion samples the
captured parent-local clock, so backward seeks and repeat exports agree. The
component shapes text once and retains the original paths with node transforms.
Newlines, Unicode line/paragraph separators, text without visible outlines,
invalid controls, and unknown options are rejected before allocating scene nodes.
Common placement options are `x`, `y`, `opacity`, `name`, and `layer_id`.

The returned handle exposes `root`, `parts.title`, `parts.echoes` (moving groups),
and `parts.outlines` (stroke paths). `layout` provides `width`, `height`,
`ink_width`, and fitted `font_size` for the solid title. Expanded copies may
extend beyond these bounds; there is no implicit clip. Separate outline color
and opacity let copies remain readable behind the headline.

After [building with GPU tests enabled](../README.md#build-and-test),
run the scene and graphics suites with

```sh
devenv shell -- ctest --test-dir build-native -R '^(engine-scenes|engine-gpu)$' --output-on-failure
```
