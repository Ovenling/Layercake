# Orbit Rings

`scene:orbit_rings {…}` repeats a phrase around concentric circles. The rings
fade and scale into place, then rotate continuously in alternating directions.
It uses retained shaped text, so forward playback, backward seeks and exports
sample the same scene-local time.

```lua
scene:orbit_rings {
  text='ROUND AGAIN', width=720, height=720,
  radius=298, inner_radius=126, rings=3,
  font_family='Source Serif 4 Display', font_size=56,
  ring_colors={'#f20b75', '#fff2e9', '#f20b75'},
  start=.25, entrance_duration=.9, period=10,
}
```

| Option | Default | Meaning |
|---|---|---|
| `text` | Required | Nonempty single-line phrase; complete copies fill each circle. |
| `width`, `height` | `640`, `640` | Local canvas size; rings share its center. |
| `rings` | `3` | Integer count, 1–8. |
| `radius` | `.44 * min(width,height)` | Outer text baseline radius in pixels. |
| `inner_radius` | `.4 * radius` | Inner baseline radius, positive and at most `radius`. A single ring uses `radius`. |
| `font_size` | `40` | Outer ring integer size, 1–512. Inner rings scale proportionally; long phrases shrink to fit. |
| `font_family`, `color` | Theme values | Text styling. |
| `font_weight` | `500` | Integer weight, 1–1000. |
| `ring_colors` | Shared color | Optional array of colors, from inner to outer. |
| `period` | `12` | Seconds per revolution, at least `.001`. |
| `start` | `0` | Nonnegative scene-local seconds. |
| `start_angle` | `-90` | Initial rotation in degrees. |
| `clockwise` | `true` | Direction of the first ring. |
| `alternate` | `true` | Reverse every second ring. |
| `entrance_duration` | `.8` | Seconds to fade and scale into place. `0` makes the rings immediately visible at `start`. |

The background is transparent. Placement and root styling use `x`, `y`,
`opacity`, `name` and `layer_id`. Geometry is fixed during setup, with at most
256 shaped glyphs per ring; excessive density is rejected before creating
scene nodes. Keep enough canvas margin for letters above their baselines.

The result exposes `root`, `layout`, `parts.rings` (the rotating groups), and
`parts.text` (the underlying `text_on_path` components). Flat
`Layercake.components.orbit_rings(parent, options)`, themed factories and
deferred `Layercake.add:orbit_rings {…}` definitions are also supported.
