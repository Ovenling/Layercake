# Component options and animation

Use the [component namespaces](components.md) to create each element.

## Captions and text

- Native `add:captions(cues, attributes)` already supports word highlighting.
  Give a cue `words={{text='Hello ',start=0,['end']=.5}, ...}` and set
  `highlight_color` and optionally `active_word_scale` on the caption attributes.
- `add:caption_track` already accepts `speaker` on each cue. Overlapping cues
  display on separate lines, join the current speaker labels, and highlight
  each cue's current word. Its cue/word finish field is `finish` (native captions
  use `end`).
- `text_entrance` supports reverse exit. With
  `style=Layercake.text_entrance.line_led_reveal {}`, pass `exit_at`,
  `exit_duration`, and `exit_mode='reverse'`: text returns behind the line,
  then the line shrinks.
- `heatmap` accepts arbitrary `row_labels` and `column_labels`. Weekdays in
  the catalog were example labels, not a restriction. `calendar_heatmap`
  provides the separate date-oriented component.
- `code_diff` presents structured added/removed/context rows, change markers,
  and colored row backgrounds. It applies syntax highlighting using
  `language` (default `lua`) and `theme` (default `dark`). A native `add:code`
  block also supports `language='diff'` for a textual unified diff; use
  `code_diff` when per-row change structure and underlying language matter.

## Timing and spacing

`avatar_stack.spacing` is the signed edge gap between avatars: negative values
produce overlap, zero makes them touch, positive values separate them.
`bullet_list.gap` and `numbered_steps.gap` add space between rows;
`radio_group.gap` does the same between radio rows. List `:animate(stage,
{at=...,duration=...,stagger=...,remove=true})` reveals or removes
whole rows, keeping markers synchronized with text. Setting a label's opacity
also controls its marker.

`breadcrumb` accepts `max_items` (default at least eight), `gap`, and
`:animate_to(stage,{items={...},at=...,duration=...,stagger=...})`
for clipped horizontal segment entrances/exits. `chat_thread` accepts `max_messages` and
`:animate_to(stage,{index=2,message={text='Hello'},at=1,duration=.6})`; use
`remove=true` to remove that message, or `messages={...}` for a complete update.
Schedule animations on the same stage in chronological order.

`activity_feed:animate_to(stage,{index=2,item={text='Second'},at=1,
duration=.8,connector_duration=.3})` draws the incoming line for .3 seconds,
then reveals the circle and contents during the remaining .5 seconds. Lines
only connect displayed neighbors. Menu and command-palette selection slides
with `:animate_to(stage,{selected=2,at=1,duration=.3})`.

Histogram bars reveal by default. Control `reveal_start`, `reveal_duration`, and
`reveal_stagger`; pass `animate=false` for a static histogram. Leaderboard
progress bars clip to their parent row's rounded silhouette. File-tree defaults
are more compact; radio and search-field icons share their text center.
Search caret placement uses measured text rather than a character estimate.
Connector `label` creates an actual path gap using measured label bounds;
`label_padding` controls its clearance.

## Device frames

`kind='phone' | 'tablet' | 'monitor' | 'tv' | 'laptop'` selects the frame.
`parts.content` is clipped to the screen. Portable frames supply accessories by
default. Disable them with `notch=false, side_buttons=false`; a monitor, TV, or
laptop may also receive explicitly configured accessories.

```lua
stage.add:device_frame {
  kind='tablet', width=480, height=320,
  notch={edge='left', position=.5, length=44, thickness=10},
  side_buttons={{edge='bottom', position=.7, length=30, thickness=4}},
  content=function(screen)
    screen.add:rectangle {width=screen.props.width,height=screen.props.height,fill='#304457'}
  end,
}
```

Accessory `edge` is `top`, `right`, `bottom`, or `left`. `position` is a fraction
along that edge. `length` and `thickness` are pixels. Optional `radius` and `fill`
control appearance. A button's `enabled=false` disables that individual button.

## Lucide icons and QR styling

