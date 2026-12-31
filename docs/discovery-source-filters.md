# Discovery source filters

Nine animated source effects cover food and drink, nature,
video games, AI, and colorful abstract graphics. Apply them through `Layercake.fx` to an
image, native text, shapes or an explicitly sized group. They support Vulkan
and OpenGL; software rendering reports an unsupported-filter error.

```lua
local graphic = scene:group {
  x=80, y=80, width=880, height=530,
  effects={Layercake.fx.candy_stripes {width=32, twist=.7, gloss=.8}},
}
graphic:image {x=40, y=40, width=800, height=450, src='graphic.png'}
graphic:set_effect_params(1, {speed=.1})
```

## Shared animation and composition

All numeric controls accept reactive values. `amount=1`, `phase=0` and
`time_offset=0` are shared defaults. Amount clamps to 0–1; zero exactly bypasses
the effect. Motion uses `phase + (composition_time + time_offset)*speed`.
Zero speed freezes motion; negative speed reverses it. Use
`time_offset=-sequence_start` for a local clock, or animate phase directly.
Rendering is stateless and deterministic under repeated and reverse seeking.

Phase clamps to ±10, 000, speed to ±100, time offset to ±100, 000 seconds, and seeds
to 0–65535. Colors accept `#RRGGBB` or three-number RGB vectors. Unknown options,
nonfinite values, wrong numeric types and invalid colors are rejected.
`set_effect_params` merges updates; filter arrays run in authored order.

Global focal-point effects expose animatable `center_x` and `center_y` in
normalized capture coordinates: `(0, 0)` top-left, `(1, 1)` bottom-right.
Their exact defaults and bounds are listed below. All output is premultiplied,
empty captures stay transparent, and group opacity applies once.
Coverage-changing effects need padding for motion beyond the source silhouette;
capture boundaries clip the result.

AI names describe visual themes.


## Food and drink

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `candy_stripes` | `speed=0.18, width=24, twist=0.6, gloss=0.75, contrast=0.7, angle=35, tint={0.85, 0.04, 0.12}` | Glossy peppermint ribbons bend across the source silhouette in alternating cream and candy colors, with moving cylindrical highlights. width 8-64 pixels; twist, gloss, contrast 0-1; angle -180 to 180 degrees. |

## Nature

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `braided_stream` | `scale=80.0, width=0.28, meander=0.65, refraction=7.0, foam=0.6, angle=12.0, tint={0.35, 0.85, 1.0}, seed=647.0, speed=0.18` | Threads the source through broad meandering water channels with forked paths, moving refraction, and pale foam along the banks. scale 20–180 px; width 0.08–0.48 of channel spacing; meander 0–1.5; refraction 0–20 px; foam 0–1; angle −180–180 degrees; seed 0–65535. |

## Videogame

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `voxel_relief` | `size=18.0, height=0.65, bevel=0.12, light_angle=-35.0, shade=0.7, perspective=0.55, speed=0.16` | Rebuilds captured colors as staggered isometric voxel columns with luminance-driven height, visible side faces, bevels, and travelling light. size 8–64 px; height 0–1; bevel 0–0.3; light_angle −180–180 degrees; shade 0–1.5; perspective 0.15–1. |
| `speed_boost` | `stretch=24.0, streaks=0.75, separation=0.55, pulse=0.65, angle=0.0, tint={0.3, 0.8, 1.0}, speed=0.25` | Adds directional racing streaks, source-colored motion trails, and separated color edges with an analytic acceleration pulse. stretch 0–64 px; streaks 0–1; separation 0–1; pulse 0–1; angle −180–180 degrees. |
| `respawn_dither` | `size=4.0, progress=0.65, scatter=14.0, glow=0.7, band=0.3, angle=90.0, tint={0.4, 0.9, 1.0}, seed=673.0, speed=0.18` | Scattered cells assemble along a bright dithered edge and settle into the exact source pixels. Progress 0 hides the source and progress 1 completes the reveal. size 2–12 px; progress 0–1; scatter 0–40 px; glow 0–2; band 0.05–0.8 of the source extent; angle −180–180 degrees; seed 0–65535. |

## AI

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `neural_paths` | `spacing=48, synapse=2.4, branching=0.65, activation=0.85, retention=0.28, tint={0.2, 0.95, 1}, seed=701, speed=0.18` | A layered, irregular branching network carries bright activation pulses over source-derived colors. Spacing 20-120 px; synapse radius .6-6 px; branching and retention 0-1; activation 0-2. |
| `tensor_planes` | `planes=5, spacing=12, angle=-25, grid=0.45, depth_shade=0.65, speed=0.16` | Source luminance bands separate into an angled stack of matrix planes with fine component divisions and depth shading. Planes 2-8 rounded; plane spacing 0-48 px; angle -3600 to 3600 degrees; grid and depth_shade 0-1. |

## Colorful abstract

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `op_checker` | `size=48, bend=0.65, contrast=0.8, colorize=0.8, angle=18, first_color={1, 0.12, 0.5}, second_color={0.05, 0.88, 0.95}, speed=0.12` | A broad, bending checker field switches the source between complementary color treatments, retaining the original detail and silhouette. Checker size 12-160 px; bend, contrast and colorize 0-1; angle -3600 to 3600 degrees. |
| `chromatic_rings` | `spacing=42, eccentricity=0.35, wave=0.45, softness=0.25, colorize=0.85, center_x=0.5, center_y=0.5, first_color={1, 0.1, 0.4}, second_color={0.05, 0.8, 1}, third_color={1, 0.82, 0.12}, speed=0.14` | Broad eccentric rings carry a vivid three-color wash through the source, with softly rippling boundaries and preserved image detail. Ring spacing 12-160 px; eccentricity -.8 to .8; wave and colorize 0-1; softness .02-.5 of a color band; normalized centers 0-1. |

## Transparency and validation

Candy Stripes, Neural Paths, Op Checker and Chromatic Rings preserve source alpha.
The other effects may displace or reconstruct coverage. Broad materials keep
source detail; object and cell treatments intentionally trade detail for structure.

After [building with GPU tests enabled](../README.md#build-and-test),
run the scene and graphics suites with

```sh
devenv shell -- ctest --test-dir build-native -R '^(engine-scenes|engine-gpu)$' --output-on-failure
```

Tests cover every specific numeric
and color control, clocks, repeat/reverse seeks, bypass, empty input, opacity,
effect stacking, direct image/group equivalence and native text/shapes.
