# Creator and livestream graphics

Five native, retained graphics are available through `Layercake.components`, ordinary scene `add`, and each component’s bound `add`. These are individual authored graphics. Each returns `root`, `parts`, `layout`, `set_state`, and `add`.

```lua
local supporter = scene.add:subscriber_alert{
  width = 600, height = 250, supporter = 'Ana Petrović', tier = 'Studio member', months = 12,
  progress = Layercake.state.derived(function(ctx) return math.min(1, ctx.time / 4) end),
}
supporter:set_state{months = 13}
```

| Builder | Editable state | Stable named parts |
| --- | --- | --- |
| `subscriber_alert` | `supporter`, `initials`, `tier`, nonnegative integer `months`, `message`, `progress` | `body`, `avatar`, `initials`, `eyebrow`, `identity`, `membership`, `months`, `note`, `badge`, `badge_background`, `celebration` |
| `donation_alert` | `donor`, `amount`, `currency`, `decimals`, `message`, `progress` | `body`, `donor`, `amount`, `message`, `icon`, `rule` |
| `raid_alert` | `creator`, `initials`, nonnegative integer `viewers`, `message`, `progress` | `body`, `avatar`, `initials`, `eyebrow`, `identity`, `viewers`, `note`, `badge`, `badge_background`, `arrivals`, `arrival_icon`, `celebration` |
| `stream_goal` | `label`, integer `current`, positive integer `target`, `unit`, `complete_label`, `milestones`, `progress` | `label`, `readout`, `status`, `track`, `fill`, `milestones[id].root/marker/leader/label` |
| `pinned_comment` | `author`, `initials`, `message`, integer `reactions`, `liked`, `progress` | `body`, `avatar`, `initials`, `pin_icon`, `pin_label`, `divider`, `author`, `message`, `reaction`, `reactions` |

All builders also expose `background` and clipped `content`. Alert defaults are 600×250; goal and pinned comment defaults are 600×260. Minimum size is 300×180. `width`, `height`, `font_size` (8–128), `font_family`, and `font_weight` are fixed after construction. Standard `x`, `y`, `opacity` and color options `color`, `muted_color`, `accent`, `surface_color`, `secondary_color`, and `border_color` remain editable.

`progress` is an explicit 0–1 value, default 1. Alerts and pinned comments reveal their body with a small bounded vertical offset. Membership celebration rays peak halfway and disappear at both endpoints. Raid chevrons arrive within their reserved slot. The goal fill multiplies the capped current/target ratio by progress. No builder reads wall time, schedules callbacks, or accumulates per-frame changes; arbitrary seeking reproduces the same properties.

Subscriber, raid and pinned comment accept a fixed `avatar(parent, width, height)` callback. It runs once in a circular native mask inside a rectangular clip; its parent supports arbitrary native components through `parent.add`, including nested derived state. Without a callback the slot shows Unicode-safe initials. `initials` can be supplied explicitly. Donation graphics use a native receipt icon. Stars, chevrons, pins, and reactions use vector paths.

Counts are exact grouped integers from 0 through 1,000,000,000,000. Unreadable numeric labels fail validation instead of truncating. Donation `amount` is finite, nonnegative and at most 1,000,000,000; `decimals` is 0, 1, or 2 (default 2). Amounts with more precision than the authored decimals are rejected. `currency` is a nonblank UTF-8 label, default `USD`; it is shown verbatim before the amount, for example `EUR 1,234.50`. There is no exchange-rate lookup or implicit currency rounding.

Goals allow zero current and current greater than target. Fill never exceeds its track; completion follows the real current value even while reveal is in progress. `milestones` defaults to an empty array and accepts up to six `{id, value, label}` records with strictly increasing nonnegative integer values no greater than target. IDs and order are fixed; values and labels remain editable. Milestone labels occupy separate cells in a reserved footer row, with leader lines to their true values on the track, so nearby values keep readable labels. `pinned_comment.pin_id` defaults to `highlight`, must be nonblank, and is fixed. The graphic displays exactly one viewer message.

Prose fits measured boxes and may truncate; amounts, counts, membership duration, and goal readouts must fit completely. Invalid setup is rejected before attaching nodes; invalid patches leave the current state unchanged. Options and record tables are copied, so later caller mutation cannot bypass fixed identity, callbacks, dimensions, or fonts.
