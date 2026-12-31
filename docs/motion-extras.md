# Motion extras

Four native components with editable parts, configurable timing and colors,
and deterministic seeking in software and Vulkan.

| Family | Components | Guide |
|---|---|---|
| Play objects | `coin_flip`, `prize_wheel` | [Play objects](play-objects.md) |
| Signal objects | `radar_scope`, `git_graph` | [Signal objects](signal-objects.md) |

```lua
scene.add:coin_flip {x=80, y=100, result='heads', at=.5, duration=5}
scene.add:radar_scope {x=760, y=100, at=.5, duration=5}
```

Constructors return `root`, `parts`, `layout`, bound `add`, and `set_state(patch)`.
Use `at` and `duration` in local seconds, or `progress` in `[0,1]` for an authored
pose. They also work through `Layercake.components` and themed factories.
The family guides document fixed fields and mutable state options.

Coin faces use configurable Lucide icons, optional lettering, and custom content. The compact
Git graph reveals authored commits from bottom to top; it does not access a
repository.
