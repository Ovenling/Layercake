# Tabletop motion props

`playing_card_hand` is a native retained component. It works with the software
and Vulkan renderers and returns `root`, `parts`, `layout`,
`set_state`, and bound `add`. It is available through
`Layercake.components`, themed factories, and `scene.add`.

It uses the enclosing sequence's clock: `at` defaults to `0.5` seconds and
`duration` to `4` seconds. `progress` optionally overrides time with a value from
zero to one. Final poses persist, and seeking backward reconstructs the same
state. The component clips all drawing to its declared width and height.

## Playing-card hand

```lua
local hand = scene.add:playing_card_hand {
  width = 720, height = 400, at = 0, duration = 5,
  card_width = 110, card_height = 158, spread = 30, arc = 0,
  cards = {
    {id = 'ace', rank = 'A', suit = 'spades'},
    {id = 'queen', rank = 'Q', suit = 'hearts'},
    {id = 'seven', rank = '7', suit = 'clubs'},
  },
  actions = {
    {kind = 'deal', id = 'ace', at = 0, duration = 0.25},
    {kind = 'deal', id = 'queen', at = 0.3, duration = 0.25},
    {kind = 'deal', id = 'seven', at = 0.6, duration = 0.25},
    {kind = 'fan', spread = 300, arc = 60, at = 1, duration = 0.5},
    {kind = 'flip', id = 'ace', face_up = true, at = 1.6, duration = 0.4},
    {kind = 'flip', id = 'queen', face_up = true, at = 2.1, duration = 0.4},
    {kind = 'flip', id = 'seven', face_up = true, at = 2.6, duration = 0.4},
    {kind = 'reorder', order = {'seven', 'ace', 'queen'}, at = 3.2, duration = 0.6},
    {kind = 'remove', id = 'queen', at = 4, duration = 0.6},
  },
}
```

There may be zero to twelve cards. Each needs a unique string `id`; ranks are
`A`, `2` through `10`, `J`, `Q`, and `K`; suits are `hearts`, `diamonds`,
`clubs`, and `spades`. Cards initially have `dealt = false` and
`face_up = false`. Set both to `true` and use `actions = {}` for a static hand.
When `actions` is omitted, an example schedule deals, fans, flips, reverses the
order, and removes the final declared card. This default schedule scales to the
component duration.

Actions use seconds relative to the component's `at`, must be chronological,
must not overlap, and must finish within `duration`. Durations are positive.
`deal` appends an undealt card to the hand; `remove` sends a dealt card away;
`flip` toggles the face unless `face_up` is supplied. `reorder.order` must be an
exact permutation of the currently dealt IDs, listed from left/back to
right/front. `fan` animates the horizontal chord `spread` and total angular
`arc`. Card centers follow a true circle, and card angles follow its tangents,
including while the fan opens. The default fan uses a visibly curved `60°` arc.
An explicit `arc = 0` gives a straight row; a negative arc reverses the bend.
Removed cards may be dealt again in a later action.

Card geometry is orthographic: the face narrows as it rotates around its vertical
axis, while the paper edge and angle shading remain visible. The native
`z_index` controls overlap. The scene's children and card IDs remain unchanged.
Faces, backs, outlines, and shading use native rounded rectangles so rotated
silhouettes retain analytic edge coverage. Corner ranks and suits face both
ends; numeral cards use conventional pip arrangements. Court faces use a
single large central suit, sized and positioned like the ace. Matching Lucide
outlines sit above and below it: `crown` for K, `chess-queen` for Q, and crossed
`swords` for J. The lower copy rotates 180 degrees. Both use the suit's exact
ink and opacity. The rounded outlines leave a gap of at least 5% of the card
width (1.5 pixels on miniature cards) around the suit. Court faces have no inner
frame or portraits.

| Option | Meaning |
| --- | --- |
| `width`, `height` | Canvas size; defaults `640 × 360`, minimum `240 × 200`. |
| `card_width`, `card_height` | Fixed card dimensions; automatic defaults fit the canvas. |
| `spread`, `arc` | Initial horizontal chord span in pixels and total circular fan angle in degrees (`-70..70`); `arc = 0` remains straight. |
| `deck_x`, `deck_y` | Deal origin, as the card's top-left position. |
| `remove_x`, `remove_y` | Destination for leaving cards, as a top-left position. |
| `thickness` | Projected paper edge thickness; default `2`. |
| `face_color`, `back_color` | Default cream faces and indigo backs. |
| `red_color`, `black_color` | Suit and rank colors. |
| `edge_color`, `shadow_color`, `back_pattern_color` | Paper edge, shadow, and geometric back ornament. |
| `title`, `caption` | Optional visible text; use empty strings to suppress. |

Each card can override `face_color`, `back_color`, and suit/rank `color`.
`face_content = function(slot, width, height) ... end` adds native artwork to a
clipped central slot, once during construction. Standard center pips and court
symbols are hidden for a custom face; ranks and corner suits remain. The callback
receives a normal native group and may add text, paths, images, or other components. Its content
flips with the card and is visible only on the front.

`parts.cards` preserves declaration order. `parts.by_id[id]` refers to the same
card handle throughout replay, with `root`, `surface`, `front`, `back`, `face`,
`back_face`, `edge`, `shadow`, `rank`, `bottom_rank`, `corner`, `bottom_corner`,
`pips`, `court`, and `artwork` (`root` clip and `content` group).
`court` is present for J/Q/K, with a `root`, `emblem`, `bottom_emblem`, and `suit`.
All three symbols are native paths; the emblems use matching rounded strokes,
and their strokes and the suit's fill follow the card's suit/rank ink. Custom
`face_content` hides their shared `root`.
The obsolete `court.frame`, `court.top`, `court.bottom`, and empty `crown`
handles are no longer allocated.
All of these handles remain stable during replay.
`parts.title`, `caption`, and `empty` expose the labels.

## State and validation

Common position, opacity, timing, progress, text, and palette fields may be
patched with `set_state`. A failed patch leaves the prior native state intact.
Canvas/font layout and structural options are fixed: card data, actions, card
dimensions, and callbacks. Rebuild a component to replace those structures.
All supplied arrays, IDs, colors, geometry, and complete schedules are checked before native nodes
are attached, including malformed entries late in an array.
