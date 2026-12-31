# Nested children

Use the existing bound `container.add` constructors to attach a container.
`Layercake.add` has the same namespaces and produces deferred definitions for
its `children` array:

```lua
local add = Layercake.add
local card = scene.add:group {
  width = 320, height = 180,
  children = {
    add:rectangle {width = 320, height = 180, radius = 16, fill = '#202e40'},
    add:text {ref = 'title', x = 24, y = 24, text = 'Ready', font_size = 28},
    add:button {ref = 'button', x = 24, y = 90, text = 'Render'},
  },
}
card.children.title:set {text = 'Rendering'}
card.children.button:set_state {text = 'Working'}
```

Definitions attach in array order. `ref` is an optional nonempty string, unique
among siblings; it is independent of the Preview layer `name`. Nested containers
have their own ref scopes. Use bracket notation for names such as `odd-name`.
`children` must be a dense positional array. Named table entries cannot preserve
Lua declaration order, so use `ref` rather than `camera = camera {...}`.

Named native refs return node handles. Named component refs return the component
handle, including `root`, `parts`, and component methods. Numeric entries remain
the actual render-tree children, including component roots and generated chrome.
The named aliases and metadata never become rendered properties.

You can keep a definition in a local variable and call its methods after it
attaches. Native definitions can also be passed to sequence `animate`, `enter`,
and `exit`. A definition may
attach once; call its constructor again to create another instance. Methods used
before attachment report an error. Definitions delegate to their attached
handles; they do not have the same table identity as those handles.

## Content areas

For components, `children` attaches inside `parts.content` when available,
otherwise inside the root. `handle.children` exposes that same area's refs.
Existing `handle.add` remains bound to the root. Use
`handle.parts.content.add` to add more content to an inset area later.

Components with multiple content areas accept ordered arrays in `slots`:

```lua
local panes = scene.add:split_pane {
  width = 640, height = 360,
  slots = {
    left = {Layercake.add:text {ref = 'title', text = 'Source'}},
    right = {Layercake.add:text {ref = 'title', text = 'Result'}},
  },
}
panes.parts.right.children.title:set {text = 'Complete'}
```

`split_pane` offers `left` and `right`. `surface`, `app_window`, `browser_window`,
`device_frame`, and `dialog` also accept `slots.content` as an alternative to
`children`. Unknown slot names report an error. Children in annotation content
still pass through its reveal gate.

## Sequence clocks and 3D

Sequence children attach after the sequence clock is installed and before its
`setup` callback. Create sequence-local state inside that callback; state keeps
the scope where it was created, just as it does with the flat API.

```lua
local add = Layercake.add
scene.add:sequence {
  start = 1, duration = 3,
  children = {add:text {ref = 'clock', text = '0.00'}},
  setup = function(stage)
    local time = Layercake.state.derived(function(ctx) return ctx.time end)
    stage.children.clock:set {
      text = time:map(function(t) return string.format('%.2f', t) end),
    }
  end,
}
```

The static `Layercake.add.three_d` namespace offers `scene`, `group`, `mesh`,
`model`, `camera`, `light`, and `sequence`. A scene definition attaches in 2D;
the others attach inside its 3D viewport. Parent restrictions remain enforced.

See [LuaLS/Zed setup](../addons/luals/layercake/README.md) for inferred ref completion.