`add:icon {symbol='rocket',width=32,height=32,color='#79e3be',stroke_width=2}`
uses native vector paths from 1,858 bundled Lucide SVGs. Names use kebab case;
unknown names produce an error. License notices ship with the assets.

QR options include `foreground`, `background`, `quiet_zone` (modules),
`cell_rounding`, `rounding_mode='cell'|'continuous'`, `cell_gap` (pixels),
`cell_border_width`, `cell_border_color`, and outer `border_width`,
`border_color`, `border_radius`. Without styling options the default is black squares on white. Requested
rounding defaults to connected shapes at zero cell gap. Continuous rounding
joins neighboring modules and requires zero cell gap. `cell_shape` accepts `square`, `rounded`, `circle`,
`diamond`, `triangle`, `hexagon`, `star`, `image`, or `path`.

For one repeated image, use `cell_shape='image', cell_image='cell.png'`.
For a custom SVG path, use `cell_shape='path', cell_path='M0 0 L1 0 L.5 1 Z'`
and optional `cell_viewbox={x=0,y=0,width=1,height=1}`. Custom paths are clipped
to that viewbox so they stay inside each cell. Styling applies to every module, including control cells. There is no
control-cell exemption.
`center_image`, `center_size` (pixels, default 10% of width), `center_padding`, `center_background`, and
`center_radius` embed an image in the middle. `center_size` controls the image
size, while `center_padding` is the minimum gap to QR ink. The omitted area
snaps outward to whole cells, with enough room for rounding and cell borders.
Neighboring cells keep their rounded corner fillets along that area. The image
stays centered, and its background is drawn beneath the QR cells.

`error_correction='L'|'M'|'Q'|'H'` selects the encoded correction level. Plain
codes default to L; codes with `center_image` default to H. The builder selects
a larger QR version if necessary to keep the clearance away from control
patterns. Rounding, custom SVG shapes, repeated images, and cell borders leave
the image and its requested padding clear, including with a transparent center
background.

Project Nayuki’s `qrcodegen` Rust crate encodes the cell grid and error
correction for both plain and customized codes. Layercake renders that grid as
native vector geometry (or repeated image cells), applying the requested style.

```lua
stage.add:qr_code {
  value='https://layercake.test',width=280,
  center_image='logo.png',center_size=30,center_padding=2,
  cell_rounding=3, -- H correction is selected automatically
}
```

The native encoder supports QR versions 1–40 and retains the limit of
78 UTF-8 bytes. Styling and center images can reduce scanning tolerance;
verify the final design with the target scanner.

## Code examples

```lua
stage.add.charts:comparison_bars {
  width=600, row_height=72, min=0, max=100,
  items={{id='before',label='Before',value=48,color='#8eb6ff'},
         {id='after',label='After',value=86,color='#79e3be'}},
}
```

Values can be `Layercake.state` objects. Stable IDs allow later `:set_state`
updates to the same bars.

```lua
stage.add:log_view {
  width=720, row_height=30, visible_rows=3,
  lines={{time='12:30:01',level='info',text='Render started'},
         {time='12:30:02',level='warn',text='Using software fallback'},
         {time='12:30:03',level='error',text='Asset missing: cover.png'}},
}
```

`scroll_offset` skips initial log rows; `warn` and `error` use semantic colors.

```lua
stage.add:notification_center {
  width=480, title='Project updates',
  items={{title='Export ready',message='The final cut is ready.',kind='success'},
         {title='Storage nearly full',message='Archive an older export.',kind='warning'}},
}
```

## Icons, paths and submenus

`breadcrumb` slides each segment in and out from the left through its own clip.
Staggered removals retract the last segment first.
`activity_feed` centers symbol ink inside the circles. `settings_list` centers
single titles, title/subtitle blocks, and accessories in the configured rows.
`file_tree.disclosure_gap` controls the space after the 12px chevron (default 8px);
`icon_gap` remains the icon-to-label gap. Labels use measured ink centering.
`text_field` and `search_field` measure Unicode caret prefixes and size their
text to the field height; `font_size`, `padding`, `icon_size`, and `icon_gap`
allow overrides. The shared path renderer produces continuous curved icon
strokes and spinner tracks.

