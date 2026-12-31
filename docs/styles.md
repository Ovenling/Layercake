# Reusable visual styles

`Layercake.style(...)` combines node property tables from left to right and
returns a fresh table. Later values override earlier ones. Keep palettes and
presets in ordinary Lua tables, then pass the result to any node constructor:

```lua
local palette = {ink = "#101315", paper = "#f4f0e6", accent = "#d7b46b"}
local styles = {
  text = {
    base = {font_family = "Inter", color = palette.ink},
    label = {font_size = 16, font_weight = 600, letter_spacing = 3, wrap = "none"},
  },
  card = {
    base = {radius = 18, fill = palette.paper},
    accent = {stroke = palette.accent, stroke_width = 2},
  },
}

stage:text(Layercake.style(styles.text.base, styles.text.label, {
  x = 72, y = 80, width = 600, height = 32, text = "MEET LAYERCAKE",
}))
stage:rectangle(Layercake.style(styles.card.base, styles.card.accent, {
  x = 72, y = 150, width = 360, height = 170,
}))
```

The helper copies properties; it does not mutate a preset. Both `font_family`
and `font-family` name the same property, so a later spelling overrides an
earlier one. Palette values are ordinary Lua values and can be used in styles
or directly in node properties. Animation tracks and scene cues remain declared
on nodes as usual.
