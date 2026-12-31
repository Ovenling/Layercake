# Motion graphic components

Seven builders cover typography, scrolling layouts, mechanical displays, and
product assembly diagrams. Each lives in the default `add` namespace and follows
the component contract: a retained native `root`, editable `parts`, and
`set_state` for supported reactive properties. Each can also be called through
`Layercake.components` with an explicit parent.

| Builder | Purpose | API |
|---|---|---|
| `text_on_path` | Shaped text following a curve or circle | [Typography](typography-components.md) |
| `word_cloud` | Weighted words in stable, nonoverlapping positions | [Typography](typography-components.md) |
| `credits_roll` | Roles, names, and logos in a timed credit roll | [Scrolling layouts](scrolling-components.md) |
| `ticker_strip` | Measured, seamless text and icon repetition | [Scrolling layouts](scrolling-components.md) |
| `document_pages` | Readable pages with headings, paragraphs, and highlights | [Scrolling layouts](scrolling-components.md) |
| `split_flap_board` | Authored text changing across individually hinged cells | [Mechanical displays](mechanical-components.md) |
| `exploded_view` | Authored graphic parts separating and assembling | [Mechanical displays](mechanical-components.md) |

Animation samples scene time directly. Reverse seeking and repeated frame
requests do not depend on playback history. Theme overrides work through
`scene.add:with_theme {...}` and `Layercake.components.with_theme {...}`.
Dimensions and the initially declared structure stay fixed where documented;
invalid state patches leave the previous component state intact.

The [rendering fixture](../tests/fixtures/lua/motion_graphic_components_render.lua) accepts a `component` input for individual previews.
