# Animated objects

See also [device objects](device-objects.md), [animated interfaces](ui-components.md)
and [backgrounds](built-in-shaders.md#animated-backgrounds).

Each object is a transparent group of ordinary vector and text nodes. You
can place it over your own background, animate its controls, or access a
specific part. The following scene places a kitchen scale over a warm wall.

```lua
scene:rectangle {width=1280, height=720, fill="#FFDBAA"}
local scale = scene.add:kitchen_scale {
  x=160, y=90, width=960, height=540, accent="#5FC9BF",
  value=Layercake.state.tween {from=.3, to=1, duration=Layercake.seconds(3)},
}
scale:set_state {speed=.4}
scale.parts.pivot:set {fill="#DE5543"}
```

## Shared controls

- Call `scene.add:toaster {...}` or `Layercake.components.toaster(scene, {...})`.
  All objects support themed factories and return `root`, `add`, `parts`,
  `layout` and `set_state`. The same nodes stay attached throughout playback.
- Set the fixed `width` and `height` at creation. The defaults are 640 × 360.
  Width accepts 64–4096 and height accepts 36–4096. The art is centered and
  scaled uniformly inside a clipped stage. `parts.content` is the clip and
  `parts.art` is the inner group in 640 × 360 coordinates.
- `x`, `y`, `opacity`, `name`, `accent`, `value`, `speed`, `phase` and
  `time_offset` accept [reactive values](reactive-values.md) and patches via
  `set_state`. `value` ranges from 0 to 1. The accent defaults to the theme.
  Objects with inscriptions also accept a `label` of up to 64 characters.
  Short labels read best. Set `font_family` at creation for proportional text.
- The animation samples `phase + (time + time_offset) * speed` in cycles
  using the enclosing scene or sequence clock. `phase` and `time_offset`
  default to zero. Use negative speed for reverse playback, or set `speed=0`
  and animate `phase` manually. Speed accepts ±100 cycles per second,
  phase ±10,000 cycles and offset ±100,000 seconds.

## Kitchen

| Object | Defaults | What value changes | Example parts |
|---|---|---|---|
| 01 `espresso_machine` | `speed=.31, value=.85, label="ARABICA"` | Coffee flow, pressure dials and steam | `badge`, `stream`, `cup` |
| 02 `stand_mixer` | `speed=.47, value=.85` | Whisk rotation, lever position and batter movement | `head`, `lever`, `batter`, `bowl` |
| 03 `simmering_pot` | `speed=.29, value=.9, label="SOUP"` | Flame height, steam and the bouncing lid | `lid`, `pot`, `mark` |
| 04 `toaster` | `speed=.36, value=.92, label="TOAST"` | Slice jump height, lever travel and dial position | `slice1`, `slice2`, `lever` |
| 05 `kitchen_scale` | `speed=.25, value=.83` | Load on the pan, needle angle and kilogram reading | `tray`, `needle`, `reading` |

## Photography and print

| Object | Defaults | What value changes | Example parts |
|---|---|---|---|
| 06 `instant_camera` | `speed=.27, value=1, label="SUMMER"` | Flash rays as a photograph feeds out | `print`, `iris`, `caption` |
| 07 `typewriter` | `speed=.21, value=.85, label="ON THE RECORD"` | Key and hammer travel. The carriage types the first 17 characters and returns. | `carriage`, `copy`, `key_A`, `hammer` |
| 08 `rubber_stamp` | `speed=.4, value=.95, label="APPROVED"` | Ink opacity after the stamp lands | `stamp`, `mark`, `word` |

## Science

| Object | Defaults | What value changes | Example parts |
|---|---|---|---|
| 09 `seismograph` | `speed=.23, value=.92, label="CHANNEL 01"` | Amplitude of the live trace and stylus | `trace`, `arm`, `pen`, `channel` |

## Music, film and mechanics

The [kinetic objects guide](kinetic-objects.md) lists controls and parts for
items 10–16. The music and film group contains `record_player`, `cassette_deck`,
`reel_projector`, `clapperboard` and `metronome`. The mechanical group contains
`newtons_cradle` and `ferris_wheel`.

## Verification

Run the object behavior tests and the background and object render checks on
a desktop with Vulkan and OpenGL.

After [building with GPU tests enabled](../README.md#build-and-test),
run the scene and graphics suites with

```sh
devenv shell -- ctest --test-dir build-native -R '^(engine-scenes|engine-gpu)$' --output-on-failure
```
