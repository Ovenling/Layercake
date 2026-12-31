# Reusable components

For your own layouts, see [custom components](custom-components.md).

`Layercake.components` provides 303 Lua builders for product demos, explainers,
charts, diagrams, and interface mockups. They create ordinary Layercake nodes.
Each call returns `{ root = group, parts = { ... } }`. Add other nodes to the
returned `root` or a content part; animate individual nodes through `parts`.
Keep the wrapper in a Lua variable, outside the scene tree.

Every container has a bound `add` namespace for native nodes and reusable
components. It supplies the parent automatically:

```lua
local card = scene.add:group {width = 600, height = 400}
card.add:text {text = 'Hello', font_size = 32}
local formula = card.add.math:formula_block {latex = 'x + 3 = 9'}
local ui = card.add:with_theme {accent = '#84dfc0'}
ui:button {text = 'Render'}
ui.charts:bar_chart {values = {3, 5, 2}}
ui.diagrams:diagram_node {title = 'Render'}
```

Scenes, groups, sequences and component content slots expose the same namespace.
Returned component handles generally expose `add` bound to their root; the
`dashed_outline` wrapper binds it to its filtered content. Use
`window.parts.content.add` to place content inside a window's content area.
`container.add:names()` lists the default constructors. Use
`container.add.charts:names()`, `container.add.diagrams:names()` and
`container.add.math:names()` for each collection. Each list is sorted and contains
only that namespace's constructors. The old flat paths for these collections are
removed. `sankey_diagram` and `chord_diagram` are renamed to `sankey` and `chord`.

Use `container.add.three_d:scene {}` to create a 3D viewport on a 2D parent. Inside
a 3D viewport, `add.three_d` exposes `group`, `mesh`, `model`, `camera`, `light` and
`sequence`; the default `add` has no constructors and the chart, diagram and math
collections are unavailable. See [3D scenes](3d-scenes.md).

Themes inherit earlier overrides when `with_theme` is called on a themed factory.
A themed default factory includes themed child collections. Calling
`ui.charts:with_theme {accent='#8eb6ff'}` preserves its parent and chart scope while
merging overrides. Native 3D factories do not accept component themes.

Native constructors preserve their existing signatures, including the two
arguments accepted by `add:captions(cues, attributes)` and
`add:particle_emitter(emitter_options, attributes)`. Preset and custom particle styles
use one table: `add:particles {width=600, height=400, style=Layercake.particles.confetti {}}`.
The namespace also includes `vector`, `lottie` and `animated_image`.
Native handles still support `:set`,
`:motion` and other node operations; reusable handles retain `root`, `parts`
and their component-specific methods. Use direct node methods such as
`scene:text {}` for native nodes. Global builders such as
`Layercake.components.button(scene, {...})` take the parent explicitly.
Use `skeleton_group:add_skeleton(spec)` to append a skeleton; `add` on a bound
component handle is reserved for its constructor namespace.

The [component collection](component-collection.md) contains 14 comparison charts,
instruments, profiling and presentation panels.
The [motion graphic components](motion-graphic-components.md) add seven typography,
scrolling and mechanical builders.
The [motion graphics collection](motion-graphics-expansion.md) adds eight social,
presentation and chart builders.
[Component Studio](component-studio.md) adds another 10 typography, statistical,
mechanical, design-control and paper components.
[Motion Toolkit](motion-toolkit.md) contains 17 price, communication, chart, animation,
graphic and social-media components.
[Social Studio](social-studio.md) adds 24 story, post, discovery, livestream,
analytics and planning components.
[YouTube controls](youtube-controls.md) provides individual Subscribe, Like, and
Notifications overlays plus a combined Like/Dislike/Subscribe/Notifications action
bar with one cursor and a configurable click schedule. Click sound is
optional and disabled by default.
[Motion props](motion-props.md) provides seven input, paper, tabletop
and simulation components.
[Motion extras](motion-extras.md) adds four play and signal components.
[Motion Workshop](motion-workshop.md) adds three counting and ignition components.
[Animated Props](animated-props.md) adds three animated props.
[Animated objects](animated-objects.md) covers 19 reusable illustrations
for cooking, print, science, music, film, amusement rides and home appliances.
[Animated interfaces](ui-components.md) covers 11 desktop, productivity and editing
interactions with a shared progress control.

```lua
local ui = Layercake.components.with_theme {
  accent = "#84dfc0", surface = "#24324a", font_family = "Inter",
}

return Layercake.composition {
  width = 1280, height = 720, fps = 60,
  setup = function(scene)
    local window = ui.app_window(scene, {
      x = 80, y = 80, width = 720, height = 470, title = "Tasks",
    })
    ui.search_field(window.parts.content, {
      x = 20, y = 20, width = 680, value = "Find a task", focused = true,
    })
    ui.result_list(window.parts.content, {
      x = 20, y = 85, width = 680, visible_rows = 5,
      items = {
        {title = "Write a script", subtitle = "Today"},
        {title = "Export a video", subtitle = "Tomorrow"},
      },
    })
  end,
}
```

The default library is `Layercake.components`; `with_theme` makes a library with
your overrides. Available theme keys are `background`, `surface`, `surface_alt`,
`foreground`, `muted`, `accent`, `border`, `shadow`, `success`, `info`, `warning`, `error`,
`font_family`, `mono_family`, `radius`, and `spacing`. Theme values are copied when
`with_theme` is called. Builders accept a scene, sequence, group, or another
component wrapper as their first argument. Common options include `x`, `y`,
`width`, `height`, `opacity`, and `name`.

