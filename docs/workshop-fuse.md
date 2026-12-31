# Burning fuse

`scene.add:burning_fuse {}` follows a rope with a small flame and seeded sparks,
reveals its charred trail, then ends in a fading burst. The rope is a native
trimmed path; the particles are retained native nodes.

```lua
local fuse = scene.add:burning_fuse {
  width = 640, height = 360, at = .5, duration = 6,
  path = Layercake.path():move_to(50, 210)
    :cubic_to(180, 70, 350, 280, 480, 150),
  burn_duration = 4.5, burst_duration = 1.5,
  flame_color = '#ff8b35', spark_color = '#ffbe60',
}
```

The default canvas is 640×360, with minimum 280×180 and maximum 4096×4096.
`path` is SVG path data or a native `Layercake.Path`, in canvas coordinates.
Use one continuous contour with positive length, wholly inside the canvas.
The path is copied at construction, so editing the caller's path has no effect.
Leave room around it for the flame and burst; the canvas clips all output.

| Option | Default / meaning |
|---|---|
| `at`, `duration` | `.5`, `6` seconds on the containing sequence's clock |
| `progress` | Optional normalized 0..1 pose, overriding the clock |
| `burn_duration` | `.78 * duration`; .001..duration seconds |
| `burst_duration` | Remaining duration; 0 disables the final burst |
| `thickness` | `min(40, max(4, min(width,height)*.018))`; 1..40 |
| `spark_count` | 24; fixed integer 0..96 |
| `seed` | 17; integer 0..2147483646 |
| `intensity` | 1; 0..3, scaling flame and sparks; 0 hides them |
| `burst_size` | `.22 * min(width,height)`; 0..`.45 * min(width,height)` |
| `rope_color`, `char_color` | `#bca77d`, `#51453e` |
| `flame_color`, `core_color`, `spark_color` | `#ff8b35`, `#fff3ba`, `#ffbe60` |
| `text_color`, `title`, `show_label` | Theme muted, `BURNING FUSE`, true |

Burn and burst intervals must fit `duration`. The flame switches to the burst at
the exact burn endpoint, and the burst is extinguished at its endpoint, with
floating-point tolerance scaled to local and global clock magnitude. The same
boundaries apply to explicit progress poses. The final pose is extinguished.
`path`, `spark_count`, canvas and font metrics are fixed after construction;
other documented appearance/timing options support atomic `set_state` updates.
Seeking backward or into a nested sequence produces the same flame and sparks
for the same local time and seed.

`parts` includes `rope`, `rope_edge`, `braid`, `charred`, `ember`, `glow`,
three `flames`, `sparks` with `halo`/`core`, `burst_ring`, `burst`, `title`,
and `status`. `layout` exposes `path_length`, `start`, and `finish`.
See [Motion Workshop](motion-workshop.md) for the full collection.