`slider` accepts either `value=.5` or `values={.2,.7}`, with optional `min` and
`max`. `set_state` can switch between these modes. Both fills end at the thumb
centers, and `thumb_size` controls handle diameter. `switch:animate_to` supports
multiple scheduled toggles without later toggles overwriting earlier ones.
Sidebar selection slides with its existing `animate_to` API.

`step_path` exposes `animate(stage,{at=.8,duration=.45,
stagger=.9,connector_duration=.3})` for its initial reveal. A connector draws
before its target fades in. Tree reveals run by generation. Tree arrowheads appear when their lines finish. `timeline` remains distinct:
its events have normalized time positions in `at`, while `step_path` spaces
steps evenly. Venn highlights are explicitly authored; the example switches
`highlight` at 2.6s and 5.8s, independently of the animated numeric values.

Nested menus use real `children` lists and `open_path` for an initial branch:

```lua
local menu=stage.add:menu {width=260,selected=1,items={
  {title='File',children={
    {title='Export',children={{title='Video'},{title='Still frame'}}},
    {title='Close'},
  }},
  {title='Edit'},
}}
menu:animate_open(stage,{path={1},at=1,duration=.3})
menu:animate_open(stage,{path={1,1},at=2,duration=.3})
menu:animate_open(stage,{path={},at=4,duration=.3})
```

Paths contain one item index per opened level; an empty path closes all panels.
`set_state{open_path={...}}` sets branches immediately. Use each submenu's
`parts.submenus[index]` handle to schedule selection motion within that panel.
`submenu_gap` (8px) and `open_distance` (20px) control layout and entrance motion.
The root reserves the maximum extent of the declared tree; menus support up to
eight nested levels and 256 items.

The `selection_box` example grows its background with the clip; skeleton demo
blocks stay inside each declared region. `code_diff` preserves the first
glyph of every line.

## Step transitions, tree levels and QR defaults

`step_path:animate_to` accepts a complete `items` (or `steps`) list to animate
several steps together. Size and color interpolate, and interrupted schedules
continue from the sampled state. Existing `index` / `item` updates remain available.
Schedules must be in chronological order for each affected step.

```lua
local steps=stage.add.diagrams:step_path {steps={
  {label='Prepare',size=48,color='#79e3be'},
  {label='Create',size=32,color='#465c70'},
}}
steps:animate_to(stage,{at=2,duration=.5,items={
  {label='Prepare',size=32,color='#79e3be',icon='check'},
  {label='Create',size=48,color='#79e3be'},
}})
```

Tree reveal order follows `parent` relationships, independently of input ordering
and the `depth` layout value. Roots appear together; then all arrows to the next
generation draw together; then that generation's nodes appear together. Repeat
for every generation. `duration` controls each node phase, `connector_duration`
controls each arrow phase, and optional `level_gap` separates generations.
Set `animate=false` on the builder or in `tree:animate(stage,{animate=false})` to show every node and arrow immediately.
Omitting `animate(...)` also draws a static tree.

```lua
local tree=stage.add.diagrams:tree_diagram {nodes={
  {title='Root',depth=0},
  {title='Left',depth=1,parent=1},
  {title='Grandchild',depth=2,parent=2},
  {title='Right',depth=1,parent=1},
}}
tree:animate(stage,{at=.8,duration=.5,connector_duration=.5,level_gap=.1})
```

`qr_code {value='hello'}` uses black square modules on a white background.
`cell_rounding=3` or `cell_shape='rounded'` selects connected rounding by default
when `cell_gap=0`. Control cells always receive the same style.
`rounding_mode='cell'` explicitly
rounds modules separately. A positive cell gap separates modules and therefore
uses per-cell rounding by default. Colors, custom shapes, and center images
remain optional.

```lua
stage.add:qr_code {value='hello'}
stage.add:qr_code {value='hello',cell_rounding=3}
```

## Uniform QR styling

QR styling applies to all cells, including finder, timing, and other control
cells. Use the plain defaults or customize the entire code; there is no option
to exempt control cells.
