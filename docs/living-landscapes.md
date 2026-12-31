# Living landscapes

These two [backgrounds](built-in-shaders.md) draw a field in the wind and
an erupting volcano. Set a palette color with a hex string or an RGB triple.

```lua
local field = scene:shader {
    width = 1280, height = 720,
    source = Layercake.bg.wheat_field {straw = "#FFD363", gusts = 0.7},
}
field:set_params {sun_radius = 0.12}
```

Each preset uses `layercake_time * speed + time_offset`. The default
`time_offset` is 0. Freeze a scene with `speed=0` or reverse it with negative
speed. The same `seed` reproduces the details on every seek. Adjust the
static texture with `grain` from 0 to 0.25.

| Background | Controls and defaults | Palette defaults |
|---|---|---|
| `wheat_field` | `ears=1` sets wheat head opacity (0–1), `gusts=0.9` sways the stalks (0–1.6), `sun_radius=0.093` sets the sun's radius in node heights (0–0.25). `speed=0.41`, `grain=0.022`, `seed=227` | `sky={0.22,0.38,0.67}`, `haze={1,0.61,0.34}`, `straw={1,0.78,0.29}`, `earth={0.35,0.14,0.095}` |
| `volcanic_island` | `lava=1` brightens lava channels and the crater (0–2), `smoke=0.9` controls plume opacity (0–1), `sparks=0.9` brightens airborne embers (0–2). `speed=0.41`, `grain=0.017`, `seed=229` | `night={0.065,0.048,0.19}`, `horizon={0.91,0.21,0.32}`, `basalt={0.039,0.027,0.095}`, `molten={1,0.28,0.032}` |
