# Token input and list gestures

These three [components](components.md) animate an invitation, a play queue
and an inbox. They use local sequence time and the active component theme.
Set `at` and `duration` in seconds, or drive `progress` directly from 0 to 1
to pause, scrub or reverse a gesture. Set `show_cursor=false` to hide the
pointer while keeping the gesture.

Each component accepts a fixed `items` array. An entry can be a nonempty
string or a record with `label`, optional `detail`, optional `meta` and
optional `color`. The color sets the avatar or record sleeve. Indices
start at 1 in the original array. Use `set_state` to update the title,
accent, timing or gesture settings.

## 02 Token input

```lua
local invite = scene.add:token_input {
  title = "Share the draft",
  items = {
    {label="Ari Bell", detail="ari@studio.test"},
    {label="Sam Park", detail="sam@studio.test"},
    {label="Sara Kim", detail="sara@studio.test"},
  },
  selected = {1}, query = "Sa", pick = 3, remove = 1,
}
```

`token_input` accepts 2–8 contacts. Its fixed `selected` array holds up to
two distinct starting tokens and defaults to `{1}`. Leave at least one
contact unselected. Set `pick` to the contact to add. Its default is the
first unselected contact.

The query types one character at a time. Suggestions match the typed
substring in the label or detail and show up to three contacts. An explicit
`query` must match the picked contact and contain 1–32 characters. By default
it uses the first three characters of the contact's label.

Selecting a suggestion inserts a chip. The pointer then closes the chip
specified by `remove`, which defaults to the first starting token. Set
`remove=0` to keep all chips. Use `parts.field`, `parts.query`,
`parts.suggestions`, `parts.chip_1` and `parts.remove_1` to address the
individual elements. The design size is 740 × 436.

## 03 Reorderable list

```lua
local queue = scene.add:reorderable_list {
  items = {
    {label="Rosewood", detail="Low Sun", meta="3:24"},
    {label="Arrival", detail="North End", meta="4:15"},
    {label="First Light", detail="Vireo", meta="2:55"},
  },
  from_index = 3, to_index = 1, duration = 3,
}
queue:set_state {progress=.5}
```

`reorderable_list` displays 2–5 tracks. Use `detail` for the artist and
`meta` for the duration. The row at `from_index` lifts, other rows yield
as it crosses their centers, and it settles into the final slot `to_index`.
The default move takes the fourth track, or the last on shorter lists,
to the first slot.

The stable handles `parts.row_1` and `parts.grip_1` refer to the original
item even after it moves. `parts.dragged` is the lifted copy and
`parts.insertion` marks the destination. The design size is 696 × 460.

## 04 Swipe actions

```lua
local inbox = scene.add:swipe_actions {
  title = "Priority", row = 3, action = "pin", undo = false,
}
```

`swipe_actions` displays 2–4 messages. Use `label` for the sender,
`detail` for the subject and `meta` for the timestamp. The default gesture
swipes the second `row` left, chooses `"archive"` and taps Undo.
`"delete"` also closes the gap. `"pin"` moves the message to the top and
adds a pin. Use `undo=false` to hold the resulting state.

The design size is 730 × 478. Use `parts.message_1`, `parts.tray`,
`parts.archive`, `parts.pin`, `parts.delete`, `parts.toast` and `parts.undo`
for additional animation.
