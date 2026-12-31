# Design controls

Two native graphics for interface demonstrations and color/design explanations.
Use `scene.add:<name>{...}` or the explicit-parent `Layercake.components` builder.
Each returns `root`, editable `parts`, and `set_state`. These are authored motion
graphics: drive their state from the timeline rather than pointer events.

All support themes and reactive values. Width, height, font family/size and the
structural options listed below are fixed. `root` retains reactive placement.
Invalid patches restore the prior state. The components support software and
Vulkan rendering and seeking in either direction.

## Gradient legend

`gradient_legend` defaults to 560×140 and requires at least 180×110. `min=0`,
`max=100`, `value=min` describe its finite numeric domain. `stops` is a dense
array of 2–16 `{at,color}` records with strictly increasing positions from 0 to
1, including both endpoints. Stops and colors are reactive. `ticks=5` (2–16)
is fixed; many ticks require wider bounds, and numeric labels must fit without truncation. `label`, `unit`, `decimals` (0–4), and marker `color` are reactive.

Parts: `title`, `ramp`, `ticks`, `labels`, `marker`, `pointer`, `value`, `content`.
The marker points to the exact numeric position; its readout stays inside the
component even at either endpoint.
The complete value and unit fit the readout at 8–14 pixels. Unreadable units or
precision reject before construction or state publication instead of truncating
the measurement.

## Color wheel

`color_wheel` defaults to 320×360 and requires at least 180×220. `hue=200` is in
0–360 degrees clockwise from the right. `saturation=.7` is radial distance as a
fraction of the wheel radius; zero gives the white center. `value=1` controls
brightness. Saturation and value must lie in 0–1. A swatch shows the selected HSV
color converted to RGB. The wheel, gradients, marker and text are native nodes.

Parts: `sectors`, `saturation`, `value`, `selector`, `selector_outer`,
`selector_inner`, `swatch`, `label`, `content`.
