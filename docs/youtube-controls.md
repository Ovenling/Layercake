# YouTube controls

Native, transparent overlays animate a hand clicking YouTube-style controls.
The [action bar](#action-bar) combines Like, Dislike, Subscribe, and Notifications
in one row with a shared cursor and editable click schedule. Three individual
components click Subscribe, Like, or Notifications once and hold the completed
state. Seeking produces the same result in either direction. These are motion
graphics and do not operate a YouTube account.

## Individual controls

| Builder | Label before → after | Icon animation |
| --- | --- | --- |
| `youtube_subscribe` | Subscribe → Subscribed | Play triangle becomes a check; red becomes light gray. |
| `youtube_like` | Like → Liked | Outline thumbs-up fills on the click, pops briefly, and settles. |
| `youtube_notifications` | Notifications → All notifications | Outline bell fills, rings briefly, and settles. |

Labels are vertically centered using their visible glyph bounds after fitting the
current text and font. They remain editable native Text nodes.

```lua
return Layercake.composition {
  width = 704, height = 424, fps = 60, duration_in_frames = 240,
  setup = function(scene)
    scene.add:youtube_like {
      x = 172, y = 132,
      click_at = 1.2, duration = 1,
      click_sound = true, -- optional; false by default
      click_volume = 1,
    }
  end,
}
```

Use any builder from the table above. All are available through `Layercake.components` and themed `scene.add` factories. Omitting `click_sound` keeps the control completely silent.

| Option | Default | Contract |
| --- | --- | --- |
| `width`, `height` | `360`, `160` | Fixed canvas; width 200–4096, height 96–4096. Artwork and hand stay within it. |
| `click_at` | `1.2` | Fixed, finite, nonnegative number of seconds in the enclosing scene or sequence. |
| `duration` | `1` | Fixed, finite, strictly positive number of seconds controlling the gesture. |
| `click_sound` | `false` | Fixed boolean; enables exactly one bundled `scene.sfx.click` cue. |
| `click_volume` | `1` | Fixed, finite number from 0 to 16, validated even when sound is off. |
| `show_cursor` | `true` | Editable boolean. |
| `label`, `completed_label` | Control labels above | Editable UTF-8 strings, up to 65536 bytes; fitted to the button. |
| `idle_color`, `active_color` | Subscribe `#FF0033` / `#E5E5E5`; other controls `#272727` / `#E5E5E5` | Editable native colors. |
| `text_color`, `active_text_color` | `#FFFFFF`, `#0F0F0F` | Editable label and icon colors. |
| `cursor_color`, `cursor_outline` | `#FFFFFF`, `#171717` | Editable native colors. |
| `font_size`, `font_family`, `font_weight` | `16`, theme family, `600` | Fixed; size 8–128, weight 1–1000. Fitted type is at least 8 actual pixels. |
| `x`, `y`, `opacity`, `name` | `0`, `0`, `1`, `''` | Editable placement, opacity 0–1, and native layer name. |

The label and colors change exactly at `click_at`. The hand approaches from `click_at - 0.6 * duration`, presses during the final `0.1 * duration` before the click, releases over `0.12 * duration`, and leaves by `click_at + 0.4 * duration`. A gesture beginning before zero starts partway through its approach. There is no repeated click or loop. Cursor visibility does not affect click timing or sound.

Ordinary nested groups inherit their enclosing sequence clock. Nested sequences, including custom `time_origin`, use their local `click_at`; sound adds every enclosing `time_origin` to obtain the global cue time. Sound-enabled controls must be constructed during composition setup. A negative or non-finite resulting global cue time is rejected before the control allocates nodes or publishes audio. Seeking never schedules a second cue. Silent defaults add no audio track.

```lua
local c = scene.add:youtube_notifications {}
c:set_state {
  label = 'Notify me', completed_label = 'All notifications',
  active_color = '#E5E5E5', active_text_color = '#0F0F0F',
  cursor_color = '#FFFFFF', show_cursor = true,
}
```

`set_state` validates the complete state before applying it, including currently hidden labels and colors. Invalid patches roll back. Timing, audio, canvas and font options remain fixed after construction. Content callbacks are unsupported.

Every individual control exposes `root`, `parts`, `layout`, `set_state` and bound `add`. Shared native parts are `content`, `button`, `background`, `icon`, `label`, `cursor` and `cursor_body`. `layout` includes canvas dimensions, button bounds, the fingertip click point, and cursor scale. Reactive component styling owns these parts; use `set_state` for lasting edits.

| Control | Additional named parts |
| --- | --- |
| Subscribe | `play`, `check` |
| Like | `thumb` |
| Notifications | `bell`, `clapper`, `ringing` |

The [rendering fixture](../tests/fixtures/lua/youtube_controls_render.lua) lets
you select Subscribe, Like, or Notifications using its `component` input.

## Action bar

`youtube_action_bar` shows Like, Dislike, Subscribe, and Notifications in that
order. Like and Dislike are icon-only buttons; Subscribe and Notifications keep
their labels. One hand cursor travels between the buttons. All four controls
are visible by default, and hiding a control compacts the remaining buttons
into a centered row.

```lua
return Layercake.composition {
  width = 1280, height = 400, fps = 60, duration_in_frames = 360,
  setup = function(scene)
    scene.add:youtube_action_bar {
      x = 32, y = 32, width = 1216, height = 336,
    }
  end,
}
```

Omitting `clicks` uses this schedule, skipping any target hidden by its
`show_*` option without moving the other event times:

```lua
clicks = {
  {at = 1.2, target = 'like'},
  {at = 2.6, target = 'subscribe'},
  {at = 4.0, target = 'notifications'},
}
```

An explicit `clicks = {}` leaves the row idle. Custom schedules contain 0–128
events in a dense Lua array. Each event has a finite, nonnegative `at` in local
seconds and a `target` of `like`, `dislike`, `subscribe`, or `notifications`.
Times must be strictly increasing; simultaneous events and custom events that
target hidden buttons are rejected.

Each click toggles its target at the event time. Like and Dislike are mutually
exclusive: activating either clears the other, and clicking the active thumb
returns both to their inactive state. Subscribe and Notifications toggle
independently, including their icons and labels. The last state holds until
another event changes it. `duration` scales each press, thumb pop, and bell ring
without changing event times. Seeking reconstructs this state directly from
the schedule, including when seeking backwards.

```lua
local bar = scene.add:youtube_action_bar {
  show_notifications = false,
  clicks = {
    {at = 0.8, target = 'like'},
    {at = 1.6, target = 'dislike'}, -- clears Like
    {at = 2.8, target = 'subscribe'},
    {at = 4.0, target = 'subscribe'}, -- returns to Subscribe
  },
  click_sound = true,
}
bar:set_state {
  subscribe_label = 'Join', completed_subscribe_label = 'Joined',
  subscribe_color = '#D9264E', show_cursor = true,
}
```

| Option | Default | Contract |
| --- | --- | --- |
| `width`, `height` | `640`, `160` | Fixed canvas; width 320–4096, height 96–4096. |
| `show_like`, `show_dislike`, `show_subscribe`, `show_notifications` | `true` | Fixed booleans; hidden controls reserve no space in the row. |
| `clicks` | Like at 1.2s, Subscribe at 2.6s, Notifications at 4.0s | Fixed dense array of 0–128 events; omitted defaults skip hidden targets. |
| `duration` | `1` | Fixed, finite, strictly positive gesture duration in seconds. |
| `click_sound` | `false` | Fixed boolean; enables one bundled `scene.sfx.click` cue per event. |
| `click_volume` | `1` | Fixed, finite gain from 0 to 16, validated even when sound is off. |
| `show_cursor` | `true` | Editable boolean; affects neither click state nor sound. |
| `subscribe_label`, `completed_subscribe_label` | `Subscribe`, `Subscribed` | Editable UTF-8 labels, up to 65536 bytes each. |
| `notifications_label`, `completed_notifications_label` | `Notifications`, `All notifications` | Editable UTF-8 labels, up to 65536 bytes each. |
| `idle_color` | `#272727` | Editable inactive Like, Dislike, and Notifications background. |
| `subscribe_color` | `#FF0033` | Editable inactive Subscribe background. |
| `active_color` | `#E5E5E5` | Editable active background for all four controls. |
| `text_color`, `active_text_color` | `#FFFFFF`, `#0F0F0F` | Editable label and icon colors. |
| `cursor_color`, `cursor_outline` | `#FFFFFF`, `#171717` | Editable hand colors. |
| `font_size`, `font_family`, `font_weight` | `16`, theme family, `600` | Fixed; size 8–128, weight 1–1000. Labels are fitted and centered by visible glyph bounds. |
| `x`, `y`, `opacity`, `name` | `0`, `0`, `1`, `''` | Editable placement, opacity 0–1, and native layer name. |

The flat `Layercake.components.youtube_action_bar(parent, options)`, themed
`Layercake.components.with_theme(theme).youtube_action_bar(parent, options)`,
and bound `scene.add:youtube_action_bar(options)` factories share this API.
`scene.add:with_theme(theme):youtube_action_bar(options)` inherits the bound
parent and theme.

As with the individual controls, ordinary groups inherit their enclosing clock;
nested sequences use local seconds, including a custom `time_origin`.
Sound-enabled bars must be constructed during composition setup. Audio cue
times include every enclosing `time_origin`, and a negative or non-finite global
cue time is rejected. Seeking does not add cues. Silent defaults add no audio
track.

`set_state` validates the complete state before applying a patch, including
hidden labels and colors. Invalid changes roll back. Canvas, font, visibility,
schedule, duration, and audio options remain fixed; content callbacks are
unsupported.

The handle exposes `root`, `parts`, `layout`, `set_state`, and bound `add`.
`layout.width` and `layout.height` describe the canvas, and `layout.cursor_scale`
describes the hand. `layout.buttons` contains only visible target keys, each
with `x`, `y`, `width`, `height`, `click_x`, and `click_y` in canvas coordinates.

| Visible control | Named native parts |
| --- | --- |
| Like | `like_button`, `like_background`, `like_icon`, `like_thumb` |
| Dislike | `dislike_button`, `dislike_background`, `dislike_icon`, `dislike_thumb` |
| Subscribe | `subscribe_button`, `subscribe_background`, `subscribe_icon`, `subscribe_play`, `subscribe_check`, `subscribe_label` |
| Notifications | `notifications_button`, `notifications_background`, `notifications_icon`, `notifications_bell`, `notifications_clapper`, `notifications_ringing`, `notifications_label` |
| Shared | `content`, `cursor`, `cursor_body` |

Reactive component styling owns these parts; use `set_state` for lasting edits.
