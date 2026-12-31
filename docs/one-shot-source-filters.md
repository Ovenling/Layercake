# One-shot source filters

Play each effect once by animating `progress` from 0 to 1. The same progress,
source, and seed produce the same frame when you preview, scrub, or export.
The shaders run on Vulkan and OpenGL.

| Filter | What it does |
| --- | --- |
| `fireworks` | Launches one or more rockets that each burst into a crown of colored trails and sparks. |
| `explosion` | Expands a flash into billowing flame and smoke. |
| `glass_break` | Fractures the source into angular shards that rotate and fall. |
| `shockwave` | Sends a bright expanding ring through the source and distorts nearby pixels. |
| `confetti_burst` | Fans out colored paper pieces that tumble and fall. |
| `glitter_burst` | Sprays bright glitter that twinkles as it disperses. |
| `lens_flash` | Flashes a bright flare with light streaks and reflections. |
| `paper_tear` | Splits source artwork along a jagged seam and pulls the pieces away. |
| `pixel_scatter` | Breaks the source into square fragments that disperse. |
| `sticker_peel` | Lifts a corner, curls the artwork away, and exposes its backing. |
| `tile_reveal` | Flips a wave of tiles into place to reveal the artwork. |
| `prism_split` | Fans the artwork into colored panes that converge back into the original. |

## Play a burst

Apply the filter to a group and leave room inside the capture for the full
effect. For a standalone burst, use a transparent rectangle as the source and
composite the resulting group over your scene.

```lua
local progress = Layercake.state.tween {
  from = 0,
  to = 1,
  at = Layercake.seconds(0.25),
  duration = Layercake.seconds(2),
  easing = "linear",
}
local burst = scene:group {
  width = 1280,
  height = 720,
  effects = {
    Layercake.fx.fireworks { progress = progress, count = 3, seed = 17 },
  },
}
burst:rectangle { width = 1280, height = 720, fill = "transparent" }
```

Fireworks defaults to one rocket. Set `count` to launch up to eight rockets in
one effect. The renderer rounds the count to the nearest whole number and clamps
it to 1–8. All rockets launch and burst together using the same `progress`.
Multiple rockets are spaced horizontally around `center_x` where room allows
and burst at the height set by `center_y`.

For effects that transform artwork, place the artwork in the filtered group.
Leave transparent padding for movement and keep the background behind the group.

## Shape a burst

Pass a primitive as `shape` to spread Fireworks or Confetti Burst particles
along its outline. Use an existing line, rectangle, ellipse, polygon, star,
or path from the scene, or use `Layercake.add` to define a shape without adding
a layer. You can also supply a `PathGeometry` with positive, finite length.

```lua
local fireworks = Layercake.fx.fireworks {
  progress = progress,
  shape = Layercake.add:star {
    width = 180,
    height = 180,
    points = 5,
    outer_radius = 90,
    inner_radius = 42,
  },
}
local confetti = Layercake.fx.confetti_burst {
  progress = progress,
  shape = Layercake.add:rectangle {
    width = 220,
    height = 146,
    radius = 26,
  },
}
```

Use `scene:line { x1 = 0, y1 = 0, x2 = 160, y2 = 80 }` for a straight segment or
`scene:polygon { points = 6, radius = 80 }` for a regular polygon. Both also work
with the bound `scene.add` and detached `Layercake.add` constructors.

Use an existing group or `Layercake.add:group { children = { ... } }` to combine
multiple outlines into one burst. Every group needs at least one child and can
contain lines, rectangles, ellipses, polygons, stars, paths, or nested groups.

```lua
local outline = Layercake.add:group {
  children = {
    Layercake.add:rectangle {
      width = 240,
      height = 160,
      radius = 28,
    },
    Layercake.add:line {
      x = 55,
      y = 72,
      x1 = 0,
      y1 = 0,
      x2 = 130,
      y2 = 0,
    },
  },
}
local fireworks = Layercake.fx.fireworks {
  progress = progress,
  shape = outline,
}
```

Each rocket uses the same outline. Layercake samples local geometry and
transforms when you assign `shape`, preserving each child’s placement relative
to its parent. Position the burst with `center_x` and `center_y`. Use
`node:set_effect_params(1, { shape = new_shape })` to pick up later geometry
changes, or pass `shape = false` to restore the standard burst.

## Set the effect parameters

| Option | Default | Meaning |
| --- | --- | --- |
| `progress` | `0` | Normalized position in the effect, clamped to 0–1. |
| `amount` | `1` | Blend with the original source, clamped to 0–1. At 0, the effect is bypassed. |
| `center_x`, `center_y` | `0.5`, `0.5` | Origin in capture coordinates from the top left, normalized to 0–1. |
| `scale` | `1` | Changes the size and reach of the effect. |
| `seed` | Varies by effect | Chooses a repeatable arrangement for a given set of controls. |
| `color`, `accent` | Vary by effect | Main and highlight colors. Use a `#RRGGBB` string or a three-number RGB vector. |

Numeric and color controls accept reactive values. Use
`node:set_effect_params(1, { progress = progress })` to update the first filter
while preserving its other options. At full `amount`, Tile Reveal starts
transparent and reveals the source by progress 1. Glass Break,
Paper Tear, Pixel Scatter, and Sticker Peel start with the source and leave a
transparent capture. The other effects show the original source at both
endpoints.
