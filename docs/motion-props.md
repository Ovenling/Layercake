# Motion props

Seven reusable components for interaction demos, paper, tabletop scenes,
and simulations. All use retained native nodes and support software and Vulkan
rendering.

| Family | Builders | Guide |
|---|---|---|
| Input and communication | `gesture_demonstrator`, `keyboard_visualizer`, `voice_note` | [Interaction props](interaction-props.md) |
| Paper | `paper_shredder` | [Reveal props](reveal-props.md) |
| Tabletop | `playing_card_hand` | [Tabletop props](tabletop-props.md) |
| Simulations | `dice_roll`, `galton_board` | [Simulation props](simulation-props.md) |

```lua
local keyboard = scene.add:keyboard_visualizer {
  x = 80, y = 100, at = 1, duration = 4,
  presses = {
    {at = 0.5, duration = 1.5, 'Control'},
    {at = 0.8, duration = 0.4, 'C'},
  },
}
local dice = scene.add:dice_roll {
  x = 80, y = 520, results = {6, 2, 4}, seed = 31,
  at = 2, duration = 3,
}
```

Each builder returns `root`, editable `parts`, `layout`, `add`, and
`set_state(patch)`. Styles inherit the normal component theme. Placement,
dimensions, fonts, timing, and supported family options are validated before
nodes are created. Unknown fields are rejected. Patches are validated before
publishing, so a rejected patch leaves the previous state intact.

`at` and `duration` use seconds in the enclosing sequence's clock. Optional
`progress` overrides that clock with a normalized value from 0 to 1. Backward
seeks and repeated frames reconstruct the same pose; simulations use a seed and
analytic trajectories rather than accumulated frame state. The final pose stays
visible, except for objects deliberately removed by the animation.

Dimensions, font configuration, and structural inputs are fixed after creation.
Each guide identifies additional fixed fields. Colors, timing, and supported
data values can be changed with `set_state`, including reactive state values.
For different dimensions or structural counts, construct another instance.

Cards and dice use projected vector geometry. A voice
note visualizes supplied samples or audio-analysis data; it does not play audio
automatically. Add an audio track separately when needed.
