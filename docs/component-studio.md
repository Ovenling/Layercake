# Component Studio

Ten components for typography, data stories, camera illustrations,
design tools and paper props. All use retained native nodes, existing themes,
editable `parts`, reactive `set_state`, and deterministic timeline sampling.

| Builder | Purpose | Guide |
|---|---|---|
| `typewriter_text` | Grapheme reveals with a native-layout caret | [Typography](kinetic-text-components.md) |
| `scramble_text` | Seeded character substitutions settling into text | [Typography](kinetic-text-components.md) |
| `text_highlighter` | Marker bands following measured text ranges | [Typography](kinetic-text-components.md) |
| `text_cylinder` | Text rotating around a perspective drum | [Typography](kinetic-text-components.md) |
| `correlogram` | Signed correlation shown by color and circle area | [Statistics](statistical-components.md) |
| `ternary_plot` | Three-part compositions on a triangular scale | [Statistics](statistical-components.md) |
| `camera_aperture` | An iris opening through overlapping blades | [Mechanics](physical-components.md) |
| `gradient_legend` | A continuous ramp with numeric ticks and marker | [Controls](design-controls-components.md) |
| `color_wheel` | Authored hue, saturation and brightness | [Controls](design-controls-components.md) |
| `folder_files` | A tabbed folder with retained document cards | [Paper](paper-props-components.md) |

The two charts live in `add.charts`; the other eight builders live in `add`.
Every builder also supports `Layercake.components.<name>(parent, options)`.

```lua
local legend=scene.add:gradient_legend {
  width=560,height=140,min=-20,max=40,value=18,unit=' °C',decimals=1,
}
legend:set_state {value=24.5}

scene.add.charts:ternary_plot {
  points={{id='plan',label='Plan',a=4,b=3,c=3}},show_labels=true,
}
```

Each component guide specifies fixed layout/topology options and reactive
controls. Structural changes are rejected; invalid state patches preserve the
previous valid view. Default constructors work without external assets.

The [rendering fixture](../tests/fixtures/lua/component_studio_render.lua) accepts a `component` input for individual previews.
