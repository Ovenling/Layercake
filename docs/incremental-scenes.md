# Incremental Lua scenes

`Layercake.composition {incremental = true, setup = ...}` lets the Rust scene
collector reuse records for unchanged Lua branches. Setters publish only
changed properties. The option defaults to false. Both modes use the same
retained Rust graph, layout and draw preparation for Preview and export.

```lua
return Layercake.composition {
  incremental = true,
  setup = function(scene)
    local label = scene:text {text = "Hello", width = 240, height = 60}
    return function(ctx) label:set {x = ctx.frame} end
  end,
}
```

Update handles through `:set`, `:unset`, `:show`, and the existing helpers. Do not
write directly to `props`, `children`, or node type in an incremental composition.
Table-valued setter inputs are detached copies: changing a caller's table later
does not change a managed property. Call the setter again to publish a new value.
Reactive bindings continue to resolve at the requested frame. Frame functions
should derive values from that frame to support seeking.

A managed root may be returned inside an ordinary raw scene tree. Surrounding raw
nodes still use snapshot comparison. Branch attachment, hiding, movement, and
replacement rebuild the native structure. Mutable userdata and automatic-layout
snapshots use snapshot conversion. Scoped motion blur also retains full snapshot
conversion. A failed evaluation leaves journaled mutations pending for the next
successful frame.
If acknowledgement itself fails, the next successful frame rebuilds from current
Lua properties, including updates whose journal entries were already cleared.

`--profile` reports `luaNodesConverted`, `luaPropertiesConverted`, and
`luaRetainedNodesReused`. `LAYERCAKE_DISABLE_LUA_INCREMENTAL=1` forces snapshot
transport for comparisons while keeping the same setter semantics.

Snapshot transport checks each node's property object for equality first.
When it differs, Layercake walks both sets of keys in order, sends changed
values, then resets removed properties. `luaPropertiesCompared` counts keys
visited during this walk. Equal objects contribute zero even if the initial
equality check examined their values.

The [render planner](engine.md#applying-a-frame) records the number of
`nativeNodes`, `assemblyNodesVisited`, `assemblySubtreesReused`,
`preparedRecordsBuilt` and `preparedRecordsReused`. A reused record may still
need a new transform or a paint update. Set
`LAYERCAKE_DISABLE_SCENE_PREPARATION_CACHE=1` to compare preparation without
the subtree cache or `LAYERCAKE_DISABLE_INCREMENTAL_SCENE=1` for a full walk.

## GPU rendering

Vulkan and OpenGL group consecutive draws with normal blending. Blends and
track mattes can require separate source textures. The renderer can share a
named source with several mattes within the frame. Profiles include
`gpuCompositionSources`, `gpuCompositionCaptures`, `gpuCompositionPasses`
and `gpuEffectCaptures`. Counters with no activity can be absent.

A draw can apply up to eight rectangular, rounded or elliptical clips in
local coordinates, including feather and opacity. Other masks take a separate
raster path. Text and software-rendered items use cached textures when their
local pixels are unchanged. For example, a rotation of a group can reuse a
child's shadowed border while applying the new transform. A change to the
border's shadow invalidates its texture. Fading text highlights also account
for inherited opacity when combining overlapping backgrounds.

Use `LAYERCAKE_DISABLE_GPU_DIRECT_PATH=1` to compare the coverage of a path
with its software-rasterized version. See [GPU paths](gpu-path-geometry.md).

When multiple ShaderToy nodes reference one source file, Layercake can share
the file contents during a single evaluation. The next evaluation reads the
file again, including when seeking back to the same frame.