## Catalog

| Namespace / group | Builders |
|---|---|
| Surfaces | `surface`, `app_window`, `browser_window`, `device_frame`, `dialog`, `split_pane` |
| Controls | `button`, `button_group`, `tabs`, `sidebar`, `toolbar`, `breadcrumb`, `menu` |
| Desktop | `app_dock` |
| Input and list gestures | `token_input`, `reorderable_list`, `swipe_actions` |
| Editors | `collaborative_cursors`, `video_timeline` |
| [Workspace](workspace-ui.md) | `radial_menu`, `variable_font_inspector` |
| [Productivity](productivity-ui.md) | `spreadsheet_autofill`, `date_range_picker`, `drag_to_schedule` |
| Fields | `text_field`, `search_field`, `text_area`, `checkbox`, `radio_group`, `switch`, `slider`, `form_panel` |
| Lists | `result_list`, `data_table`, `spreadsheet`, `calendar`, `file_tree`, `settings_list`, `activity_feed`, `kanban_board`, `chat_thread` |
| Product panels | `command_palette`, `settings_panel`, `notification_center`, `media_player`, `metric_card`, `poll_results`, `scoreboard` |
| Developer panels | `code_editor`, `terminal`, `code_diff`, `log_view`, `request_response` |
| Feedback | `toast`, `banner`, `tooltip`, `badge`, `progress_bar`, `progress_ring`, `spinner`, `skeleton`, `skeleton_group`, `empty_state` |
| Annotation | `cursor`, `click_indicator`, `touch_indicator`, `keycap`, `shortcut`, `callout`, `highlight`, `spotlight`, `magnifier`, `selection_box`, `text_selection`, `measurement_overlay` |
| Story | `title_block`, `lower_third`, `bullet_list`, `numbered_steps`, `quote_card`, `feature_card`, `comparison_card`, `chapter_card`, `end_card` |
| `add` / Data | `number_display`, `leaderboard`, `time_display` |
| Media | `media_frame`, `avatar`, `avatar_stack`, `image_grid`, `before_after`, `rating`, `testimonial_card`, `qr_code`, `media_carousel`, `audio_visualizer`, `filmstrip`, `caption_track` |
| `add.charts` (39) | `area_chart`, `bar_chart`, `box_plot`, `bump_chart`, `calendar_heatmap`, `candlestick_chart`, `chord`, `comparison_bars`, `correlogram`, `donut_chart`, `dumbbell_chart`, `flame_graph`, `funnel_chart`, `gantt_chart`, `gauge`, `heatmap`, `histogram`, `line_chart`, `lollipop_chart`, `marimekko_chart`, `parallel_coordinates`, `polar_area_chart`, `population_pyramid`, `proportion_bar`, `quadrant_chart`, `radar_chart`, `radial_bar_chart`, `sankey`, `scatter_plot`, `slope_chart`, `sparkline`, `stacked_area_chart`, `streamgraph`, `sunburst_chart`, `target_meter`, `ternary_plot`, `treemap`, `unit_grid`, `waterfall_chart` |
| `add.diagrams` (17) | `connector`, `database_schema`, `decision_tree`, `dependency_graph`, `diagram_node`, `fishbone`, `flow_diagram`, `genealogical_tree`, `mind_map`, `organization_chart`, `sequence_diagram`, `step_path`, `swimlane_diagram`, `timeline`, `tournament_bracket`, `tree_diagram`, `venn_diagram` |
| `add.math` (5) | `formula_block`, `geometry_board`, `math_derivation`, `math_transform`, `number_line` |
| Night driving and lyrics | [22 editable presets](#night-driving-and-lyric-effects) |
| Motion graphics | `text_on_path`, `orbit_rings`, `glint_text`, `mirror_title`, `outline_tunnel`, `counterpoint_type`, `spiral_text`, `type_mosaic`, `beat_replace`, `pixel_crash`, `zipper_title`, `trace_title`, `type_shuttle`, `split_headline`, `split_caption`, `outline_offset`, `word_cloud`, `credits_roll`, `ticker_strip`, `document_pages`, `split_flap_board`, `exploded_view` |
| Social media | `social_post`, `social_profile`, `story_sequence`, `comment_thread`, `reaction_burst` |
| Story interactions | `story_poll`, `quiz_sticker`, `question_sticker`, `emoji_slider`, `countdown_sticker` |
| Social post formats | `link_preview`, `reshare_card`, `thread_post`, `short_video` |
| Social discovery | `story_highlights`, `mention_chip`, `hashtag_board`, `creator_list`, `social_link_hub` |
| Creator and livestream | `subscriber_alert`, `donation_alert`, `raid_alert`, `stream_goal`, `pinned_comment` |
| Social insights and planning | `post_insights`, `video_retention`, `audience_breakdown`, `engagement_heatmap`, `posting_schedule` |
| YouTube controls | `youtube_subscribe`, `youtube_like`, `youtube_notifications`, `youtube_action_bar` |
| Input props | `gesture_demonstrator`, `keyboard_visualizer`, `voice_note` |
| Paper props | `paper_shredder` |
| Tabletop and simulation props | `playing_card_hand`, `dice_roll`, `galton_board` |
| Play objects | `coin_flip`, `prize_wheel` |
| Signal objects | `radar_scope`, `git_graph` |
| Motion workshop | `mechanical_odometer`, `tally_marks`, `burning_fuse` |
| Animated props | `poker_chip_stacks`, `balloon_cluster`, `megaphone` |
| Instruments and outlines | `speed_gauge`, `hourglass`, `dashed_outline` |
| Commerce | `price_tag`, `barcode`, `review_summary` |
| Communication | `call_screen` |
| Animation tools | `bezier_editor`, `easing_graph` |
| Graphic elements | `burst_callout`, `speech_balloon`, `isometric_blocks` |
| Presentation props | `film_countdown`, `award_rosette`, `flip_calendar` |
| Kinetic typography | `typewriter_text`, `scramble_text`, `text_highlighter`, `text_cylinder` |
| Physical illustrations | `camera_aperture` |
| Design controls | `gradient_legend`, `color_wheel` |
| Paper props | `folder_files` |
| Instruments | `analog_clock`, `thermometer`, `battery_indicator`, `compass`, `segmented_display` |
| Primitive | `icon` (`search`, `close`, `plus`, `check`, `chevron`, `arrow`, `play`, `pause`, `menu`, `folder`, `document`, `info`, `warning`, `star`, `dot`) |

The other catalog groups remain directly in `add`. `Layercake.components` stays
a flat registry for explicit-parent calls such as `Layercake.components.sankey(scene, options)`;
`Layercake.components.names()` returns all 303 canonical builder names, sorted. Arrays use
ordinary Lua arrays; lists expose their item handles as `parts.rows`,
`parts.items`, or similarly named collections. Supply `visible_rows` to bound
large lists and `scroll_offset` to show another slice. `app_window` and
`device_frame` expose a `parts.content` group; `surface`, `device_frame`,
`app_window`, `browser_window`, and `split_pane` also accept content callbacks.
`magnifier` accepts a `content` callback plus `zoom`, `focus_x`, and `focus_y`
to render enlarged content inside its circular lens.
`spotlight` accepts a `content` callback for the scene beneath its rounded focus.

The builders use normal source paths. Declare remote image and video URLs in
composition assets before using them as `src`, so Layercake downloads and caches
them ahead of rendering. `avatar` accepts `src` or `initials`.

## Counterpoint Type

`counterpoint_type` alternates fonts by word and aligns both faces on one
baseline. Words lift into focus one at a time. An optional exit reverses the
sequence, with `exit_mode='reverse'` retracing the entry and
`exit_mode='opposite'` sending words out through the other side.

```lua
local title = scene:counterpoint_type {
  text='MAKE EVERY FRAME COUNT.', x=82, y=295, width=1116, font_size=130,
  font_family='Inter Display', alternate_font_family='Source Serif 4 Display',
  alternate_scale=1.26, alternate_color='#eda6c2', gap=30,
  start=.3, duration=.95, stagger=.12, blur=20, lift=42,
  exit_at=3.55, exit_duration=.9,
}
```

Use one line of up to 64 words. `duration` includes the stagger, so longer
lines may need a shorter stagger or a longer duration. The alternate face
defaults to the system Serif family. Without `exit_at` the assembled line
holds. `parts.words` and `parts.ink` expose
word groups and paths in logical order. The layout includes the settled
`height`, `ink_width` and the `baseline` relative to the root. Set `fit`
and `text_align` to control the line's sizing and placement.

## Spiral Text

`spiral_text` carries a shaped line along an open spiral. Each glyph follows
the tangent and fades at the ends of the curve before wrapping around.

```lua
local spiral = scene:spiral_text {
  text='ROUND AND ROUND', x=475, y=132, width=720, height=456,
  font_size=34, radius=210, inner_radius=44, turns=2.4,
  copies=4, direction='inward', clockwise=true, period=7.2,
  show_path=true, path_color='#65e783ab',
}
```

`radius` defaults to 42% of the shorter side and `inner_radius` to 23% of
`radius`. Set `turns` from .5 to 4, `direction` to `inward` or `outward`,
and `clockwise` to choose the winding. `period` is the time in seconds for
one full traversal. The text holds its starting layout until the scene-local
`start` time.

Choose 1–8 evenly spaced `copies` with up to 256 visible graphemes total.
Font size can shrink to give the copies and turns room. `parts.glyphs` holds
the retained `{root, ink, text}` records, `parts.path` exposes the optional
guide, and `layout.path_length` gives the curve length in pixels.

Both typography builders accept `color`, `font_family`, `font_size`, and
`font_weight`. Their primary font and color default to the component theme.

## Editorial typography

The title and word builders fit shaped native text paths to a layout box. Use
`x`, `y`, `width`, `height`, `font_family`, `font_size`, `font_weight`
and `color` to style the text. Times are scene-local seconds.

- `type_mosaic` slides up to 32 `blocks` into individual clips from
  alternating sides. Each block supplies `text` and local pixel
  `x`, `y`, `width` and `height` inside the layout, plus optional font
  and color overrides. `parts.blocks` exposes each clip, group and ink path.
- `beat_replace` takes up to 64 `beats` of `{at, text, color?}` in strictly
  increasing time order. The active word changes on the cue, then settles
  over `punch_duration`. Set `punch` to adjust the initial scale or
  `period` (greater than the last cue time) to loop the sequence.
- `pixel_crash` breaks `text` into shifted rectangular fragments between
  `start` and `start + duration`. Use `strength` for the displacement
  and `seed` for repeatable variation. Use `accent` for the debris color
  or `debris=false` to hide the small pixels.
- `zipper_title` uncovers `text` as a slider opens a zipper. Set `angle`
  in degrees, `tooth_size` in pixels, and `tooth_color`, `tape_color`
  and `slider_color` to style the hardware.
- `trace_title` lights the native glyph contours in order, starting over a
  dim guide and holding the finished outline. Set `stroke_width` in
  pixels, `guide_opacity` from 0 to 1, `start` and `duration`.
- `type_shuttle` loops 2–32 `lines` upward over a `period` in seconds.
  Set `visible_rows` for the spacing, `edge_blur` for softness outside the
  focus lane, and `lane_color` for its markers.
- `split_headline` lifts the centered `text` as `second_text` enters below
  a divider. `bridge_text` and its rules use the `accent` color. The motion
  lasts `duration` seconds after `start`. Its parts are `first`, `second`
  and `bridge`.
- `split_caption` opens one shaped headline at its vertical ink midpoint.
  `caption` appears in the gap as the halves move apart. Set `gap` in
  pixels from 2% to 60% of `height` and style the small type with
  `caption_color`. Its parts are `whole`, `upper`, `lower` and `caption`.
- `outline_offset` separates two outline impressions of `text` during a
  brief pulse. Set `offset` and `stroke_width` in pixels, `accent` and
  `second_color` for the outlines, and `start` and `duration` for timing.

```lua
scene:beat_replace {
  beats={{at=.25, text='SET'}, {at=.8, text='THE'}, {at=1.4, text='PACE.'}},
  period=2.5, punch=.23, punch_duration=.26,
}
scene:trace_title {
  text='TRACE LIGHT', width=1100, height=280, font_size=168,
  color='#ff9fdd', start=.33, duration=1.95, stroke_width=3.2,
}
scene:split_headline {
  text='SOFT', second_text='LOUD', bridge_text='AND STILL',
  width=920, height=363, font_size=145, color='#2a1725', accent='#bd274f',
  start=.55, duration=1.65,
}
scene:split_caption {text='OVERTONE', caption='A SECOND FREQUENCY', gap=96}
```

## Night driving and lyric effects

These builders use editable text and native vector geometry. Position each effect
with `x`, `y`, `width` and `height`, and use the returned `parts` to style its nodes.
Timing follows the scene or sequence that contains the effect.

| Builder | Controls |
|---|---|
| `caption_relay` | Add one to eight `chunks` on a shared baseline. A chunk can be a string or a record with `text`, optional `at` and `duration` in seconds, and font and color overrides. `stagger` sets implicit cue spacing and `gap` sets the space in pixels. |
| `lyric_duet` | Set `upper` and `lower` phrases and their optional style records. `delay` offsets the second entrance, `travel` controls the slide in pixels, and `pulse_color` tints its arrival. |
| `star_punctuation` | Place `sparkles` twinkling accents beside `text`. Set `sparkle_size` in pixels, `sparkle_color` and `period` in seconds. |
| `lyric_handoff` | Exchange `outgoing` and `incoming` phrases through opposing sides. Optional style records override each phrase. Use `gap` in pixels and `start` and `duration` in seconds. |
| `defocus_exit` | Spread `text` into `ghosts` as it fades. Set `direction`, `amount` in pixels, `ghost_color`, `start` and `duration`. |
| `syllable_stutter` | Pulse `prefix` before revealing the full word with `suffix`. Set `pulses`, `interval` in seconds, and the visible fraction `duty`. |
| `credit_lockup` | Arrange exactly three `lines` with two smaller credits. Lines can be strings or style records with `text`. Set `upper_credit`, `lower_credit`, `credit_style`, `stagger` and `duration`. |
| `neon_city` | Project `buildings` per side with window `rows` and `columns`. Set `horizon`, `vanishing_x`, `palette`, `facade_color` and `side_color`. |
| `lane_flow` | Set signed `lanes`, `dashes` per lane, `dash_length` as a fraction of spacing, `dash_width` and `road_width` as fractions of width. |
| `speed_ribbons` | Stream `count` tapered trails across the frame. Set normalized `length` and `thickness`, `slope`, `palette` and `highlight_color`. |
| `road_reflections` | Author `lights` with normalized `x`, `y`, `width`, `length`, optional `color` and `intensity`. Set `segments`, `shimmer` and `horizon`. |
| `overhead_lanes` | Slide horizontal rows of markings. `rows` are vertical fractions of height. Set `dashes`, `dash_length`, `thickness` and `color`. |
| `sign_parallax` | Move `count` striped signs on `planes` with different speeds. Set `horizon`, `palette` and `panel_color`. |
| `heart_lamps` | Pulse two heart-shaped lights. Set `spacing` in lamp radii, `period`, `stagger`, `strength`, `color`, `second_color` and `highlight_color`. |
| `wheel_glint` | Rotate the rim at `rpm` while a glint moves at `glint_speed` in degrees per second. Set `spokes`, `color`, `glint_color` and `second_color`. |
| `swing_charm` | Swing a faceted pendant from a pivot. Set `amplitude` in degrees, `period`, `damping`, `length`, `phase` and the gem and wire colors. |
| `rearview_mirror` | Move procedural light layers inside a tapered frame. Set `lights`, `seed`, `speed`, `sway` in degrees and the frame and reflection colors. |
| `dash_indicators` | Advance a highlight through `segments` at `rate` segments per second. Set `tilt` in degrees and the lamp and housing colors. |
| `chrome_insignia` | Fit editable `text` with a moving metallic reflection. Set `depth` and `bevel` relative to ink height, `angle`, `period` and the metal colors. |
| `lens_ghosts` | Breathe a long light beam around `center_x`, `center_y`. Set `angle`, `reach` relative to width, `period`, `strength` and `ghosts` up to eight. |
| `bokeh_drift` | Drift `count` defocused discs with editable `speed`, `softness`, `palette` and repeatable `seed`. |
| `phosphor_title` | Illuminate shaped `text` with moving `rows`, each lit for its spatial `duty` fraction. Set `period`, `color` and `accent`. |

The six driving builders accept signed `speed` and an initial `phase` from 0 to 1.
The driving and dashboard builders expose `set_state` for appearance and motion
edits while keeping the configured number of repeated elements fixed.

```lua
scene:caption_relay {
  chunks={'AFTER', {text='자정', font_family='Noto Sans CJK KR'}, 'WE', 'GLOW'},
  stagger=.38, duration=.28, gap=25,
}
scene:road_reflections {
  lights={{x=.25, y=.55, color='#ff509b'}, {x=.75, y=.58, color='#68ead8'}},
  horizon=.54, speed=.8, segments=15,
}
scene:phosphor_title {text='ELECTRIC', rows=22, duty=.58, period=.64}
```

## Complete layouts

`form_panel` takes `fields` containing `label`, `type = "text" |
"textarea" | "checkbox"`, `value`, `placeholder`, `helper`, `error`, and
`checked`. Set `title`, `description`, `padding`, `field_gap`, and `submit_text`
on the panel. `submit_state` is `ready`, `disabled`, `loading`, or `success`.
Use `helper_position = "above"` to place guidance between a field label and
control. A field can also set `prefix` and `prefix_width` for a fixed input
prefix, `fill` for its control, `height` for its row, or `error_icon = true`.
The panel accepts `description_height`,
`description_size`, `title_size`, `fill`, and `submit_icon`.
`set_state {fields = {[index] = {value = ..., error = ...}}, submit_state = ...}`
updates a form without rebuilding it. The panel height must fit its fields.

`spreadsheet` takes `columns` for row 1 and `rows` for subsequent rows. Set
`visible_rows`, `row_height`, `column_widths`, `formula_height`,
`letters_height`, `gutter_width`, `font_size`, `header_font_size`,
`badge_font_size`, and `formula` for layout. Cells can be strings
or `{text, color, fill, align, bold, mono, badge}` records; `badge = true`
draws a pill for values such as status. A
`selected = {row = 7, col = 4}` cell and
`range = {row_start = 2, row_end = 6, col_start = 4, col_end = 4}`
can also be changed with `set_state`. Row numbers include the header row.
Use `surface_gradient`, `formula_gradient`, `grid_color`, `letters_fill`,
`gutter_fill`, `heading_fill`, and `active_header_fill` to style a full-sheet
layout without changing cell data.

`calendar` takes `days = {{label = "Mon", date = "10"}, ...}` and
`events = {{day = 1, start = 10, finish = 11, title = "Review"}, ...}`.
Times are hours in 24-hour decimal notation, so `13.5` means 1:30 PM.
`start_hour`, `end_hour`, and `selected_day` set the visible range and
highlight. Add `title` and `date_range` for a complete week panel.
`compact_time_labels` shortens the hour rail. Events accept `fill`, `color`,
`border_color`, `detail`, `detail_icon`, `subdetail`, `subdetail_icon`, and
`time_label` styling overrides. `surface_gradient`, `gutter_width`,
`title_height`, and `day_header_height` adjust the panel. An event can use
`gradient`, `title_size`, `time_size`, `detail_size`, `top_offset`, or `height`.
`min_event_height` or an event's `min_height` can keep short events readable;
the card may then extend beyond its time slot.

## Controls and animation

`button` supports `primary`, `secondary`, `destructive`, `icon`, `flat`, and
`raised` variants. A raised button exposes `parts.face_group` and its rounded
body as `parts.bottom` (`parts.right` is an alias). Its `depth` defaults to 5
pixels. Pressing moves the face down into the body. `set_state` takes `press` from 0 to 1, or `pressed` as
a boolean. `click` creates a short sequence and samples the state from time,
so seeking backwards reproduces the same frame.

```lua
local button = ui.button(scene, {
  x = 300, y = 400, width = 180, height = 54,
  variant = "raised", depth = 5, text = "Launch",
})
button:click(scene, {
  at = 1.25, press_duration = 0.08,
  hold_duration = 0.04, release_duration = 0.12,
})
-- Or drive it yourself: button:set_state {press = 0.5}
```

`text_field`, `search_field`, `checkbox`, `radio_group`, `switch`, `slider`,
`tabs`, `sidebar`, `menu`, `result_list`, and `command_palette` have `set_state`
methods. State changes are immediate by default. For timed movement, call
`animate_to` on a scene sequence; the selection indicator or control is sampled
from sequence time, so reverse seeks produce the same result:

```lua
local stage = scene:sequence {start = 0, duration = 3}
local tabs = ui.tabs(stage, {items = {"Home", "Files", "Settings"}, selected = 1})
tabs:animate_to(stage, {at = 0.5, duration = 0.3, selected = 3})
local toggle = ui.switch(stage, {y = 60, checked = false})
toggle:animate_to(stage, {at = 1, duration = 0.25, checked = true})
```

`checkbox` animates its background and drawn checkmark; `radio_group` scales
the selected dot; `switch` fades the track color and slides the thumb.
Timed component transitions default to 0.25 seconds with an ease-out curve.
Pass `duration` to change the speed, or `easing = "linear"` or
`easing = "ease_in_out"` to override the curve.
`toast`, `banner`, `activity_feed`, and `empty_state` accept `info` alongside
`success`, `warning`, and `error`. The default info color is blue.
`slider` accepts `value` or an ordered `values = {min, max}` pair for a range
slider. `tabs` accepts `underline`, `pills`, or `segmented` variants. Named
nodes in `parts` remain usable with ordinary property tracks.

`activity_feed` accepts per-item `state`, `circle_size`, `outlined`, `border_color`,
`border_width`, `dashed`, `dash_pattern`, and `icon`. Reserve extra positions with
`max_items`, then use `set_state {items = ...}` to add or remove entries, or
`animate_to(stage, {at = ..., duration = ..., index = ..., item = ...})` to
transition one entry. `remove = true` fades it out; `animate_dashes(stage)` moves
dashed borders. `kanban_board` accepts column and card fills and borders, card
descriptions and tags. Give cards stable `id` values, then call
`animate_to(stage, {columns = ..., at = ..., duration = ...})` to move them
between columns; header counts update with the move. `chat_thread` accepts `bubbles = false` globally or
`bubble = false` per message, plus bubble colors, borders, radius and width.
Set `fit_bubble_width = true` to size each bubble to its message, name,
reactions, and receipt. `max_bubble_width` caps the width in pixels; if omitted,
`bubble_width` (default 76% of the thread width) supplies the cap. A message
can override either option. Long text wraps at the cap, so choose a
`row_height` that fits the wrapped lines. Without this option, bubbles keep
their existing fixed width.
Set `max_messages` to reserve room for messages added by `set_state` or
`animate_to`. A message may also specify `delivery = "sending" | "sent" |
"delivered" | "received" | "read"` (or `{state, time, color}`),
`reactions = {{emoji = "👍", count = 2}, ...}`. Set `max_reactions` and a
generous `row_height` when showing several reactions or metadata rows. These
details are rendered into the composition, including exported video.
`sent` draws one check; `delivered` and `received` draw two checks with a small
horizontal overlap; `read` draws the same two checks in blue, with the `Read`
label in the same color. The checks sit close to their labels. Override the
check color with `delivery = {state = "read", check_color = "#..."}`.
Messages may include `user_name = "Casey"`, `timestamp = "09:41"`, and
`avatar = "portrait.png"`. By default, the timestamp appears in the bubble's
top right corner for left-side messages, with the name on the left. Right-side
messages place the timestamp on the left and the name on the right.
Use `avatar = {initials = "C", fill = "#5760a8", color = "#ffffff"}` for a
colored initials avatar, or `avatar = true` to derive an initial from the
name. Image avatars are circularly cropped. Set `avatar_size` (default 34),
`avatar_gap` (default 9), and `name_font_size` (default 12) on the thread.
`avatar_position = "bottom"` aligns an avatar with the bubble's bottom edge;
the default is `"top"`. `bubble_tail = true` changes the bubble to a single
curved outline. With an avatar beside the bubble, the tail extends horizontally
left or right and stops two pixels before the avatar. Its edge aligns with
the avatar's top when `avatar_position = "top"`, or its bottom when
`avatar_position = "bottom"`. With
`metadata_outside = true`, it extends vertically above the bubble and also
stops two pixels short of the avatar. The vertical tail and avatar share
the bubble's outer edge. Set
`bubble_tail_rise` on the thread or message to control the tail's length in
either direction. Set `metadata_outside = true`
to put the name and avatar above the bubble on the speaker's side, with the
timestamp on the opposite side, and reactions and delivery status below it.
Bubble height follows
the message text, so short messages do not fill the whole row. These options
work on the whole thread or on individual messages, and can change through
`set_state` or `animate_to`.

```lua
ui.chat_thread(stage, {
  width = 670, fit_bubble_width = true, max_bubble_width = 390,
  metadata_outside = true, row_height = 150,
  messages = {{
    text = "Publishing the final cut now.", mine = true,
    user_name = "You", avatar = "portrait.png", timestamp = "12:21",
    delivery = "read", reactions = {{emoji = "🔥", count = 1}},
  }},
})
```

Named or timestamped messages default to a 100-pixel row; outside metadata
defaults to 160 pixels. `row_height` sets the spacing between messages. Leave
enough room for wrapped text, header, and optional footer.
Reaction pills size to their contents; `reaction_padding` (default 7) and
`reaction_gap` (default 5) adjust their spacing.
`chat:highlight(stage, {index = 2, at = 1, duration = .8, kind = "box",
target = "word", text = "draft"})` animates a soft box, underline, or glow.
Use `target = "link"` for a link substring or `target = "message"` for the
whole message. Word and link lookup covers the first text line; `bounds =
{x, y, width, height}` lets a wrapped target use explicit geometry.

`media_player` draws the image or video directly, with an optional `radius` and
progress bar immediately below it. It shows a central play icon while paused.
Use `show_play_icon = true` to keep it visible while playing, or
`indicate_play(stage, {at = ..., duration = ..., fade_duration = ...})` for a
start cue that fades in and out. `animate_to(stage, {playing = true, at = ...})`
fades the paused icon when playback starts.
`request_response` accepts `request_headers`, `request_body`,
`response_headers`, and `response_body`. Headers can be a name/value table or
an ordered array. Use `phase = "request"`, `"loading"`, or `"response"`, or
`animate(stage, {at = ..., send_duration = ..., loading_duration = ...,
reveal_duration = ...})` to show the request, spinner, and response in order.
`prettify_request`, `prettify_response`, or `prettify_json` format JSON bodies;
`Layercake.components.pretty_json(value)` also returns formatted JSON text.
`badge` accepts `kind = "success" | "info" | "warning" | "error"` and
`variant = "soft" | "solid" | "outline" | "subtle"`.

`selection_box` accepts `clip = true` and a `content = function(clip) ... end`
callback. Set `cursor = "pointer"` to attach a cursor to its resize handle.
Call `animate_to(stage, {at = ..., width = ..., height = ...})` to resize its
border, clip, handles, and cursor together. `text_selection` highlights
character positions with zero-based `start` and `finish`; pass `input = true`
for a field surface, then use `set_state` or `animate_to` to move the selection.

`skeleton` accepts custom `blocks`, each with `x`, `y`,
`width`, `height`, and optional `radius`, plus `shimmer = true` and
`animate(stage)`. Its soft shimmer sweeps once across all blocks. To synchronize
multiple placeholders in one sweep, create a `skeleton_group` with `items`
and call `animate` once:

```lua
local group = ui.skeleton_group(scene, {
  width = 440,
  items = {
    {x = 0, y = 0, width = 440},
    {x = 0, y = 125, width = 200},
    {x = 220, y = 125, width = 220},
  },
})
group:animate(scene)
```

Use `group:add_skeleton {x = ..., y = ..., width = ...}` to add another placeholder.
Rings and spinners use solid strokes; bar and line charts accept `value_axis = "left"`, `"right"`,
or `"both"`. Bar, line, and donut charts accept `style = "clean"`, `"minimal"`,
`"grid"`, or `"vibrant"`. `padding` gives bars and lines room inside the plot.
Each bar can be a number or a `{value = ..., color = ..., radius = ...}` record;
`bar_styles[i]` overrides individual bars. Donut segments use filled ring
sectors with slight overlap to hide raster seams. `breadcrumb` and list builders accept `gap`.

For data builders, charts take numeric or `{id, value, label, color}` `values`
arrays, including reactive values; `comparison_bars` takes `{label, value}`
records with a default range of 0 to 1. `flow_diagram` takes a
`nodes` array. `tree_diagram` nodes can specify `depth` and `parent` (an earlier
one-based index). `qr_code` encodes UTF-8 byte strings up to 78 bytes with
`error_correction='L'|'M'|'Q'|'H'` and includes a quiet zone. Plain codes default
to L; codes with `center_image` default to H. Logo clearance removes whole cells
and selects a larger version when needed to preserve control patterns. The
neighboring cells keep their rounding, while the image and padding stay clear. Its
modules are encoded natively as one path node, available as `parts.path` or
`parts.modules[1]`.

`step_path` spaces its nodes evenly by step number. `timeline` positions each
event by its `at` value from 0 to 1. Both draw connector lines behind nodes.
Nodes accept `shape = "circle" | "square" | "rounded" | "diamond"`, `size`,
`fill`, `state`, `outlined`, `border_color`, and `content` (text or a callback),
or `icon = "check" | "close"`. Use `set_state {index = ..., item = ...}` or
`animate_to(stage, {index = ..., item = ..., at = ...})` to update a node.
Pass an `items` or `steps` list to animate several steps together; sizes and
colors interpolate, including across interrupted schedules. Tree reveals use
`animate(stage,{at=...,duration=...,connector_duration=...,level_gap=...})`: all
arrows to a generation draw together, followed by all nodes in that generation.
Set `animate=false` on the tree or its animation call for an immediate static
drawing. QR defaults are black squares on white; requested `cell_rounding` or
`cell_shape="rounded"` joins connected modules (zero gap), including control
cells. Styling always applies to every cell. Use `rounding_mode="cell"` for separate
module rounding.
`connector` and flow/tree diagrams use an open arrowhead. Flow and tree arrows
stop about 2 pixels before the destination border; tree branches use rounded orthogonal
elbows. On a standalone connector, pass `route = "elbow"` with optional
`elbow_x` and `corner_radius`, or `arrow_style = "none"` to omit the head.
Connector labels accept `label_background_color` (transparent by default) and
`label_background_radius` (0 px). Radius must be finite and nonnegative. The
shaft still has a real gap around the label when a background is requested.

## Family and organization hierarchies

`genealogical_tree` uses a `people` array with unique string IDs and a `families`
array. Each family has one or two `parents` IDs and a `children` ID array.
Partners share a generation, including a spouse whose ancestors are unknown.
A person may have multiple unions, but belongs to only one parent family.
Ancestry/partnership cycles and missing or duplicate IDs report an error.
Family forests center couples over their descendant groups. Pedigrees joining
multiple ancestral families use a generation-row layout.

```lua
local stage = scene.add:sequence {duration = 4}
local family = stage.add.diagrams:genealogical_tree {
  width = 960, height = 480,
  people = {
    {id = 'alex', name = 'Alex Rivera', dates = '1962–2021'},
    {id = 'nora', name = 'Nora Rivera', dates = '1965–'},
    {id = 'jamie', name = 'Jamie Rivera', dates = '1988–'},
  },
  families = {{parents = {'alex', 'nora'}, children = {'jamie'}}},
}
family:animate(stage, {at = 0, duration = .4, connector_duration = .3})
```

`organization_chart` uses a `nodes` array. A record's optional `parent` is its
manager's ID. References can point to records anywhere in the array. Multiple
roots are supported. Subtree layout centers managers over their reports and
keeps cards from overlapping.

```lua
local stage = scene.add:sequence {duration = 4}
local organization = stage.add.diagrams:organization_chart {
  nodes = {
    {id = 'ceo', name = 'Avery Chen', role = 'Chief executive'},
    {id = 'engineering', name = 'Priya Shah', role = 'Engineering', parent = 'ceo'},
    {id = 'product', name = 'Mateo Ruiz', role = 'Product', parent = 'ceo'},
  },
}
organization:animate(stage, {duration = .45, connector_duration = .35, level_gap = .1})
```

Both components expose `parts.nodes` in input order, `parts.by_id[id]`,
`parts.edges`, `parts.incoming[id]`, and `parts.content`; genealogy also exposes
`parts.partners`. Card handles contain `root`, `surface`, `title`, `subtitle`,
and `avatar`. Edge handles contain `root` and a `paths` array. Records accept
`name` (or `label`/`title`), `role`/`subtitle`/`dates`, `initials`, `image`,
`color`, and `fill`.

Layout options include `node_width` (default 192, minimum 90), `node_height`
(82, minimum 60), `gap` (32), `level_gap` (64), `partner_gap` (24), and `padding`
(20). `width` and `height` default to the natural layout and scale the content
down to fit when specified. Style options include `fill`, `accent`, `radius`,
`border_color`, `line_color`, `line_width`, `font_size`, and `detail_size`.
Large datasets may require a larger viewport to keep text readable.

Components draw all cards and connectors immediately by default. Call
`animate(stage, timing)` with a sequence stage to reveal roots, then draw all connections to the
next level in parallel, then reveal that level's cards together. Each connection
draws its vertical stem first, then splits into continuous branches growing
outward and down toward the children. Partner bridges appear with their cards.
Timing uses
the stage's local seconds and supports reverse seeking. `duration` controls
card reveals, `connector_duration` controls line drawing, `level_gap` controls
the pause between levels, and `easing` accepts `linear`, `ease_out` (default),
or `ease_in_out`. Set `animate=false` on the component or animation call for an
immediate static diagram. Empty datasets are valid; arrays are dense and capped
at 512 entries.

Omit `parent` on each organization node that should start at the top level.
These independent roots share a row; each person's `parent` still identifies
one manager. For zooming and panning, place either component inside a `clip`
and transform its `root`. Omit the component's `width`/`height` to retain its
natural size instead of fitting the dataset into the viewport:

```lua
local viewport = scene.add:clip {x = 40, y = 40, width = 800, height = 500}
local chart = viewport.add.diagrams:organization_chart {
  animate = false,
  nodes = {
    {id = 'product', name = 'Product lead'},
    {id = 'engineering', name = 'Engineering lead'},
    {id = 'designer', name = 'Designer', parent = 'product'},
    {id = 'developer', name = 'Developer', parent = 'engineering'},
  },
}
chart.root:set {scale_x = 2, scale_y = 2, x = -80, y = -20}
```

The scale and position values can be states or timeline animations. Negative
`x`/`y` scroll the content left/up within the fixed clipped viewport.
`animate=false` disables the chart's reveal animation while allowing authored
zoom/pan motion. It also overrides later `animate` calls. To stop an existing
reveal and show everything immediately, call `chart:animate(stage, {animate=false})`.

The [structured diagram APIs](structured-diagrams.md) cover `mind_map`,
`tournament_bracket`, `database_schema`, `dependency_graph`, `decision_tree`
and `fishbone`, including their domain actions and static/animated examples.

## Reactive data components

Numbers, metrics, meters, charts, proportions, ranking, timers, unit grids, and
heatmaps accept animated state. See [Data components](data-components.md) for
options, examples and stable IDs.

See [Advanced components](advanced-components.md) for Sankey diagrams, Gantt
charts, treemaps, Venn diagrams, radar charts, box
plots and filmstrips, including reactive inputs.

See [Captions and sequence diagrams](timed-components.md) for timed subtitles,
speaker labels, word highlighting, participants, messages, activation bars,
loops and notes.

See [Workflow and analytical components](analytical-components.md) for
swimlanes, sunbursts, candlesticks, volume, and
indicator overlays and examples.

Charts, media carousels, audio visualizers, measurement overlays, LaTeX and structured formulas,
and reactive tables are documented in [the extended component guide](extended-components.md).

Math derivations, chord diagrams, and
calendar heatmaps are documented in
[the explainer component guide](explainer-components.md).

Equation transitions, number lines, and geometry constructions are documented in
[the teaching component guide](teaching-components.md).

See [Catalog refinements](catalog-refinements.md) for configurable spacing,
item animations, device accessories, Lucide icons, QR styling, and code examples.
