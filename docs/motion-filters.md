# Motion filters

These six [native effects](built-in-effects.md#native-source-processing-filters)
move pixels and their alpha together. Apply them to a visual node or a group
using Vulkan or OpenGL. Give displaced artwork room to move by
placing it inside a larger group with transparent padding.

```lua
local sign = scene:group {
  width=720, height=400,
  effects={Layercake.fx.magnifying_glass {radius=0.16, orbit=0.12, zoom=1.8}},
}
sign:rectangle {x=220, y=120, width=280, height=120, radius=18, fill='#F9A95C'}
sign:text {x=282, y=140, text='OPEN', font_size=56, color='#182136'}

-- Uncomment to hold the lens at one point in its orbit.
-- sign:set_effect_params(1, {speed=0, phase=0.18})
```

## Timing and coordinates

All controls accept reactive values. Shared defaults are `amount=1`, `phase=0`
and `time_offset=0`. Amount mixes the original and filtered captures from 0 to 1.
Each cycle follows `phase + (layercake_time + time_offset) * speed`. Speed is
in cycles per second, time offset in seconds and phase in cycles. Negative
speed plays the motion backward. A zero speed holds the chosen phase.
Phase clamps to ±10,000, speed to ±100 and time offset to ±100,000.

Centers use normalized capture coordinates from 0 to 1, measured from the
upper left. Angles are in degrees. Counts round to the nearest integer and
seeds clamp to 0–65535. Changing a seed selects a repeatable layout.

## Controls

| Filter | Defaults | Behavior and limits |
|---|---|---|
| `kaleidoscope` | `sectors=7, zoom=1.15, angle=15, center_x=0.5, center_y=0.5, speed=0.08` | A rotating slice of the source fills 2–32 mirrored wedge pairs. The image reflects at its bounds. Zoom ranges from 0.25 to 5. Angle selects the starting slice, within ±3600°. |
| `accordion` | `folds=6, compression=0.38, perspective=0.16, shading=0.65, speed=0.18` | The image contracts toward the center in 1–48 vertical pleats. Compression sets the maximum fraction of width lost (0–0.9). Perspective shortens the recessed seams (0–0.65 of the height). Shading ranges from 0 to 1. |
| `magnifying_glass` | `radius=0.24, zoom=2.1, orbit=0.2, rim=0.65, center_x=0.5, center_y=0.5, speed=0.16` | An orbiting magnifying glass enlarges detail by 1–8×. Radius (0.025–0.8) and orbit (0–1) use fractions of the shorter side. Rim controls the metal edge, tick marks and shadow from 0 to 1. Set orbit to zero to inspect a fixed point. |
| `slit_stretch` | `width=0.34, travel=0.28, angle=0, softness=0.08, speed=0.16` | A moving cross-section of the current frame stretches into a band. Angle sets the direction of travel within ±3600°, with 0° running horizontally. Width (0–0.92), travel from center (0–0.49) and feathering (0–0.5) use fractions of the projected span. Feathering stops at the nearer boundary or half the band width. For sampling earlier frames, use `slit_scan`. |
| `broken_mirror` | `size=58, offset=12, rotation=12, bevel=1.5, speed=0.18, seed=569` | Irregular panes move and rotate the image independently. Size sets the pane spacing (12–240 px), offset the orbital radius (0–100 px), rotation the swing (±90°) and bevel the edge width (0–10 px). |
| `paper_shred` | `strips=24, stagger=0.6, flutter=0.4, gap=0.08, speed=0.15, seed=577` | 2–120 strips fall independently and reappear at the top. Stagger varies their start times by 0–1 cycle. Flutter controls lateral sway and shading from 0 to 1. Gap removes 0–0.65 of each strip's width. |
