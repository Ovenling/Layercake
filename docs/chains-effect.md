# Chains

`Layercake.fx.chains` stretches interlocking metal chains across the front of
an element. Each strap feeds inward from a seeded side, briefly hangs slack,
pulls taut, and holds. The default is matte, corroded rusty metal.

```lua
local art=scene:group {
  x=80,y=180,width=1000,height=560,
  effects={Layercake.fx.chains {
    animation='appear',at=.5,duration=3,
    chain_count=4,link_size=32,thickness=4,seed=23,
  }},
}
art:text {x=120,y=140,width=760,height=170,text='LOCKED',font_size=120,color='#c9ded7'}
-- Patch the authored effect, preserving its other controls:
art:set_effect_params(1,{animation='disappear',at=6})
```

The same effect works on text, shapes, transparent raster images, and groups of
components. It measures the captured **visible alpha bounds** on the GPU and
places the straps near those bounds, continuing toward the capture boundary
as external anchors. Empty artwork stays empty; faint artwork still has bounds.
The source remains beneath the chains, including its original transparency.
Chains may cover previously transparent space and holes.

## Animation and timing

- `animation='appear'`: start with no chains; attach one at a time.
- `animation='disappear'`: remove one chain at a time. The direction is configurable.
- `animation='static'`: draw all chains immediately and hold them still.

`disappear_direction='backwards'` (default) retracts each chain through its entry
side, in reverse attachment order: the exact reversed construction.
`disappear_direction='forwards'` carries the chains out through the opposite
side, in attachment order. Both start fully attached and end empty; this option
does not change appearance or static poses.

`duration` is the total time for the complete set, divided into equal slots.
The first chain starts at `at`; the last finishes at `at+duration`. Completed
chains have no idle movement. There is no simulation history, so seeking and
exporting isolated frames give the same pose as sequential playback.

The native shader clock is `phase + (composition_time + time_offset)*speed`.
`at` and `duration` are measured in seconds on that clock. `speed=0` freezes the
pose at `phase`. To start a shader's clock with a sequence beginning at second
9, set `time_offset=-9`; native shader clocks do not become sequence-local
automatically. Reactive options, including `animation`, can be driven by state.

## Options

| Option | Default | Meaning |
|---|---|---|
| `animation` | `'appear'` | `'appear'`, `'disappear'`, or `'static'` |
| `disappear_direction` | `'backwards'` | `'backwards'` retracts; `'forwards'` exits the opposite side |
| `at` | `0` | Start time on the shader clock |
| `duration` | `3` | Positive total animation duration, in seconds |
| `chain_count` | `4` | Integer from 1 to 16 |
| `link_size` | `28` | Link length in local capture pixels, clamped to 12–128 |
| `thickness` | `4` | Metal rod diameter, clamped to .5–16 and at most 20% of link length |
| `seed` | `23` | Integer from 0 to 65535; routes and material variation |
| `color` | `'#615a50'` | Uncorroded metal color |
| `rust_color` | `'#994722'` | Corrosion color |
| `highlight_color` | `'#d2c2a8'` | Metallic reflection color |
| `rust` | `.7` | Corrosion coverage, clamped to 0–1 |
| `roughness` | `.8` | Surface texture and highlight softness, clamped to 0–1 |
| `shine` | `.35` | Metallic highlight strength, clamped to 0–1 |
| `amount` | `1` | Effect blend, clamped to 0–1; zero is an exact bypass |
| `speed` | `1` | Clock rate, clamped to −100–100 |
| `phase` | `0` | Clock offset, clamped to −10000–10000 |
| `time_offset` | `0` | Seconds added before speed; clamped to −100000–100000 |

Colors accept `'#RRGGBB'` or a three-number RGB array with components from 0 to 1.
Use state values for animated controls. The LuaLS addon supplies option fields
and animation string completions and catches invalid literal modes/types;
integer ranges and positive duration are checked at runtime.

A fixed seed gives the same routes through time. Increasing count retains
existing chain routes, adding more straps. The timeline is redistributed over
the new count, so intermediate poses depend on the count. Rust coordinates
travel with the physical links instead of swimming or changing every frame.

## Other finishes

```lua
-- Polished steel
Layercake.fx.chains {
  animation='static', color='#7b8490', highlight_color='#e8eff7',
  rust=0,roughness=.16,shine=.95,
}
-- Aged gold
Layercake.fx.chains {
  color='#a97e35',rust_color='#665039',highlight_color='#fff0ae',
  rust=.15,roughness=.4,shine=.8,
}
-- Dark iron
Layercake.fx.chains {
  color='#5d6873',highlight_color='#becbd4',rust=.1,roughness=.65,shine=.55,
}
```

## Capture and renderer support

The effect uses the ordinary native-filter capture box and does not expand
layout or add off-canvas pixels. For visible chain tails around a small element,
put it inside a larger, explicitly sized transparent group and apply the effect
to that group. Links are clipped at the capture boundary.

Vulkan and OpenGL with GPU compute and RGBA32F storage textures are supported.
Software rendering reports the native shader as unsupported. Bounds reduction
never reads source pixels back to the CPU. This effect is independent of
`chain_drive`, which follows opacity contours rather than crossing the front.
