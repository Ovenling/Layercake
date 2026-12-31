# Communication components

`call_screen` creates a native, editable depiction of authored call states for motion graphics. Use `scene.add:call_screen { ... }`, `Layercake.components.call_screen(parent, options)`, or the normal themed constructor namespace.

It accepts `{}` and returns `{root, parts, layout, add, set_state}`. Every native node and avatar callback is retained from setup. Reactive options and atomic `set_state` update existing properties; arbitrary seeking reconstructs the authored state. Root `x`, `y`, and `opacity` are dynamic; opacity is in [0,1]. Invalid construction allocates no component, and invalid patches preserve the prior state and native handles.

The default dimensions are 360 × 480, with minimum 240 × 260 and maximum 4096 on either axis. Dimensions, `font_size` (integer 8–128, default 16), `font_family`, `font_weight` (integer 1–1000, default 500), and the avatar callback are fixed after setup. Caller-table mutation cannot change these constraints. Text must be valid UTF-8, at most 65536 bytes. Descriptive text is measured and fitted at integer pixel sizes; timers and control labels reject truncation.

Common dynamic colors are `color`, `muted_color`, `accent`, `surface_color`, `secondary_color`, and `border_color`, defaulting to the component theme.

`name` defaults to “Alex Morgan”. Optional `initials` replaces initials from the first Unicode code point of the first two name words. A fixed `avatar(group, width, height)` callback supplies native artwork in a clipped slot. Its bound `add`, `add.charts`, and `add.diagrams` constructors support nested components.

`state` accepts `incoming`, `connecting`, `active`, or `ended`, default `incoming`. It selects the status and primary control. The native ringing outline pulses from the current authored time.

`elapsed` is finite authored seconds from 0 to 359999, default 0. It is floored before display. Active and ended calls display `MM:SS`, switching to `HH:MM:SS` at one hour. Incoming and connecting calls display `00:00`. `muted` and `speaker` are booleans, default false; both update labeled native controls.

Parts: `background`, `ring`, `avatar_background`, `avatar_content.{root,content}`, `initials`, `name`, `status`, `timer`, `mute_label`, `speaker_label`, `action_label`, and `mute`, `speaker`, `action` controls with `{background,icon,path,slash}`.

```lua
scene.add:call_screen {
  state='active', name='Nina Park', speaker=true,
  elapsed=Layercake.state.derived(function(ctx) return 60 + ctx.time end),
}
```
