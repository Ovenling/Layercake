# Frayed Fabric

Loose animated threads follow opacity outlines, including internal cutouts and the physical edges of opaque images. Use `Layercake.fx.frayed_fabric`. It supports Vulkan and OpenGL; software rendering reports this native filter as unsupported.

```lua
local artwork = scene:group {
  x=80, y=80, width=840, height=520,
  effects={Layercake.fx.frayed_fabric {
    strand_length=12, density=.7, speed=.5,
    color='#ebd6a8', accent_color='#91663d',
  }},
}
artwork:image {x=24, y=24, width=792, height=472, src='graphic.png'}
artwork:set_effect_params(1, {gust=1})
```

## Common controls

The effect accepts `amount=1`, `width=28`, `color`, `accent_color`, `seed`, `speed=.5`, `phase=0`, and `time_offset=0`. Colors accept RGB vectors or hex strings. Numeric and color parameters can be reactive or changed with `set_effect_params`.

The animation clock is `phase + (composition_time + time_offset)*speed`. Zero speed freezes the effect; negative speed reverses it. All random variation is seeded and seekable. Amount clamps to 0–1 and zero is an exact bypass. Width clamps to 4–28 captured-layer pixels. Speed clamps to −100–100, phase to −10,000–10,000, time offset to −100,000–100,000 seconds, and seed to 0–65535.

Allow at least `width/2 + 2` transparent pixels around a source to see outward details. Use a larger group as above when filtering an image that fills its own bounds. Output clips at the capture bounds. Stacked effects need the sum of their margins.

The effect composites over the source and can expand its coverage. Empty input stays empty. Interior RGB changes do not become edges. Frayed Fabric keeps stable contour anchors and smooth headings through corners; adjacent outlines can contribute overlapping threads. Anchor spacing is adjusted to fit whole slots into each closed loop.

Frayed Fabric gives loose threads independent lengths, phases, and bending.

## Controls

`Layercake.fx.frayed_fabric` — Loose threads flutter independently, bunch together, and relax in passing gusts.

| Control | Default | Range |
|---|---|---|
| `strand_length` | `10` | 3–14 px |
| `density` | `0.7` | 0–1 |
| `wind` | `0.75` | −2–2 |
| `gust` | `0.65` | 0–1 |
| `thickness` | `0.8` | .4–2 px |
| `color` | `{0.92, 0.84, 0.66}` | RGB, 0–1 |
| `accent_color` | `{0.57, 0.4, 0.24}` | RGB, 0–1 |
| `seed` | `1199` | 0–65535 |

## Validation

After [building with GPU tests enabled](../README.md#build-and-test),
run the scene and graphics suites with

```sh
devenv shell -- ctest --test-dir build-native -R '^(engine-scenes|engine-gpu)$' --output-on-failure
```

Tests cover parameters, colors, opacity, holes, physical borders, empty input, retained animation versus isolated seeks, reverse playback, stacking, bypass, and translation.
