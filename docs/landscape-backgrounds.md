# Illustrated landscapes

These six [built-in backgrounds](built-in-shaders.md) draw opaque scenes on a
`scene:shader` node. They need no external textures. In this example,
`cabin_x = 0.74` places the cabin 74% of the way across the node, leaving
space on the left for a title.

```lua
local winter = scene:shader {
    width = 1280, height = 720,
    source = Layercake.bg.snow_cabin {
        cabin_x = 0.74, sky = "#171435", snow = 0.6,
    },
}
winter:set_params {windows = 1.3}
```

Each scene uses `layercake_time * speed + time_offset`. The default
`time_offset` is 0. Set `speed=0` to freeze the scene or use a negative value
to reverse its motion. Keep `seed` fixed to reproduce the same details when
seeking. Set `grain=0` for a smooth finish or raise it up to 0.25. All palette
entries accept RGB triples and hex colors. Numeric controls support
[reactive values](reactive-values.md).

| Background | Controls and defaults | Palette defaults |
|---|---|---|
| `maple_grove` | `foliage=1` sets the canopy depth (0–1.5), `leaves=0.8` selects the fraction of falling leaves (0–1), `breeze=0.8` sets horizontal drift and sway (0–2). `speed=0.37`, `grain=0.027`, `seed=109` | `sky={1,0.88,0.61}`, `bark={0.2,0.08,0.13}`, `gold={1,0.63,0.07}`, `scarlet={0.84,0.1,0.07}` |
| `snow_cabin` | `snow=0.9` sets snowfall opacity (0–2), `windows=1` sets window brightness (0–2), `cabin_x=0.62` positions the cabin. `speed=0.35`, `grain=0.017`, `seed=113` | `sky={0.12,0.16,0.42}`, `ice={0.84,0.91,1}`, `wood={0.32,0.12,0.18}`, `fire={1,0.6,0.12}` |
| `boreal_night` | `aurora=1` brightens the moving curtains of light (0–2), `trees=1` scales pine height (0–1.7), `stars=0.7` controls starlight (0–2). `speed=0.28`, `grain=0.012`, `seed=127` | `sky={0.025,0.018,0.13}`, `pine={0.003,0.048,0.09}`, `mint={0.1,1,0.68}`, `violet={0.44,0.16,0.85}` |
| `coral_reef` | `shafts=0.9` brightens the sunbeams (0–2), `coral_height=1` scales coral branches (0–2), `fish=1` sets shoal opacity (0–1). `speed=0.32`, `grain=0.014`, `seed=131` | `deep={0.018,0.083,0.25}`, `surface={0.04,0.8,0.82}`, `coral={1,0.24,0.29}`, `shoal={1,0.78,0.14}` |
| `wildflower_hills` | `flowers=1` adjusts poppy and daisy opacity (0–2), `breeze=0.85` sets flower sway (0–2), `rolling=1` scales hill relief (0–2). `speed=0.33`, `grain=0.022`, `seed=149` | `sky={0.23,0.72,0.94}`, `grass={0.48,0.74,0.21}`, `shadow={0.037,0.25,0.24}`, `poppy={1,0.16,0.18}`, `cream={1,0.98,0.82}` |
| `ringed_planet` | `rings=1` sets ring opacity (0–1), `radius=0.28` sets the planetary radius in node heights (0.02–1), `tilt=-18` rotates the planet and rings in degrees. `speed=0.18`, `grain=0.012`, `seed=167` | `space={0.023,0.019,0.063}`, `gas={0.18,0.39,0.63}`, `sand={1,0.62,0.33}`, `ice={1,0.91,0.72}` |
