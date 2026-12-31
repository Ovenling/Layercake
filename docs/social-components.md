# Social components

These four builders create native, editable social-media visuals for motion graphics. Their content is authored locally: no accounts, network calls, posting or reactions are performed. Existing `social_post` behavior is unchanged.

Use `scene.add:<name> { ... }` or `Layercake.components.<name>(parent, options)`. All accept `{}` and return `root`, `parts`, `layout`, bound `add` constructors and atomic `set_state`. Native nodes and callback content are created once, then retained across updates and arbitrary seeks.

| Builder | Default size | Minimum size |
| --- | --- | --- |
| `social_profile` | 560 × 420 | 280 × 280 |
| `story_sequence` | 420 × 560 | 240 × 240 |
| `comment_thread` | 560 × 440 | 300 × 240 |
| `reaction_burst` | 560 × 360 | 180 × 180 |

Dimensions cannot exceed 4096. Comment typography, nesting, and content impose additional fit requirements described below. `x`, `y`, and `opacity` support reactive values and atomic state patches; opacity is in [0,1]. Width, height, `font_size` (integer 8–128, default 16), `font_family`, and `font_weight` (integer 1–1000, default 500) are fixed after setup. Text is valid UTF-8 up to 65536 bytes and is measured to an integer font size before native allocation. Descriptive text may use an ellipsis; exact numeric readouts reject states that cannot fit without truncation.

Common dynamic colors are `color`, `muted_color`, `accent`, `surface_color`, `secondary_color`, and `border_color`, defaulting to the component theme. Arrays must be dense. Record IDs are unique nonempty strings; initial IDs, order, counts, parent relationships and callbacks stay fixed. Array patches replace the full array, so preserve each record's fixed fields when changing its other values. Caller-table mutations cannot alter the saved topology. Invalid construction allocates no component, and invalid patches preserve previous state and handles.

## `social_profile`

Identity strings are `name` (default “Alex Morgan”), `handle` (“@alexmorgan”), and `bio` (a short introductory sentence). Optional `initials` overrides initials from the first two name words. Fixed `cover(group, width, height)` and `avatar(group, width, height)` callbacks supply clipped native artwork; their bound `add`, `add.charts`, and `add.diagrams` constructors support nested components. Native cover artwork and initials are supplied by default.

`follow_state` accepts `not_following` (default), `following`, or `requested`, updating the authored button label and color. `stats` contains 0–4 fixed-ID `{id, label, value}` records. Values are exact integers in [0, 10¹²], displayed with grouping separators. Defaults are `followers=1200`, `following=86`, and `posts=42`. `reveal` in [0,1], default 1, reveals the statistic columns in order.

Parts: `background`, `cover_mask`, `cover_content.{root,content}`, `avatar_background`, `avatar_fill`, `avatar_content.{root,content}`, `initials`, `name`, `handle`, `bio`, `follow_button`, `follow_label`, and `stats[id].{root,value,label}`. The cover's public Clip slot sits inside a native mask matching the rounded card corners. Default artwork also exposes `cover_background` and `cover_accent`.

```lua
local profile = scene.add:social_profile {
  name='Studio North', handle='@studionorth',
  stats={{id='followers', label='Followers', value=12400}},
}
profile:set_state {follow_state='following'}
```

## `story_sequence`

`stories` contains 1–8 `{id, duration, caption, color, content}` records. Each duration is finite in [0.001, 86400] seconds, default 2. Captions, colors and durations may change; IDs, ordering and `content(group, width, height)` callbacks are fixed. All story callbacks run once at setup, including currently hidden stories. Default panels have distinct colors, numbers and geometry. The default three durations are 2, 2 and 3 seconds.

`time` is authored seconds, defaulting to the current composition time. It must be finite within ±10⁹; negative values display the start. With `loop=false` (default), time after the total duration holds the final panel with all segments full. `loop=true` wraps nonnegative time modulo the total duration. Every internal exact boundary selects the following story with its segment empty; previous segments are full. At an exact loop boundary, the first story starts again.

Boundary comparisons account for floating-point rounding in decimal duration sums and loop remainders. The tolerance is four machine-epsilon units at the authored time scale, capped at 0.1% of the shortest story duration. Small offsets such as `4.3 ± 0.000001` remain distinct, and large timestamps cannot consume an entire short story.

