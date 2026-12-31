# Animated places

Each [built-in background](built-in-shaders.md) fills a shader node with
an animated scene. Add this node before foreground objects.

```lua
local town = scene:shader {
    width = 1280, height = 720,
    source = Layercake.bg.clock_tower {tower_x = 0.76, ivory = "#FFCC77"},
}
town:set_params {rate = 0.5}
```

The clock samples `layercake_time * speed + time_offset`. The default
`time_offset` is 0. Set `speed=0` to hold a frame or use negative speed to
play backward. A fixed `seed` makes each scene reproducible. Set `grain`
(0–0.25) to 0 to remove the texture. Colors accept RGB triples and
`#RRGGBB` strings.

## Night Train

`Layercake.bg.night_train`

Lit carriages travel across a viaduct in front of layered peaks. Change
`windows` (0–2) to dim or brighten the carriages. Set `travel` (0–2) to
change the train and camera motion independently of the sky. The lunar
radius is `moon_size` (0–0.28) in units of node height.

- Defaults are `windows=1.0, travel=1.0, moon_size=0.098, grain=0.016, speed=0.54, seed=239`.
- Palette defaults are `sky={0.034, 0.055, 0.18}`, `mist={0.29, 0.7, 0.85}`, `iron={0.031, 0.044, 0.095}`, `enamel={0.72, 0.13, 0.18}`, `lamp={1.0, 0.81, 0.43}`.

## Clock Tower

`Layercake.bg.clock_tower`

An illuminated dial rises above drifting fog. Use `face_light` (0–1.8) for
the dial and lancet windows, `tower_x` (0–1) for the horizontal position
and `rate` (0–4) for the hands. At `rate=0` the clock stops while mist and
starlight keep moving.

- Defaults are `face_light=1.0, tower_x=0.65, rate=1.0, grain=0.018, speed=0.45, seed=257`.
- Palette defaults are `sky={0.018, 0.098, 0.17}`, `fog={0.21, 0.73, 0.67}`, `stone={0.042, 0.16, 0.2}`, `copper={0.7, 0.42, 0.19}`, `ivory={1.0, 0.88, 0.53}`.

Set `time` for a fixed reading in local 24-hour notation (`"9:15"`,
`"21:15:30"`) or seconds since midnight. The hands show a 12-hour dial
and account for partial hours and minutes. Fog and stars continue moving.

```lua
local tower = scene:shader {
    width = 1280, height = 720,
    source = Layercake.bg.clock_tower {time = "10:10"},
}
tower:set_params {time = true}  -- Read the system's local clock on each evaluated frame.
tower:set_params {time = false} -- Return to the animated dial.
```

With `time=true`, exported frames sample the local time of the rendering
machine. Use a fixed time for repeatable output. Omit `time` or pass `false`
to drive the hands with scene time and `rate`. Only this mode uses `rate`.
