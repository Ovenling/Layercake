# Motion Workshop

Three animated components for mechanical counting, hand-drawn tallies and burning
paths. All use native editable nodes and deterministic local time.

| Component | Animation | API guide |
|---|---|---|
| `mechanical_odometer` | Rolling drums with carries and fractional digits | [Mechanical](workshop-mechanical.md) |
| `tally_marks` | Groups of five with an animated crossing stroke | [Tally marks](workshop-flow.md) |
| `burning_fuse` | A flame follows and consumes a path, ending in a burst | [Fuse](workshop-fuse.md) |

```lua
return Layercake.composition {
  width = 1280, height = 720, fps = 60, duration_in_frames = 480,
  setup = function(scene)
    local ui = scene.add:with_theme {accent = '#e4bc78'}
    ui:mechanical_odometer {
      x = 320, y = 160, width = 640, height = 400,
      digits = 6, fractional_digits = 2, from = 999.95, to = 1000.15,
      at = .5, duration = 6.5,
    }
  end,
}
```

Use `at` and `duration` in seconds, or an explicit `progress` from 0 to 1.
Inside a sequence, timing uses that sequence's clock. Handles expose `root`,
`parts`, `layout`, `add` and atomic `set_state(patch)`. Structural counts and
canvas/font metrics are fixed as documented in each guide.
The shipped LuaLS addon supplies constructor, option and state types.
