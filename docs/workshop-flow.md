# Workshop tally marks

The `tally_marks` constructor uses retained native nodes through `Layercake.components`,
`scene.add`, and themed factories. Handles expose `root`, `parts`, `layout`, bound
`add`, and atomic `set_state`. Canvas defaults to 640×400. Common options are `x`,
`y`, `opacity` (0–1), `name`, fixed `width`, `height`, `font_size` (8–128),
`font_family`, and `font_weight` (1–1000). Colors accept normal Layercake colors.
`at` defaults to .5 local seconds; `duration` defaults to 6 positive seconds
(.001–86400). `progress` (0–1) overrides the clock. Seeking and nested sequences
are deterministic. Options not marked fixed may change through `set_state`.
Unknown fields and invalid values fail before retained nodes or state are
published.

## tally_marks

Minimum 240×180. `count` is an integer 0–capacity (default 23). Fixed `capacity`
defaults to 40 (1–100), and fixed `columns` defaults to min(4,ceil(capacity/5))
(1–10 and no greater than group count). Every cell needs at least 36×26 pixels;
reduce capacity/columns for small canvases. `stroke_width` defaults to
max(1.5,min(cellWidth,cellHeight)×.045), range .5–min(cellWidth,cellHeight)×.16.
`mark_color` defaults to theme accent; `background_color` to theme background.
`show_label` defaults to true; `label` defaults to `TALLY`. Readout shows currently
completed strokes and the target. Counts interpolate linearly; a fractional next
stroke is visibly partial. Each fifth stroke diagonally crosses the previous
four; count zero is empty and incomplete final groups remain incomplete.
Parts: `background`, `marks[capacity]` (editable native paths), `label`.

See the [component implementation](../src/lua/modules/workshop_flow_components.lua)
and [tally marks fixture](../tests/fixtures/lua/workshop_flow.lua).
