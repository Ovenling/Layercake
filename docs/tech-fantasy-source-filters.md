# Tech and fantasy source filters

5 animated effects process existing images, native text, shapes and groups
through `Layercake.fx`. They support Vulkan and OpenGL. Software rendering
reports an unsupported-filter error.

```lua
local graphic = scene:group {
  x=80, y=80, width=880, height=530,
  effects={Layercake.fx.microchip {amount=1, speed=.2}},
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

Spell Circle exposes animatable `center_x` and `center_y`, normalized from
top-left `(0, 0)` to bottom-right `(1, 1)` and clamped to 0–1. Defaults are `.5,.5`.

## Tech

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `microchip` | `size=48, pins=8, etch=0.65, shine=0.7, speed=0.18, seed=521` | The image becomes silicon dies with connector pins and scanning etched logic. Die cell 20–96 px; pins per edge rounded to 3–12; etch and shine 0–1. |
| `fiber_optics` | `spacing=6, bend=8, focus=0.5, glow=0.8, speed=0.25, seed=523` | Fine curved source-colored fibers carry concentrated pulses of light. Fiber spacing 3–24 px; bend 0–24 px; focus and glow 0–1. |
| `logic_gates` | `size=40, weight=1.4, activity=0.7, brightness=1.3, speed=0.22, seed=541` | AND, OR and inverter symbols rebuild the image with changing logic states. Gate cell 16–80 px; stroke width .4–4 px; activity 0–1; brightness .2–3. |

## Fantasy

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `spell_circle` | `radius=0.42, rings=4, symbols=12, width=1.2, glow=0.8, tint={0.65, 0.4, 1}, center_x=0.5, center_y=0.5, speed=0.15` | Counter-rotating rings and angular sigils illuminate an adjustable spell center. Radius .15–.9 of the shorter side; rings rounded to 2–6; symbols rounded to 5–24; stroke .4–4 px; glow 0–1; centers 0–1; tint accepts RGB or hex. |
| `dragon_embers` | `size=38, cracks=0.07, heat=0.8, speed=0.2, seed=571, charring=0.55` | Charred plates split along glowing seams as heat travels beneath the image. Plate scale 12–96 px; crack width .02–.2; heat and charring 0–1. Seed fixes plate boundaries. |

## Capture, transparency and validation

Spell Circle and Dragon Embers preserve the original source alpha.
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
