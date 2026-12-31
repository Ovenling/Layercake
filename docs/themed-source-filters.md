# Themed source filters

11 animated effects process existing images, native text, shapes and groups
through `Layercake.fx`. They support Vulkan and OpenGL. Software rendering
reports an unsupported-filter error.

```lua
local graphic = scene:group {
  x=80, y=80, width=880, height=530,
  effects={Layercake.fx.steam_veil {amount=1, speed=.2}},
}
graphic:image {x=40, y=40, width=800, height=450, src='graphic.png'}
graphic:set_effect_params(1, {speed=.1})
```

## Animation and focal points

Every numeric control accepts reactive values. Shared defaults are `amount=1`,
`phase=0` and `time_offset=0`. Amount clamps to 0–1; zero reproduces the source
exactly. Motion uses `phase + (composition_time + time_offset)*speed`.
Zero speed freezes motion; negative speed reverses it. Use
`time_offset=-sequence_start` for a sequence-local clock, or animate phase.
Repeated, fractional and reverse seeking are stateless and deterministic.

Phase clamps to ±10, 000, speed to ±100, time offset to ±100, 000 seconds and
seeds to 0–65535. Authored angles clamp to ±3600 degrees; automatic rotations
continue beyond that range. Colors accept `#RRGGBB` or three-number RGB vectors,
clamped component-wise to 0–1. Unknown options and nonfinite values are rejected.

Sonogram exposes animatable `center_x` and `center_y`, normalized from
top-left `(0, 0)` to bottom-right `(1, 1)` and clamped to 0–1. Its default beam
origin is `.5, 1`. Tile effects use local cell centers.

## Heartbeat

Each lane has an independent rhythm. Each new event generates its own lobe
amplitudes, widths, positions, polarity and occasional extra peak. Seeded
interval jitter also prevents a fixed-period train. A common writing head
updates the display while the already drawn trace stays in place.
`variation` controls shape diversity and `rhythm` controls rate diversity.
Even their minimum settings retain different beats and lanes. `seed` fixes
the entire sequence, so reverse seeking reproduces the same history.

## Cooking

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `steam_veil` | `scale=56, density=0.45, drift=0.4, refraction=4, brightness=0.4, speed=0.2, seed=379` | Pale rising wisps drift across and gently refract the graphic. Wisp scale 12–192 px; density, drift and brightness 0–1; refraction 0–24 px. Seed fixes the vapor field. Density 0 is an identity. |
| `knife_cuts` | `size=24, gap=0.08, lift=6, angle=-15, shading=0.6, speed=0.2, seed=383` | Narrow cut strips lift and settle with alternating shadows. Strip width 8–96 px; gap 0–.3 of a strip; lift 0–32 px; angle in degrees; shading 0–1. Seed sets strip phases. |

## Travel

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `luggage_tags` | `size=36, swing=0.3, string_width=0.8, hole=0.08, wear=0.3, speed=0.16, seed=433` | Small hanging tags carry the image and swing on fine strings. Cell size 16–96 px; swing 0–.5 radians; string width .3–2 px; hole radius .025–.13 of a cell; wear 0–1. Seed sets swing and wear. |

## Health

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `heartbeat` | `spacing=28, height=0.35, width=1.3, trail=0.6, glow=0.8, tint={0.2, 1, 0.55}, speed=0.18, variation=1, seed=443, rhythm=0.85` | Independent heartbeat lanes generate distinct rhythms and fresh multi-lobed pulse shapes. Trace spacing 12–80 px; height 0–.5 of spacing, capped to keep the stroke within its lane; width .4–4 px; trail .1–1; glow 0–2; variation and rhythm 0–1. Lower variation/rhythm reduce diversity without collapsing lanes into identical copies. Seed fixes the sequence; tint accepts RGB or hex. |
| `sonogram` | `grain=0.55, frequency=1.5, contrast=1.3, scan=0.6, tint={0.7, 0.85, 0.72}, center_x=0.5, center_y=1, speed=0.2, seed=449` | Fine echo-like grain and a sweeping beam give the image a sonogram texture. Grain and scan 0–1; grain frequency .5–5; contrast .2–3; tint accepts RGB or hex. Seed sets speckle. The default beam origin is bottom-center. |

## Gaming

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `handheld` | `size=4, contrast=1.2, dither=0.7, response=0.4, tint={0.65, 0.8, 0.3}, speed=0.2` | A four-tone handheld screen redraws the image with ordered dithering. Pixel size 2–16 px; contrast .2–3; dither and response 0–1; tint accepts RGB or hex. Tone selects one of four palette levels. |
| `damage_flash` | `force=0.6, width=0.12, shake=5, tint={1, 0.13, 0.08}, scanlines=0.25, speed=0.25` | A rhythmic impact adds a colored edge flash and a brief screen shake. Force 0–1.5; edge width .02–.4 of the capture; shake 0–24 px; scanlines 0–.8; tint accepts RGB or hex. Force 0 is an identity. |

## Programming

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `binary_stream` | `size=14, flow=0.7, density=0.85, contrast=1, brightness=1.2, speed=0.3, seed=461` | Columns of source-colored zeroes and ones flow through the image. Cell height 8–48 px, width .75 of height; flow 0–2; density 0–1; contrast .2–3; brightness .2–3. Seed controls column speeds and glyph distribution. |
| `syntax_highlight` | `size=14, indent=0.3, density=0.8, brightness=1.2, palette=0.65, speed=0.22, seed=463` | Indented rows of colored code-like tokens rebuild the graphic. Cell height 8–48 px, width .75 of height; indent and density 0–1; indentation spans up to eight cells; brightness .2–3; palette 0–1. Seed sets indentation and token groups. |
| `byte_blocks` | `size=20, gap=0.12, packing=0.85, pulse=0.6, brightness=1.2, speed=0.2` | Tiny eight-bit blocks encode source brightness as pulsing binary patterns. Cell height 10–64 px, width .75 of height; gap .02–.4; packing .4–1; pulse 0–1; brightness .2–3. Each cell displays the eight bits of its sampled luminance. |
| `data_packets` | `size=24, packet_length=0.6, trail=0.4, jitter=0.35, brightness=1.3, speed=0.25, seed=467` | Colored packets move along parallel lanes through the captured graphic. Lane height 10–64 px and packet period twice the height; packet length .15–.8 of a period; trail and jitter 0–1; brightness .2–3. Seed sets lane direction and motion. |

## Capture, transparency and validation

Heartbeat and Sonogram preserve the original source alpha.
The other effects displace or reconstruct coverage. Empty input remains
transparent, output is premultiplied, and group opacity applies once.
Use explicit capture dimensions and padding for displaced graphics; capture
boundaries clip the result. Filters run in authored order, parameter updates
merge, direct image filtering matches grouped filtering, and siblings are unchanged.

After [building with GPU tests enabled](../README.md#build-and-test),
run the scene and graphics suites with

```sh
devenv shell -- ctest --test-dir build-native -R '^(engine-scenes|engine-gpu)$' --output-on-failure
```

Render tests cover every
control, forward/reverse clocks, opacity, empty input, stacking, text, shapes
and zero-amount bypass.
