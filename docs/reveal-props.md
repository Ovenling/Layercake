# Paper shredder

`paper_shredder` feeds artwork through a slot, reveals matching strips below,
then lets them fall out of the canvas. See [Motion props](motion-props.md) for
common timing, retained parts, themes, and state updates.

```lua
scene.add:paper_shredder {
  width=640, height=420, at=.5, duration=5.5, strips=16, seed=27,
  content=function(parent, width, height)
    parent.add:rectangle {width=width, height=height, fill='#e4ecd8'}
    parent.add:number_display {width=width, height=height, value=42}
  end,
}
```

Default dimensions are 640 × 420, with a minimum of 280 × 220. Supported options:

- Placement, opacity, name, font options, `at`, `duration`, and normalized `progress`.
- `paper_color`, `color` (artwork ink), `accent`, `edge_color`, and `surface_color`.
- `title` and `subtitle` for the built-in artwork.
- `strips`: default 16, range 2–32; fixed after creation.
- `seed`: default 27, range 0–2147483646; fixed; varies each strip's drift and rotation.
- `slot_color`: default `#111923`.
- `content(parent, width, height)`: fixed callback for arbitrary embedded Layercake content.

The callback runs once for the intact sheet and once per strip. Use its local
dimensions and deterministic artwork so every copy matches. Avoid external side
effects or playing audio inside this callback. It never runs during seeking.

Parts include `paper`, `artwork`, `upper`, `lower`, `strip_layer`,
`strips[i].root`, `strips[i].clip`, `strips[i].artwork`, `body`, `slot`,
`indicator`, `readout`, and `roller`.
