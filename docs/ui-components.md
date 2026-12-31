# Animated interfaces

## UI

| Index | Component | Interaction |
|---|---|---|
| 01 | [App dock](#01-app-dock) | Hover, magnify and launch an app |
| 02 | [Token input](list-ui.md#02-token-input) | Type a name, accept a suggestion and remove a recipient |
| 03 | [Reorderable list](list-ui.md#03-reorderable-list) | Lift a row and insert it elsewhere in a playlist |
| 04 | [Swipe actions](list-ui.md#04-swipe-actions) | Reveal archive, pin and delete actions, then undo |
| 05 | [Collaborative cursors](editor-ui.md#05-collaborative-cursors) | Select regions and comment on an artboard |
| 06 | [Video timeline](editor-ui.md#06-video-timeline) | Scrub tracks and trim a clip to a cut on another track |

## UI 2

| Index | Component | Interaction |
|---|---|---|
| 01 | [Radial menu](workspace-ui.md#01-radial-menu) | Choose a brush size and draw a stroke |
| 02 | [Variable font inspector](workspace-ui.md#02-variable-font-inspector) | Scrub weight, width and slant |
| 03 | [Spreadsheet autofill](productivity-ui.md#03-spreadsheet-autofill) | Extend a numeric series and update the bars |
| 04 | [Date range picker](productivity-ui.md#04-date-range-picker) | Preview an inclusive date range and confirm |
| 05 | [Drag to schedule](productivity-ui.md#05-drag-to-schedule) | Drop a task on a calendar and resize it |

## Timing and appearance

These are visual components for video. They draw simulated interactions
without accessing your desktop. Call `scene.add:app_dock {}`
or use a [themed factory](components.md). Each handle exposes `root`, `add`,
`parts`, `layout` and `set_state`. The handle retains its nodes across seeks.

- Set `at` (default 0.2) and `duration` (default 4.6) in seconds relative
  to the enclosing scene or sequence. The interaction holds its initial
  and final states outside this interval.
- Override timing with `progress` from 0 to 1. A [reactive value](reactive-values.md)
  can drive a pause, reversal or custom easing. Patches merge with prior settings.
- Set `width`, `height` and `font_family` at creation. Each component scales
  uniformly to fit its bounds. `parts.content` clips the stage and `parts.art`
  contains the centered illustration. Width accepts 64–4096 and height 36–4096.
- Update `x`, `y`, `opacity`, `name`, `accent` and `show_cursor` with
  `set_state` or reactive values. The cursor is visible by default.

## 01 App dock

`scene.add:app_dock` (940 × 332) magnifies adjacent icons as the pointer moves,
then launches one with a bounce and a running indicator.

```lua
local dock = scene.add:app_dock {
    apps = {
        {label="Files", icon="folder", color="#2786EC", running=true},
        {label="Inbox", icon="mail", color="#6657DF", badge=3},
        {label="Music", icon="music-2", color="#E43761"},
    },
    launch=3, magnification=0.8,
}
```

- `apps` is fixed at creation. Supply 2–10 records with a nonempty `label`
  and a bundled Lucide `icon`. The optional `color` defaults to the theme's
  info color. `badge` accepts integers from 0 to 999. Zero hides it.
  `running` defaults to false.
- `magnification` ranges from 0 to 1 and defaults to 0.7. Set `hover` to a
  one-based icon index, including fractional positions between icons, to
  drive the pointer yourself. A manual hover suppresses the automatic
  launch unless you also supply a `launch` index.
- `launch` selects the app to bounce. The default target is three quarters of
  the way through the row, rounded up.
- Parts include `tray`, `app_1`, `symbol_1`, `running_1`, `tooltip` and `pointer`.
