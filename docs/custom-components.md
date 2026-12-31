# Custom layout components

Define a reusable layout with `Layercake.component { defaults = ..., build = ... }`.
Its constructor creates a deferred definition. `build(props)` runs once when an
instance attaches, inside its parent's scene or sequence clock, and must return
a fresh definition from `Layercake.add` or another custom component.

```lua
---@class CardProps: Layercake.ComponentProps
---@field title? string
---@field width? number

local Card = Layercake.component {
  defaults = { title = 'Untitled', width = 480 },

  ---@param props CardProps
  build = function(props)
    return Layercake.add:group {
      width = props.width, height = 180,
      children = {
        Layercake.add:rectangle {
          width = props.width, height = 180,
          radius = 16, fill = '#202e40',
        },
        Layercake.add:text {
          ref = 'title', x = 24, y = 24,
          text = props.title, font_size = 32, color = '#ffffff',
        },
      },
    }
  end,
}
```

Attach an instance with one table. The first positional entry is the component;
all remaining fields are named props or placement options:

```lua
local card = scene.add:component {
  Card, title = 'Welcome', x = 80, y = 120,
}
card.children.title:set { text = 'Updated' }
card:set { opacity = 0.7 }
```

The returned handle is the layout's existing root handle, with its node methods,
named `children` refs and, for built-in component roots, `root`, `parts` and
component-specific methods. Custom props such as `title` stay outside the
serialized scene. Changes through `:set` affect the root's native properties;
they do not rerun the builder or change the component's input props.

Defaults and supplied plain tables are copied per instance. Reactive values and
other objects with metatables retain their identity, so a shared state value can
intentionally drive multiple components. Each definition attaches once; create
a new definition for every instance and return fresh definitions from `build`.

## Nested layouts and modules

Call the component directly to create a definition for a `children` array:

```lua
local layout = scene.add:group {
  children = {
    Card { ref = 'left', title = 'Welcome' },
    Card { ref = 'right', title = 'Thanks!', y = 220 },
  },
}
layout.children.right.children.title:set { text = 'See you soon' }
```

Custom components can contain other custom components. A module can return `Card`
or a table of constructors; load it with ordinary `require('components')`.

`x`, `y`, `width`, `height`, `opacity`, `name`, rotation, scale, anchors,
`z_index`, `visible`, `blend_mode` and `effects` supplied on an instance override
those properties on its root. They are also available to the builder as props.
Defaults fill absent props; explicit `false` values override defaults.

An instance's `ref` belongs to the enclosing parent's ref scope. Extra `children`
append after the layout's own children, using a built-in root's content area
when available. Built-in root `slots` use the same existing slot rules. These
metadata fields are handled by the constructor rather than passed as props.
Custom layout instances use the 2D `add` namespace; 3D constructors remain in
`add.three_d` and may be placed inside a component's 3D viewport.

## Editor annotations

Use the [Layercake LuaLS addon](../addons/luals/layercake/README.md). An annotated
`build` parameter supplies the prop contract. Props declared with `?` are optional
at call sites; declare required fields without `?`. Match optional annotations
to your defaults or handle absence in the builder.

The addon provides prop completion and wrong-type diagnostics for the one-table
call, the root's handle type and literal named refs. Modules preserve the typed
constructor when imported. Simple unannotated defaults supply basic optional
field types; use explicit annotations for enums, callbacks and structured data.
It does not execute builders to determine types or validate props at runtime.

As with nested children, ref inference is conservative: literal refs, stable
local aliases and a directly returned layout are supported. Computed layouts
and conditional return branches need ordinary explicit annotations when their
structure cannot be determined statically.
