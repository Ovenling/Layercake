# Animation tool components

Two authored illustrations for animation tutorials and motion graphics. These builders do not capture pointer input or edit other scene nodes. Use `scene.add:<name>{...}` and edit the retained nodes through `component.parts`.

Common options:

- `width=640`, `height=360`, each up to 4096. Minimum size is 320×240.
- Fixed integer `font_size=16` (8–128), `font_family` and `font_weight=500` (1–1000).
- `color`, `accent`, `muted_color`, `surface_color`, `grid_color` and `title`.
- `progress` from 0 to 1. By default, progress is local time divided by three seconds, clamped to that range.
- `x`, `y` and `opacity` support reactive values and atomic `set_state` updates.

| Builder | Authored controls | Editable parts |
|---|---|---|
| `bezier_editor` | Exactly four `points={{x,y},...}`, with coordinates from 0 to 1. `progress` evaluates the cubic parameter directly. Default points: (0,0), (.22,.92), (.78,.08), (1,1). | `curve`, `control`, `handles[i].dot/label`, `marker`, `grid`, `readout` |
| `easing_graph` | `curve='in_out_cubic'` names a built-in `Layercake.animation.easing` function. Overshoot expands the vertical range. The marker evaluates the actual function at `progress`. | `curve`, `marker`, `guides`, `zero`, `one`, `grid`, `readout` |

Bézier handle labels use native font measurement to reserve transparent gaps in the grid, control polygon and cubic curve. The geometry itself is cut around the label bounds with a three-pixel breathing space, preserving the underlying scene through translucent panels. The retained path nodes and their label gaps update together when points move.

```lua
local M=Layercake
local curve=scene.add:bezier_editor{
  width=640,height=360,
  progress=M.state.derived(function(ctx)return (ctx.time/4)%1 end),
  points={{x=0,y=0},{x=.15,y=1},{x=.85,y=0},{x=1,y=1}},
}
curve:set_state{accent='#f2cb77'}
```

Every builder retains its native topology and clips content to its canvas. Invalid patches preserve the previous valid view. Dimensions, fonts and the explicitly fixed options cannot change after construction; caller tables are copied.

Native checks cover curve coordinates, measured label gaps, invalid-state rollback, retained nodes and arbitrary seeking. The optional GPU test compares software and Vulkan renders.
