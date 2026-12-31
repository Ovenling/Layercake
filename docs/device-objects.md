# Animated devices

These three [animated objects](animated-objects.md) use ordinary vector and
text nodes. Each has a transparent 640 × 360 stage that scales uniformly to
fit the requested size. Use a component's `parts` to address individual
elements.

```lua
local radio = scene.add:transistor_radio {
  x=80, y=40, width=960, height=540,
  accent="#78F2D0", label="LATE FM", value=.72,
}
radio:set_state {speed=.3}
radio.parts.handle:set {stroke="#764039"}
```

The animation clock uses `phase + (time + time_offset) * speed` in cycles.
Set `speed=0` to hold a pose, or use a negative speed to reverse it. Both
`phase` and `time_offset` default to zero. Set `value` between 0 and 1 to
control the mechanism described below. `accent` defaults to the theme color.
The radio and printer accept a custom `label`.

| Device | Defaults | What value changes | Example parts |
|---|---|---|---|
| 01 `desk_fan` | `speed=1.36, value=.72` | Scales rotor speed and airflow, and moves the switch across the base. | `rotor`, `guard`, `badge`, `switch` |
| 02 `transistor_radio` | `speed=.46, value=.63, label="FM STEREO"` | Tunes the receiver along the 88–108 MHz scale and drives the speaker and meter response. | `speaker`, `scale`, `needle`, `label` |
| 03 `dot_matrix_printer` | `speed=.48, value=1, label="MATRIX 24"` | Sets the width of the printed area. The head prints in both directions and paper feeds at each turn. | `head`, `rail`, `sheet`, `lamp` |
