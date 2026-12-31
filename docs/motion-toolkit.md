# Motion Toolkit

Seventeen retained components for authored motion graphics. They use native nodes, editable `parts`, themes, reactive state and deterministic seeking.

| Group | Builders | Guide |
|---|---|---|
| Prices and reviews | `price_tag`, `barcode`, `review_summary` | [Commerce](commerce-components.md) |
| Communication | `call_screen` | [Communication](communication-components.md) |
| Charts | `radial_bar_chart`, `stacked_area_chart`, `marimekko_chart`, `quadrant_chart` | [Charts](toolkit-chart-components.md) |
| Animation tools | `bezier_editor`, `easing_graph` | [Animation tools](animation-tool-components.md) |
| Graphic elements | `burst_callout`, `speech_balloon`, `isometric_blocks` | [Graphic elements](graphic-element-components.md) |
| Social media | `social_profile`, `story_sequence`, `comment_thread`, `reaction_burst` | [Social media](social-components.md) |

Charts live in `scene.add.charts`; the other components live in `scene.add`. Explicit-parent calls through `Layercake.components.<name>(parent, options)` also work.

Speech balloons support all four tail sides through `tail_side`, including reactive changes. Set `auto_font_size=true` to use the largest readable text that fits the balloon; the default is false. Bézier labels have real transparent line gaps. Comment threads measure their rows and connect replies to their parent avatars.

Native tests cover validation, quantitative geometry, retained nodes, arbitrary seeking, bounds and software/Vulkan rendering.
