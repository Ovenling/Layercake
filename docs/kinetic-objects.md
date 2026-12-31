# Kinetic objects

These seven animated props use native vector shapes and text. Each has a
transparent 640 × 360 stage. Give a prop a different `width` and `height` to fit
and center it in that space. Add a background separately.

```lua
local deck = scene.add:record_player {
  x=40, y=80, width=800, height=450,
  label="SIDE B", accent="#ffbe69", speed=0.55,
}
deck:set_state {value=0.8}

local wheel = scene.add:ferris_wheel {x=840, y=80, width=800, height=450}
-- Hold the wheel one eighth of a turn from its starting pose.
wheel:set_state {speed=0, phase=0.125}
```

## Controls

The clock measures `phase + (time + time_offset) * speed` in cycles. Time is
local to the enclosing scene or sequence. Both `phase` and `time_offset` default
to zero. Speed is in cycles per second and the offset is in seconds. Negative
speed reverses the motion. Set speed to zero to control the pose with phase.

`value` ranges from 0 to 1. Its meaning depends on the prop. `accent` defaults
to the theme's accent color. Three objects display a customizable `label`.
Use short strings to fit the available space. These options also accept
[reactive values](reactive-values.md). The component's `parts` table exposes
the named nodes, including the examples below.

## Music and film

| Component | Defaults | What value controls | Notable parts |
|---|---|---|---|
| 10 `record_player` | `speed=.55, value=.42, label="SIDE A"` | Moves the stylus from the outer grooves toward the center and raises the fader. The side label rotates with the vinyl. | `disc`, `arm`, `stylus`, `label`, `fader` |
| 11 `cassette_deck` | `speed=.45, value=.36, label="MIXTAPE"` | Transfers tape from the left spool to the right. The smaller winding spins faster. | `tape_1`, `tape_2`, `hub_1`, `hub_2`, `indicator`, `label` |
| 12 `reel_projector` | `speed=.32, value=.85` | Sets the brightness of the flickering beam. At zero the reels keep turning with the lamp off. | `beam`, `lens`, `drive_hub`, `reel_1`, `reel_2` |
| 13 `clapperboard` | `speed=.53, value=.9, label="SCENE 01"` | Sets the jaw's maximum opening angle up to 13°. The top bar lifts, pauses, snaps shut and rebounds. | `jaw`, `hinge`, `impact`, `label` |
| 14 `metronome` | `speed=.84, value=.55` | Slides the brass weight up the rod. Speed sets the tempo independently, with two beats per cycle. | `pendulum`, `weight`, `pivot`, `ticks` |

## Mechanics

| Component | Defaults | What value controls | Notable parts |
|---|---|---|---|
| 15 `newtons_cradle` | `speed=.47, value=.85` | Sets the end balls' swing up to 34°. They exchange motion as each reaches the resting position. | `stand`, `arm_1`, `arm_5`, `bob_1`–`bob_5` |
| 16 `ferris_wheel` | `speed=.072, value=.65` | Adjusts the sway of all eight cabins. At zero they stay level as the wheel rotates. | `wheel`, `rim`, `lights`, `cabin_1`–`cabin_8` |
