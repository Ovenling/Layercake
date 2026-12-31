# Motion graphics collection

Eight components add social graphics, presentation props and charts. They use retained native nodes, editable `parts`, theme
overrides and reactive `set_state` values. Animation is sampled from timeline
time, including direct, reverse and repeated seeks.

| Builder | Purpose | Namespace | Guide |
|---|---|---|---|
| `film_countdown` | Film leader with timed numbers and circular sweep | `add` | [Props](stage-components.md) |
| `social_post` | Author, post content, media and engagement counts | `add` | [Media](broadcast-components.md) |
| `award_rosette` | Pleated award seal with hanging ribbons | `add` | [Props](stage-components.md) |
| `flip_calendar` | A hinged date leaf | `add` | [Props](stage-components.md) |
| `area_chart` | Filled signed series around a zero baseline | `add.charts` | [Infographics](infographic-components.md) |
| `streamgraph` | Centered, stacked series over time | `add.charts` | [Infographics](infographic-components.md) |
| `parallel_coordinates` | Records crossing independently scaled axes | `add.charts` | [Infographics](infographic-components.md) |
| `polar_area_chart` | Equal-angle sectors with area proportional to value | `add.charts` | [Infographics](infographic-components.md) |

Use scoped bound constructors, or the global explicit-parent registry:

```lua
local themed=scene.add:with_theme{accent='#85dec5',font_family='DejaVu Sans'}
local post=themed:social_post{width=640,height=360}
local area=themed.charts:area_chart{width=640,height=360}
-- Equivalent explicit-parent call:
local calendar=Layercake.components.flip_calendar(scene,{width=640,height=360})
```

Dimensions, declared IDs and content callbacks define the retained structure.
Each guide lists the content and visual controls that can change through
`set_state`. Move or transform the entire component through `component.root`.
Authored media callbacks execute once during construction; later movement
reuses their children.

The [rendering fixture](../tests/fixtures/lua/motion_graphics_expansion_render.lua) accepts a `component` input for individual previews.
