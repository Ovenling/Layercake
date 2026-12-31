# Scenic backgrounds

These five [built-in backgrounds](built-in-shaders.md) draw opaque landscapes at
the shader node's size. Place the shader first, then add titles or other nodes
above it. No images or external shader files are required.

```lua
local night = scene:shader {
    width = 1920, height = 1080,
    source = Layercake.bg.moonlit_tide {
        moon_x = 0.74, horizon = 0.61, waves = 0.65, mist = "#7770C7",
    },
}
night:set_params {shimmer = 0.7}
```

Each preset samples `layercake_time * speed + time_offset`. Use `speed=0` for a
still, a negative speed to reverse the motion or `time_offset` (default 0) to
choose a different phase. A fixed `seed` reproduces the same scenery at a given
time. Colors accept `#RRGGBB` or RGB triples. Positions are fractions of the
node's width and height measured from the top left. Radii use the node's height
so the sun and moon stay round at different aspect ratios.

## Alpine Glow

`Layercake.bg.alpine_glow {}` places a sunrise above six ridges. Fog drifts
through the valleys at different speeds. Moving `sun_x` also shifts the valley
under the sun. Set `relief` (0–2) to change the peak heights and `mist` (0–1.5)
to adjust the drifting fog and high clouds.

- Defaults are `sun_x=0.67`, `sun_y=0.32`, `sun_radius=0.094`, `relief=1`, `mist=0.65`, `speed=0.35`, `seed=67`.
- Palette defaults are `sky={0.42,0.32,0.63}`, `haze={1,0.55,0.43}`, `sun={1,0.94,0.72}`, `ridge={0.10,0.07,0.23}`.

## Moonlit Tide

`Layercake.bg.moonlit_tide {}` casts a broken path of moonlight over the water.
Set `waves` (0–2) for the roughness of the surface and `shimmer` (0–3) for the
brightness of the reflection. The waterline follows `horizon` (0.1–0.9). Here
`mist` sets the color of the low sky and the reflections.

- Defaults are `horizon=0.54`, `moon_x=0.37`, `moon_y=0.31`, `moon_radius=0.114`, `waves=1`, `shimmer=1`, `speed=0.32`, `seed=71`.
- Palette defaults are `sky={0.013,0.026,0.13}`, `mist={0.23,0.51,0.84}`, `ocean={0.012,0.04,0.14}`, `moon={0.79,0.98,1}`.

## Firefly Garden

`Layercake.bg.firefly_garden {}` draws drifting lights in front of and behind
four rows of grass. The blades sway with `breeze` (0–1.5). Lower
`grass_height` (0–0.8) to leave more room for a title. Adjust `density` (0–1)
for the number of fireflies and `glow` (0–3) for their brightness.

- Defaults are `grass_height=0.4`, `breeze=0.65`, `density=0.78`, `glow=1`, `speed=0.42`, `seed=73`.
- Palette defaults are `sky={0.008,0.072,0.10}`, `mist={0.14,0.54,0.42}`, `grass={0.012,0.112,0.092}`, `light={1,0.94,0.29}`.

## Cloud Sea

`Layercake.bg.cloud_sea {}` layers five banks of sunlit clouds. The far bank
starts at `horizon` (0.12–0.9). Increase `scale` (0.2–4) to widen the lobes or
`billow` (0–2) to raise them. Use `silver_lining` (0–2) to brighten the rims.

- Defaults are `horizon=0.54`, `scale=1`, `billow=1`, `silver_lining=0.8`, `speed=0.22`, `seed=79`.
- Palette defaults are `sky={0.13,0.43,0.89}`, `horizon_color={0.80,0.92,1}`, `shadow={0.42,0.45,0.77}`, `sunlight={1,0.87,0.77}`.

## City Rain

`Layercake.bg.city_rain {}` mirrors three rows of neon towers in rippling
water. Set `horizon` (0.15–0.94) to place the waterline and `skyline` (0–2)
to scale tower heights. `rain` and `reflections` (both 0–2) independently
control the brightness of falling streaks and reflected lights.

- Defaults are `horizon=0.66`, `skyline=1`, `rain=0.72`, `reflections=1`, `speed=0.5`, `seed=83`.
- Palette defaults are `sky={0.048,0.04,0.13}`, `fog={0.50,0.18,0.43}`, `tower={0.027,0.028,0.09}`, `neon={0.08,0.88,1}`, `signage={1,0.27,0.17}`.
