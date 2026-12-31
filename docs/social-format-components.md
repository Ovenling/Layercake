# Native post formats

These four builders are available through ordinary `scene.add` and `Layercake.components`. They create retained native nodes, expose `root`, named `parts`, a bound `add` namespace and chainable `set_state(patch)`. They require no browser, platform SDK or network assets.

```lua
local post = scene.add:short_video {
  width = 236, height = 420, creator = '@studionorth',
  likes = 1234, comments = 42, shares = 17, duration = 7,
  time = Layercake.state.derived(function(ctx) return math.min(7, ctx.time) end),
  content = function(group, width, height)
    group:rectangle { width=width, height=height, fill='#496b76' }
    group.add:number_display { width=width, height=48, value=42 }
  end,
}
post:set_state { caption='A useful detail, clearly shared.', likes=1250 }
```

Every builder accepts default options. `width`, `height`, `font_size`, `font_family`, `font_weight`, callbacks and collection identities are fixed after construction. The options table and subsequent patches are copied, including nested records. Mutating the caller's table cannot change the retained component. A failed patch preserves the entire previous state. Builders validate their complete view, including measured text, before allocating native nodes; errors thrown inside a user callback remain the callback author's responsibility.

Common dynamic options are `x`, `y`, `opacity`, `name`, `reveal` (0–1), `color`, `muted_color`, `accent`, `surface_color`, `secondary_color` and `border_color`. Their defaults come from the bound component theme. Text uses native measurement and fitting, never falls below 8 px, and truncates prose within its authored box. Exact counters, timestamps and thread numbers reject an impossible fit. Counts are nonnegative integers up to 1,000,000,000,000 and display their complete grouped value, including zero.

| Builder | Default / minimum size | Dynamic content | Fixed content and retained parts |
| --- | --- | --- | --- |
| `link_preview` | 560×300 / 300×200 | `domain`, `title`, `excerpt`, `loading` boolean, `reveal` | `thumbnail` callback; `thumbnail.root` is a clip, `thumbnail.content` its callback group. Other parts: `background`, `body`, `domain`, `title`, `excerpt`, `destination`, `loading`, `loading_label`, `loading_background`, `loading_track`, `loading_fill`. |
| `reshare_card` | 560×400 / 300×280 | `author`, `commentary`, `quoted_author`, `quoted_text`, `context`, `reveal` | `media` callback. Parts: `body`, `background`, `quote_background`, `quote_rule`, `media`, plus each text field. |
| `thread_post` | 560×400 / 320×240 | `title`, `active` post ID or empty string, `reveal`, each post's `author` and `text` | `posts` is an ordered array of 0–5 records with unique nonempty string `id`s. Length, IDs and order are fixed. Parts: `title`, `empty`, `background`, and `posts[id]` containing `root`, `background`, `marker`, `number`, `author`, `text`, and a `connector` except on the last row. |
| `short_video` | 236×420 / 180×340 | `creator`, `caption`, `likes`, `comments`, `shares`, `time`, `duration`, `reveal` | `content` callback. The portrait `media` clip uses a 9:16 frame centered within the canvas. Parts: `body`, `background`, `media`, `creator`, `caption`, exact count labels, their `_label` captions, `timestamp`, `timeline`, `timeline_track`, and opaque `top_overlay`, `bottom_overlay`, `action_overlay`. |

`link_preview.reveal` controls the summary body opacity and the remaining loading rail width; `loading` independently shows the loading label and rail. `reshare_card.reveal` fades its commentary, embedded quote and media together. A thread reveals its rows in order with `clamp(reveal * count - index + 1)`; `active` changes the numbered marker and row surface. An empty thread shows an explicit empty label.

`short_video.time` must lie between zero and `duration`; duration is a positive finite number up to 359,999 seconds. The timeline is derived directly from their ratio. Timestamps show elapsed and total seconds using `m:ss` or `h:mm:ss`. The authored time does not advance implicitly; use a derived state for playback. Its 9:16 media rectangle fits inside the canvas and is centered horizontally and vertically; the callback receives those fitted media dimensions. The minimum 180×340 canvas contains 180×320 media. `body` is positioned at the fitted rectangle, and its media, overlays and labels use coordinates within that rectangle. Caption and creator surfaces sit above the media in painter order, and the action rail stays above the caption surface. All action counts retain exact text. Canvases or exact readouts that cannot support the minimum readable layout reject before node allocation or callback invocation.

All media callbacks receive `(group, width, height)` once at creation, even when reveal starts at zero. The group has its ordinary bound `add`, `add.charts` and `add.diagrams` constructors, so arbitrary Layercake components may be nested. Each slot is a native `Clip` containing a native `Group`. Callback children preserve composition time during repeated, reverse and out-of-order seeking. No builder derives animation from previously rendered frames.

Native semantic coverage is in `tests/fixtures/lua/social_format_components.lua`.
