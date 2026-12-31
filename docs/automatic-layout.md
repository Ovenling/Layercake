# Automatic layout

Add `auto = true` to a node's layout declaration to measure text and arrange
content automatically. Declare the layout once during setup. It runs after
frame callbacks and property tracks, so changing copy, fonts, or width reflows
the current frame.

```lua
local card = stage:rectangle {
  x = 80, y = 100, width = 560,
  fill = "#f4f0e6", radius = 20,
}
local heading = card:text {
  text = "Make room for your next idea.",
  font_size = 48, font_weight = 700, color = "#14211e",
}
card:text {
  text = "A longer heading pushes this subtitle down automatically.",
  font_size = 24, color = "#53605a",
}
card:layout("stack", {auto = true, gap = 20, padding = 32})

-- In a frame callback, changing either value reflows the card:
heading:set {text = "A new heading with more words"}
card:set {width = 440}
```

The heading and subtitle need no height or vertical position. Text wraps to
the available width using the loaded font. The card's omitted height becomes
the combined content height, gaps, and padding. The render snapshot uses the
measured line breaks, so measurement and drawing agree.

## Containers and sizes

Automatic layout supports `stack`, `grid`, `align`, and `distribute` on groups,
rectangles, clips, and the scene root. Its alignment, gap, padding, and grid
options are the same as the existing explicit layout helpers.

- A container's width comes from the layout options, its node properties, or
  the available parent width, in that order. At the root the available width
  is the composition width. Omitted heights fit the contents; explicit heights
  remain fixed.
- Plain Text nodes use the available width unless they declare a width.
  Their omitted heights are measured at the authored font size. Text is never
  shrunk to fit. `max_lines` limits the measured and rendered line count;
  `wrap = "none"` preserves only explicit line breaks. Empty text has zero
  intrinsic height.
- In a row, explicitly sized children keep their width. Text and automatic
  containers without widths share the remaining space equally after gaps and
  padding. Nonempty text needs positive available width.
- In a grid, text and automatic containers without widths use the cell width.
  Cells have equal heights, determined by the tallest item unless a container
  height is supplied. Stretch alignment resolves text at its final width.
- Vertical `distribute` needs an explicit height in the options or on the
  container. Horizontal distribution uses the container's resolved width.
- Shapes, images, video, RichText, and ordinary groups still need explicit
  sizes. Use an automatic layout on a nested group to size it from its children.
- Hidden children retain their space, matching explicit layout. Animation
  transforms, blur, strokes, and shadows do not affect flow sizes.

For example, a fixed icon and a flexible text column can share a row:

```lua
local row = card:group {}
row:rectangle {width = 32, height = 32, fill = "#398b70"}
local copy = row:group {}
copy:text {text = "A title", font_size = 24}
copy:text {text = "A description that can wrap.", font_size = 18}
copy:layout("stack", {auto = true, gap = 8})
row:layout("stack", {auto = true, direction = "row", gap = 16})
```

## Animation and seeking

Inside automatic layout, a child's authored `x` and `y` are offsets from its
calculated position. An entrance can animate `y` from 30 to 0 without moving
its siblings or changing the card's height. Animate width, font size, or text
when you want the contents to reflow.

Layout produces a render snapshot. It does not replace the original node's
properties, change its source text, or accumulate positions across frames.
Node `props` therefore continues to contain authored values rather than
computed bounds. Unchanged text measurements are cached, including when only
position or opacity changes. Reverse and repeated seeks resolve from the
current authored values.

Automatic `layout(...)` returns the node for chaining; its bounds are resolved
later during rendering. Calling `layout(...)` without `auto = true` disables
that node's automatic layout and performs the original one-shot pass, returning
the node and calculated bounds.

For animated transitions between explicit arrangements, use
[`Layercake.motion.layout`](presentation-styles.md#layout-transitions). Disable
`auto=true` on that container and give its children explicit bounds before
declaring a grid, reorder or reflow motion.
