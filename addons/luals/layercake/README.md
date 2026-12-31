# Layercake LuaLS addon

Provides constructor and option completion across `add`, `add.three_d`,
`add.charts`, `add.diagrams`, `add.math`, and `Layercake.components`.
The declarations also cover edits, reactive values, native nodes, and the
effect, background, graphics, and transition catalogs.
The parser plugin infers names declared by `ref` in ordered `children` arrays,
including nested containers and component slots. It supports the global
`Layercake`, local aliases, and themed factories.

## Zed setup

Install Zed's Lua extension. Copy this entire directory into your composition
project as `.layercake/luals`, then put this `.luarc.json` in the project root:

```json
{
  "runtime.version": "Lua 5.4",
  "completion.maxSuggestCount": 512,
  "workspace.library": [".layercake/luals/library"],
  "runtime.plugin": ".layercake/luals/plugin.lua"
}
```

Keep the plugin and its two helper modules together. Accept LuaLS's plugin trust
prompt if it appears. Restart the Lua language server after changing the plugin
configuration if the editor does not reload it automatically. The Layercake
repository already contains this configuration with repository-relative paths.

The completion limit covers the full `Layercake.fx` catalog when you type the
dot. LuaLS's default limit is 100 fields; with that default, larger catalogs
require additional letters before some entries appear.

The same standard LuaLS settings work in other editors. No Zed-specific extension
is needed beyond Lua support. LuaLS 3.19.1 is the tested version. See the official
[Zed Lua guide](https://zed.dev/docs/languages/lua) and
[LuaLS plugin guide](https://luals.github.io/wiki/plugins/).

```lua
local add = Layercake.add
local three_d = add.three_d

return Layercake.composition {
  setup = function(scene)
    local world = scene.add.three_d:scene {
      children = {
        three_d:camera {ref = 'camera', position = {0, 0, 600}},
        three_d:mesh {ref = 'cube', geometry = 'box'},
      },
    }
    world.children.camera:set {position = {0, 100, 600}}
    -- Completion at world.children. offers camera and cube.
  end,
}
```

## Custom component props

`Layercake.component` creates a reusable layout constructor. Declare its props
with a LuaCATS class derived from `Layercake.ComponentProps`, then annotate the
`build` parameter. See [the complete API example](../../../docs/custom-components.md).

```lua
local card = scene.add:component { Card, title = 'Welcome', x = 80 }
card.children.title:set { text = 'Updated' }
```

The first table entry determines prop completion and type checking for the
remaining fields. The constructor carries its root's type and named refs,
including when returned from a local module. Literal defaults provide basic
optional prop types without annotations; use annotations for enums, callbacks,
required fields and structured data. The addon never executes the builder.

Callable definitions such as `Card {ref='card', title='Welcome'}` also work in
ordered children. Prop classes immediately before a component declaration are
kept separate from the constructor's own type through virtual annotations.

## Behavior and limits

Keyboard press records support concise positional keys with timing fields:

```lua
scene.add:keyboard_visualizer {
  presses = {
    {at = .2, duration = .8, "Control"},
    {at = .4, "C"},
    {at = 1.2, "backslash"},
    {at = 1.8, "Control", "plus"},
  },
}
```

The addon completes key names inside those strings and validates key names and
timing types. A standalone press table can be annotated with
`---@type Layercake.KeyboardPress`, or a list with
`---@type Layercake.KeyboardPress[]`. This also works with `<const>` locals.
Punctuation uses word names such as `backslash`, `apostrophe`, and `semicolon`.
`plus` aliases the main `equals` key; `NumpadPlus` is the separate numpad key.
Completion inserts these words directly, without escaped punctuation strings.
Only LuaLS's virtual source receives explicit numeric indices; source files and
completion replacement positions remain unchanged.
Press records mixing literal keys with variables, calls, or varargs keep ordinary
type checking; the addon leaves their positional entries intact to preserve Lua's
indexing and multi-return behavior, so positional enum suggestions are not added
to those records.

The plugin uses LuaLS's parser and lexical bindings. It never runs composition
code and never writes changes to the source file. Virtual type helpers isolate
the resulting mounted ref map from the ordered definition array; source mapping
keeps diagnostics and edits at their original positions.

Literal ref names and stable local aliases are inferred. A direct attachment
with a literal `ref` supplies that name to later `children` lookups in the same
block. Computed ref names,
lists built by loops or function calls, and reassigned aliases fall back to
ordinary API types. Numeric child indexing remains available. Duplicate refs,
reused definitions, and invalid parent types are checked by the runtime.
Built-in components have named option records. Open-ended data and component
parts with runtime-generated names retain flexible types. Custom component
props use their declared contract.

## Packaging and maintenance

`cmake --install <build> --component lua-editor` installs this directory under
`<prefix>/share/layercake/luals`. Use those installed paths in `.luarc.json`, or
copy the directory into the composition project for portable relative paths.

From a source checkout:

```sh
python3 addons/luals/generate.py
python3 addons/luals/generate.py --check
python3 tests/luals/test_addon.py --server /path/to/lua-language-server
python3 tests/luals/test_custom_components.py --server /path/to/lua-language-server
python3 tests/luals/test_keyboard_api.py --server /path/to/lua-language-server
```

The generator reads the embedded constructor registry and verifies that each
generated signature refers to a declared type. Generated files ship in the
addon. Python and LuaLS are development test tools, not runtime dependencies.
Set CMake's `LAYERCAKE_LUALS_EXECUTABLE` to include the LuaLS integration suite
in CTest.
