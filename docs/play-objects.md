# Play objects

These two components are editable native shapes and text. Their motion is an
authored, deterministic sequence: seeking backward restores the same geometry.

```lua
local coin = Layercake.components.coin_flip(scene, {
  width = 640, height = 400, result = 'tails', turns = 5,
  at = .5, duration = 5.5,
})
coin:set_state {result = 'heads', coin_color = '#dbc487'}
```

All builders work through `Layercake.components`, `scene.add`, and themed `add`
handles. Each returns `root`, `parts`, `layout`, `add`, and atomic
`set_state(patch)`. Unknown options, invalid values, and structural changes are
rejected before publishing a patch. Invalid construction creates no native nodes.

| Shared option | Default and bounds | Mutable |
|---|---|---|
| `x`, `y` | `0`; finite placement | Yes |
| `width`, `height` | Builder defaults below; maximum `4096` | No |
| `opacity` | `1`; `0..1` | Yes |
| `name` | Empty string | Yes |
| `at` | `.5` local seconds; `0..86400` | Yes |
| `duration` | `5.5` seconds; `.001..86400` | Yes |
| `progress` | Omitted; explicit `0..1` overrides the local clock | Yes |
| `font_family` | Theme font family | No |
| `font_size`, `font_weight` | Builder sizing; weight `600`. Explicit size `8..128`, weight `1..1000` | No |

Color options accept the native text color format. Text must be valid UTF-8.
The retained root clips the whole drawing to its canvas. Custom content callbacks
run once during setup, inside component-local state context. Their node groups
can contain ordinary native shapes or other components; their masks remain
attached during every seek. Callback identity cannot change through `set_state`.

## `coin_flip`

A projected metallic coin with Lucide `user-round` and `bird` faces follows a toss arc, bounces, then
settles fully face-on on the selected side. Defaults to `640×400`; minimum
`240×200`.

| Option | Default / contract | Mutable |
|---|---|---|
| `result` | `'heads'`; `'heads'` or `'tails'` | Yes |
| `turns` | `5`; integer `0..20` full turns, plus the required half turn for tails | Yes |
| `coin_size` | `min(width*.34, height*.42)`; `24..min(width*.72,height*.6)` | No |
| `thickness` | `coin_size*.055`; `.25..coin_size*.16` | No |
| `arc_height` | `height*.24`; `0..height*.70-coin_size/2-8` | Yes |
| `heads_label`, `tails_label` | `'HEADS'`, `'TAILS'`; shrink to fit, then ellipsize if necessary | Yes |
| `heads_icon`, `tails_icon` | `'user-round'`, `'bird'`; any bundled Lucide icon name, rendered as native paths | Yes |
| `heads_symbol`, `tails_symbol` | Optional centered lettering overriding the icon; empty or omitted uses the icon | Yes |
| `heads_content`, `tails_content` | Optional `function(parent, width, height)`; replace that side's icon, lettering, and label inside a circular mask | No |
| `coin_color` | `'#e8bd58'` | Yes |
| `edge_color` | `'#8d6228'` | Yes |
| `ink_color` | `'#6e4820'` | Yes |
| `shadow_color` | Theme shadow | Yes |

`parts` exposes `coin`, `surface`, `edge`, `shadow`, `shading`, and `heads`/`tails`.
Each side exposes `root`, `outer`, `rim`, `face`, `ring`, `icon`, `icon_fill`,
`symbol`, `label`, `mask`, and `content`. `icon` holds the Lucide outline and
`icon_fill` holds any explicitly filled details. Both follow `ink_color`.
Unknown icon names are rejected before construction or a state change is applied.
Set `heads_symbol='H'` and `tails_symbol='T'` to use lettering instead.
The mask's diameter is `coin_size*.68`. Custom faces preserve the
projected flip and the selected final geometry.

## `prize_wheel`

Colored, labeled segments rotate with deceleration. The selected segment's center
stops directly beneath the fixed top pointer. Defaults to `520×480`; minimum
`240×240`.

| Option | Default / contract | Mutable |
|---|---|---|
| `segments` | Eight labeled colors; dense array of `2..24` `{id, label?, color?}` records | Labels/colors only; IDs, order, and count fixed |
| `result` | `min(3, segment_count)`; one-based segment index | Yes |
| `turns` | `5`; integer `0..20`. Zero permits a partial reverse turn to the result | Yes |
| `pointer_color` | `'#f6e4bc'` | Yes |
| `rim_color` | Theme border | Yes |
| `hub_color` | `'#f6e4bc'` | Yes |
| `text_color` | `'#192738'` | Yes |

IDs must be unique nonempty strings. Omitted labels use the ID; omitted colors
cycle the default palette. Long labels fit their bounded segment label box and
may be ellipsized; the completed readout matches the visible selected label.
An empty wheel is rejected.

`parts` exposes `wheel`, `rim`, `shadow`, `hub`, `pointer`, `readout`, and
`segments[i].slice`/`.label`. `layout.segment_count` records the fixed count.
