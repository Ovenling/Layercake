# Nature and space

These three [backgrounds](built-in-shaders.md#animated-backgrounds) use the shader
node's height as their unit of distance so that a wider canvas reveals
more of the scene. For example, this disk rotates slowly in reverse.

```lua
local galaxy = scene:shader {
    width = 1280, height = 720,
    source = Layercake.bg.spiral_galaxy {
        speed = -0.12, inclination = 30, core = "#FFE7B9",
    },
}
galaxy:set_params {dust = 0.6}
```

All three use `layercake_time * speed + time_offset`. The offset defaults to 0.
Set `speed=0` and adjust `time_offset` to hold a pose. Choose a fixed `seed`
for repeatable detail and set `grain` between 0 and 0.25 for static texture.
Palette entries accept RGB triples and hex colors.

## Nature close-ups

### Jellyfish Bloom

`Layercake.bg.jellyfish_bloom`

`tendrils` (0–1.5) changes the light along the trailing strands, `pulse` (0–1.5) scales the contraction of each bell and `plankton` (0–2) adjusts the drifting specks.

- Defaults are `tendrils=1, pulse=0.85, plankton=0.7, grain=0.013, speed=0.55, seed=269`.
- Palette defaults are `abyss={0.012,0.024,0.13}`, `water={0.045,0.33,0.46}`, `bell={0.58,0.39,1}`, `light={0.34,0.98,0.94}`.

## Space

### Spiral Galaxy

`Layercake.bg.spiral_galaxy`

`arms` (0–2) controls the brightness of the two spiral arms, `dust` (0–1) darkens the dust lanes and `inclination` (0–72 degrees) tilts the disk away from the viewer.

- Defaults are `arms=1, dust=0.82, inclination=47, grain=0.013, speed=0.16, seed=283`.
- Palette defaults are `void_color={0.012,0.01,0.055}`, `halo={0.24,0.33,1}`, `nebula={1,0.17,0.4}`, `core={1,0.77,0.46}`.

### Solar Flares

`Layercake.bg.solar_flares`

`prominences` (0–2) brightens the loops above the surface, `granulation` (0–1.5) sets the surface contrast and `corona` (0–2) scales the surrounding glow.

- Defaults are `prominences=1, granulation=0.84, corona=0.76, grain=0.009, speed=0.29, seed=293`.
- Palette defaults are `night={0.041,0.012,0.072}`, `ember={0.72,0.05,0.021}`, `plasma={1,0.37,0.045}`, `gold={1,0.96,0.51}`.