`author` defaults to “Alex Morgan”, `handle` to “@alexmorgan”, and `initials` is optional. Native child animations inside content callbacks use the composition's authored time. Selecting a different story does not automatically retime its children to a local zero.

Parts: `author`, `handle`, `initials`, `caption`, `stories[id].{root,content}`, and `segments[id].{track,fill}`. A story root is a clipped native slot. Default artwork also provides `background`, `band`, and `number` inside its story record.

```lua
scene.add:story_sequence {
  author='Studio North', time=Layercake.state.time(),
  stories={
    {id='idea', duration=2, caption='Start with a useful idea.'},
    {id='draft', duration=3, caption='Give the thought a little shape.'},
  },
}
```

## `comment_thread`

`comments` contains 0–8 fixed-ID records. Each accepts `parent` (an existing comment ID or `''`/nil for a root), `author`, `initials`, `text`, `reactions` (integer [0,10¹²]), `liked` (boolean), and an optional fixed `avatar(group, width, height)` callback. Parent relationships must be acyclic and cannot change after setup. Root depth is zero; at most three nested reply levels are allowed. Input order determines sibling order, while a parent always renders before its descendants.

Rows use measured author, body, and reaction-footer heights with ten pixels between comments. The first row starts at y=64; the final row must end at least twelve pixels above the card bottom. The complete layout is measured before allocation, and construction or patches that cannot fit reject with a comment-height error. A body uses at most two lines at the authored type size, then an ellipsis; it does not shrink to make crowded rows fit. `title` defaults to “Conversation”. `selected` is a comment ID or `''` (default, no selection). `reveal` in [0,1], default 1, reveals comments in their displayed order. Empty arrays show a retained empty-state label.

A fixed avatar and author identify each comment. The body follows the author with four pixels of separation; a grouped heart and exact count follow the body with six pixels of separation. Count labels sit six pixels after the fourteen-pixel heart and share its vertical center. Author, body, and footer typography use 90%, 85%, and 70% of `font_size`, rounded down with an eight-pixel minimum. Body columns need at least 96 pixels or eight times the body font size, whichever is larger; deeply nested or oversized typography that cannot fit rejects before allocation.

Each reply is indented 32 pixels. Its guide starts at the actual parent avatar bottom, follows the parent avatar center, and ends beside the reply avatar center, including when siblings are separated by other descendants. Dynamic text changes recompute row heights and every dependent guide atomically. `selected` applies an accent outline and secondary surface to the complete comment row.

Parts: `background`, `title`, `count`, `empty`, and `comments[id].{root,background,avatar_background,avatar_content,initials,author,text,reactions,heart}`. Replies additionally expose their native `guide` path. `avatar_content` contains a clipped `root` and a `content` group.

## `reaction_burst`

`count` is fixed at setup, integer 1–64, default 18. `size` is fixed in pixels, 8–80, and cannot exceed a quarter of the shorter canvas dimension; its default is the smaller of 32 pixels or one tenth of that dimension. `seed` is a fixed integer in [0,2147483646], default 7. Fixed `icons` is a dense array of 1–6 names selected from `heart`, `star`, `like`, and `smile`; defaults are the first three. Every icon is a native path.

Dynamic `colors` is a dense array of 1–8 native colors. `spread` is in [0,1], default 1. Explicit `progress` in [0,1] selects the burst directly. Otherwise progress is clamped from `time / duration`, with `time` defaulting to composition time and `duration` defaulting to 2.4 seconds (range [0.001,86400]). Time must be finite within ±10⁹.

Each retained reaction's trajectory, spin, scale and opacity is a pure function of the seed, pool index and current progress. The first reaction reaches its ballistic midpoint at progress 0.5; later reactions have a bounded stagger. A size-aware inset keeps the path and its stroke inside the canvas at every rotation. Reactions are exactly invisible at progress 0 and 1. No history-based random generator or particle spawning is used. For repetition, author a modulo time expression.

Parts: `emitter` and fixed `reactions[index].{root,art,shape,kind}`.

```lua
scene.add:reaction_burst {
  count=24, seed=2026, icons={'heart','star','smile'},
  time=Layercake.state.derived(function(ctx) return ctx.time % 2.8 end),
  duration=2.8,
}
```
