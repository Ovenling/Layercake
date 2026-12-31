# More built-in components

These 14 builders extend the existing component library with comparisons, instruments, profiling, and presentation panels. They create ordinary
native nodes and support both software and Vulkan rendering.

Call a builder through its bound namespace, or pass a parent explicitly to
`Layercake.components.<name>(parent, options)`. Each returns `root`, named `parts`,
and a `set_state` method. Themes use the existing `with_theme` factories.

```lua
local M = Layercake
local temperature = M.state(18)
temperature:set {38, at=M.seconds(.5), duration=M.seconds(2), easing='linear'}

local gauge = scene.add:thermometer {
  x=80, y=80, width=180, height=360,
  min=0, max=50, value=temperature, unit='°C',
}
gauge:set_state {unit='°C'}

scene.add.charts:lollipop_chart {
  x=320, y=80, width=540, height=360, min=0, max=100,
  items={{id='a', label='Draft', value=45},
         {id='b', label='Final', value=82}},
}
```

Numeric and content fields documented as reactive accept state values or derived
expressions. `set_state` replaces supplied fields, including whole arrays, and
validates the resolved result before applying it. Invalid patches preserve the
previous state. Width, height, and each component's declared topology/capacity
stay fixed; create a new component when those need to change. Use the returned
`root` to move, scale, fade, or otherwise animate the complete component.

Animation is authored from composition or sequence time. Random and backward
seeks reproduce the same frame; the components do not depend on playback history.

| Namespace | Builder | Purpose |
|---|---|---|
| `add.charts` | `lollipop_chart` | Compare signed values using stems and endpoints. |
| `add.charts` | `slope_chart` | Connect values between two labeled endpoints. |
| `add.charts` | `dumbbell_chart` | Show paired measurements on a shared axis. |
| `add.charts` | `population_pyramid` | Compare two groups with mirrored bars. |
| `add.charts` | `bump_chart` | Follow rank changes across labeled columns. |
| `add` | `analog_clock` | Drive clock hands from authored seconds. |
| `add` | `thermometer` | Display a value within a temperature range. |
| `add` | `battery_indicator` | Show charge level and charging state. |
| `add` | `compass` | Display heading relative to the cardinal directions. |
| `add` | `segmented_display` | Render digits, decimal points, and minus signs. |
| `add.charts` | `flame_graph` | Show nested profiling spans and their durations. |
| `add` | `metric_card` | Combine a metric, change indicator, and trend. |
| `add` | `poll_results` | Normalize vote counts into percentages and result bars. |
| `add` | `scoreboard` | Show two team scores, a period, and an authored clock. |

Detailed options, defaults, capacities, and part names:

- [Comparison charts](comparison-components.md)
- [Instruments](instrument-components.md)
- [Computing and profiling](computing-components.md)
- [Presentation panels](presentation-components.md)

The [rendering fixture](../tests/fixtures/lua/component_collection_render.lua) accepts a `component` input for individual previews.
