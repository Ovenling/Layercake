# Graphic element components

`burst_callout`, `speech_balloon`, and `isometric_blocks` are available through `Layercake.components` and each native `add` namespace. All construct with `{}` and retain native paths, text, groups, and clips. Every result provides `root`, editable `parts`, `add`, `layout`, and atomic `set_state(patch)`.

```lua
local progress = Layercake.state.derived(function(ctx)
  return math.max(0, math.min(1, ctx.time/2))
end)
scene.add:speech_balloon {
  width=600, height=300, text='A thought worth sharing.',
  tail_side='bottom', tail_position=.65, progress=progress,
  fill='#80335d68', -- native #AARRGGBB: one translucent silhouette
}
```

## Shared state and bounds

Dimensions, `font_family` (theme family), `font_size` (18; integer 8–128), and `font_weight` (500; integer 1–1000) are fixed after construction. Maximum width and height are 4096. `x`, `y`, and `opacity` accept reactive options and atomic `set_state` patches; `root:set` supports direct native placement edits. Root `name` follows the native convention. An outer clip contains each component's native ink.

`progress=1` accepts authored or reactive values from 0 to 1. It controls only the component's reveal; arbitrary forward, reverse, and repeated times remain deterministic. All geometry and native nodes are retained, with no playback allocation or topology changes. Content callbacks execute once during setup, receive `(native_group,width,height)`, and retain the full bound `add`, `add.charts`, and `add.diagrams` namespaces. Their content is clipped. Callback exceptions are ordinary setup errors.

`color`, `muted_color`, `surface_color`, `border_color`, and `accent` use the corresponding theme colors unless a component documents another default. Native text fitting uses integer font sizes. Titles and captions may shrink or ellipsize; central burst values must fit completely or validation rejects them. Text must be valid UTF-8 and at most 65536 bytes. Invalid colors, nonfinite numbers, sparse arrays, malformed IDs, callbacks, and fixed-property changes reject before a root is attached or a patch is published. Caller-held tables cannot mutate the fixed initial topology.

## Burst callout

Default 420×360; minimum 180×180. Fixed `spikes=12` accepts integers 6–32, and fixed `inner_ratio=.76` accepts .35–.95. The silhouette has exactly two vertices per spike. Its outer radius reserves enough space for rotation and strokes within the declared bounds.

`title='FRESH IDEAS'`, `value='NEW'`, and `subtitle='made to move'` fit within the inner disc. `fill` defaults to theme accent; `color` defaults to theme background. `rotation=0` accepts finite degrees from −1000000 to 1000000. `stroke_width=0` accepts 0–12 and uses `border_color`. `progress` scales the entire retained callout from 50% to 100% and fades it in. Rotation includes the text.

Parts: `burst`, `face`, `title`, `value`, and `subtitle`.

## Speech balloon

Default 600×300; minimum 240×180. `text='A thought worth sharing.'`, `fill` (theme surface), and `stroke_width=1.5` (0–12). Dynamic `tail_side='bottom'` also accepts `top`, `right`, and `left`, through reactive state or `set_state`. `tail_position=.72` is dynamic from 0 to 1 and moves the tail along the straight section of that side, leaving room for the rounded corners and tail base.

Fixed `tail_length=.16` accepts .06–.25 and expresses tail length as a fraction of the shorter component dimension. Fixed `tail_width=.18` accepts .06–.35 and expresses base width as a fraction of the shorter body dimension. Fixed `radius=.12` accepts 0–.25 and expresses corner radius as a fraction of that same body dimension. The body reserves space for the selected tail before laying out text or content.

Body, corners, and tail form **one continuous closed native path**. Translucent fills therefore have no doubled body/tail seam. `progress` fades the entire balloon and scales it from 94% to 100%. Optional fixed `content=function(group,width,height) ... end` replaces the built-in text with a clipped native content area inside the body.

`auto_font_size=false` keeps the existing authored font behavior: text fits downward from `font_size*1.6`, wrapping into up to three lines. Set `auto_font_size=true` to choose the largest native integer font size from 8 to 4096 that fits the complete text in the current usable body, with word wrapping and explicit line breaks. Native line height is applied to the retained text node; glyphs are never stretched. Automatic sizing may use up to 128 lines. Content that cannot fit at eight pixels rejects before allocation or an atomic patch is published. The option itself may be reactive or patched and is off by default.

When the tail changes side, the same native content clip follows the usable body. A custom callback still executes only once with its initial logical canvas dimensions. Its retained content group is uniformly scaled to fit and centered inside the new clip, preserving aspect ratio and the callback's original coordinate system.

Parts: `balloon`, `face`, `slot={root,content}`, and `text`. `parts.content` remains the component's common outer clip.

## Isometric blocks

Default 640×380; minimum 320×260. Fixed `rows=3` and `columns=3` accept integers 1–4. `blocks` is a dense fixed array of 1–16 records `{id,row,column,height,label?,color?,text_color?}`. IDs must be unique nonempty strings; cells must be unique and inside the declared grid. Record count, IDs, order, row, and column stay fixed. Missing `blocks` generates one block per cell. An explicit sparse arrangement may leave cells unused.

Each `height` defaults to .5 and accepts 0–1. Zero keeps the top face on the grid plane. `progress` multiplies the authored height without changing grid positions. Labels default to IDs and use native fitting within the top diamond; `text_color` defaults to theme background. Explicit block colors default to the component accent. Generated defaults use theme accent, info, and warning. Left and right face colors shade the same base color while preserving its authored alpha.

The projection maps a cell center to `x = origin_x + (column-row)*unit` and `y = origin_y + (row+column-2)*unit/2 - height*2.5*unit*progress`. Native top, left, and right faces share their exact projected edges. The grid chooses its unit from both available dimensions, reserving separate title and caption areas. Groups are drawn from smaller to larger row+column; ties use column order. The resulting stable order places nearer columns over farther faces as heights change. Labels are drawn on their own column and participate in that same occlusion order.

`selected=''` accepts a declared block ID or empty string and outlines its top face. `title='Build something dimensional'`; the default `caption` describes the grid dimensions. Parts: `floor`, `title`, `caption`, `blocks[id]={root,left,right,top,label}`, and `order` (back-to-front ID array). `layout.draw_order` exposes the same order for native editing.

The contract fixture is `tests/fixtures/lua/graphic_element_components.lua`.
