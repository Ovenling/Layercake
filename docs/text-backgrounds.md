# Joined text backgrounds

For a background that follows selected words, characters, or lines, use
[selected-unit backgrounds](text-selectors.md#selected-unit-backgrounds).

Ordinary `scene:text` nodes can draw a background that follows each rendered
line's width. Adjacent lines join into one outline with rounded outer corners
and rounded inward steps, like multiline caption boxes. No wrapper node is needed.

```lua
scene:text {
  x = 80, y = 80, width = 640,
  text = 'A background that follows\nevery line of text.',
  font_size = 48, font_weight = 700,
  color = '#ffffff', text_align = 'center',
  background_color = '#ef393b',
  background_padding_x = 24,
  background_padding_y = 8,
  background_radius = 14,
}
```

| Property | Default | Behavior |
|---|---|---|
| `background_color` | Transparent | Enables the background when visible; independent of text `color`. |
| `background_padding_x` | 16 px | Extends the outline to the left and right of each line. |
| `background_padding_y` | 8 px | Extends the outline above and below the line rows. |
| `background_radius` | 12 px | Rounds both kinds of corner; zero gives square corners. |

Wrapping, `text_align`, `vertical_align`, `line_height`, font settings, and
`max_lines` use the text node's existing layout. Explicit newlines work too.
Extra line-height space is distributed evenly above and below the font box.
Whitespace-only lines have no background and separate neighboring paragraphs.
The `width` remains the available text width; background padding extends beyond
the text layout and does not reserve extra space in automatic layouts. Allow
that space when positioning a node near a crop or another element.

When adjacent line widths are nearly equal, the join uses smaller-angle arcs
with the same configured radius, rather than shrinking into a tiny notch.
Oversized radii are limited by the available row height and overall shape size.
Negative padding/radii behave as zero. Translucent backgrounds are filled once,
without darker seams where line rectangles meet.

All four properties accept ordinary values, reactive state, or bindings and can
be changed with `text:set {...}`. `text:unset('background_color')` removes the
background. Whole-node transforms, opacity, masks, motion, and effects include
it. Per-character/word/line selector animations animate the glyphs while the
background stays attached to their original line layout.

This option is available on ordinary `Text` nodes, including text inside groups
and sequences. Native vector background rendering is shared by software and
Vulkan.
