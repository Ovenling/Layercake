# Scrolling motion components

`credits_roll`, `ticker_strip`, and `document_pages` are native retained components, available through `Layercake.components`, themed factories, and `scene.add`. Each returns `root`, editable `parts`, and `set_state(patch)`. They sample absolute sequence time; backward and repeated seeks produce the same result. No nodes are added during playback.

```lua
local C = Layercake.components.with_theme {accent='#83dfbf'}
local ticker = C.ticker_strip(scene, {
  width=640, items={{id='news',icon='sparkles',text='A new idea in motion'}},
})
```

All accept `x`, `y`, `name`, `opacity`, positive `width`/`height`, and `time` (seconds, defaults to sequence-local time) and `time_offset` (0). Bind placement/opacity on `root`; use `set_state` or reactive values for the component-specific options below. Width, height, font family, font size, font weight, and allocated record topology are fixed after construction. Content strings and colors can contain reactive values. A failed `set_state` restores the previous source configuration. Arrays must be dense, and records require unique nonempty string IDs. Records cannot be added, removed, reordered, or renamed through state updates; declare all records initially. String colors support the same syntax as other components.

## Ticker strip

Text and optional Lucide icons repeat along a measured horizontal period inside a clipping viewport. Even a single short item repeats enough times to fill the width. Long items retain their full measured width and scroll into view.

| Option | Default | Meaning |
| --- | --- | --- |
| `width`, `height` | 640, 56 | Fixed viewport dimensions |
| `items` | One `news` item: “Your headline here”, `sparkles` icon | 1–64 records `{id,text,icon?,color?}`; fixed IDs/order/icons |
| `font_size`, `font_family`, `font_weight` | 22, theme font, 500 | Fixed text style |
| `speed` | 80 | Nonnegative pixels per second |
| `direction` | `left` | `left` or `right` |
| `offset` | 0 | Pixel offset added before repetition; reactive |
| `gap` | 40 | Nonnegative gap after every item, including the seam |
| `icon_size`, `icon_gap` | font size, 10 | Positive icon size and nonnegative space before text |
| `color`, `background_color` | theme foreground, theme surface | Reactive colors; item color overrides text color |
| `max_copies` | 32 | Fixed allocation, 2–128 copies; copies × items must not exceed 2048 |

Each text is measured with the selected native font; a two-pixel allowance avoids clipping edge ink. Newlines are rejected because a ticker is a single line. Repetition requires `ceil(width / period) + 2` allocated copies. If text or gaps become too small for the declared `max_copies`, validation rejects the update instead of leaving an empty region. Increase `max_copies` or the gap for unusually wide viewports or tiny content. Icons are fixed Lucide symbols and use the theme accent. Visible text is centered using native shaped glyph ink bounds, with explicit top alignment and line height. Capitals and text with ascenders/descenders share the same visual center across font families; each item keeps its editable Text node.

`parts.background`, `parts.clip`, and `parts.copies[i]` are retained nodes. Each copy has `root` and `items[id] = {root,text,icon?}`. The copy root's width is the measured repetition period. Offscreen spare copies have zero opacity. `text` exposes the complete text and measured width.

## Credits roll

```lua
local credits = scene.add:credits_roll {
  width=640,height=360,start_time=.25,duration=6.5,columns=2,
  sections={{id='team',title='CREATIVE TEAM',entries={
    {id='design',role='Design',names={'Ada Rivera','Noor Ellis'}},
  }}},
}
```

| Option | Default | Meaning |
| --- | --- | --- |
| `width`, `height` | 640, 360 | Fixed clipping viewport |
| `sections` | Created-by and thank-you sections | Up to 64 `{id,title?,logo?,entries}` records |
| `entries` | `{} ` | Up to 128 `{id,role?,names?,logo?,color?}` records per section |
| `names` | `{}` | Up to 64 strings per entry; fixed count |
| `font_size`, `font_family`, `font_weight` | 22, theme font, 500 | Fixed role/name style |
| `title_size` | font size + 7 | Fixed heading size; heading weight is 700 |
| `columns` | 1 | Fixed 1–8 name columns; names fill each row from left to right |
| `padding` | 24 | Horizontal padding; twice this must be smaller than width |
| `role_width` | 32% of inner width | Left role column width; entries without a role use the full width for names |
| `column_gap` | 18 | Gap between role/name and name columns |
| `section_spacing`, `entry_spacing`, `title_spacing` | 40, 14, 20 | Nonnegative vertical gaps |
| `start_time` | 0 | Start in sequence-local seconds, after `time_offset` |
| `duration` | unset | Positive total scrolling time; takes precedence over speed |
| `speed` | 44 | Nonnegative pixels per second when duration is unset |
| `progress` | automatic | Explicit 0–1 progress overrides automatic timing |
| `color`, `role_color`, `background_color` | theme foreground, theme muted, transparent | Reactive colors; entry color overrides name color |

At progress zero all content is below the viewport. At progress one all content has cleared above it. Duration is measured between these two endpoints; the scroll distance includes both viewport height and measured content height. Titles, roles, and names wrap using native font measurements. The entire credits retain up to 1024 names plus role records.

A logo is a source string or `{src,width=80,height=48,fit='contain'}`. `fit` may also be `cover`. Section logos appear below the section title; entry logos appear below the role/name row. Source, dimensions, and fit are fixed. Local sources use normal composition-relative image resolution. Remote logos must be declared composition assets. Logos retain their declared image node dimensions; `contain` preserves the source image's aspect ratio inside them.

`parts.background`, `parts.clip`, and `parts.content` expose the frame and scrolling group. `parts.sections[id]` contains `{root,title,logo?,entries}`; each `entries[id]` contains `{root,role,names,logo?}`. Text, rows, sections, and images can be edited through these parts. Component bindings own the properties they update, including layout, content, and colors.

## Document pages

Pages contain real wrapped headings and paragraphs. Text is never shortened to fit the viewport; overflow remains available through scrolling. The selected page is clipped to its reading area. Highlights mark complete blocks by ID.

| Option | Default | Meaning |
| --- | --- | --- |
| `width`, `height` | 480, 360 | Fixed document card dimensions |
| `pages` | One heading and explanatory paragraph | 1–64 `{id,blocks,paper_color?}` records |
| `blocks` | `{}` | Up to 128 `{id,kind?,text,color?}` records per page, 512 blocks total |
| `kind` | `paragraph` | `paragraph` or `heading`; fixed after construction |
| `font_size`, `font_family`, `font_weight` | 18, theme font, 500 | Fixed paragraph style |
| `heading_size` | floor(font size × 1.5) | Fixed heading size; weight 700 |
| `padding` | 28 | Nonnegative reading-area padding |
| `footer_height` | 26 | Space for page count; 0 hides it |
| `block_spacing` | 18 | Nonnegative space after each block |
| `line_height` | font size × 1.5 | Positive paragraph line spacing; headings use heading size × 1.3 |
| `page` | 1 | Reactive 1-based integer or declared page ID |
| `page_duration` | unset | Positive seconds per page for automatic selection when `page` is unset; holds the last page |
| `page_transition` | `instant` | Fixed mode: `instant` or optional `flip` |
| `flip_duration` | .6 | Positive turn duration in seconds, at most 10 |
| `flip_easing` | `ease_in_out` | Smooth lift/settle for timed turns; `linear` disables it. Explicit `flip.progress` stays direct. |
| `paper_color` | background color, or theme surface | Paper material color in flip mode; a page record may override it with its own `paper_color` |
| `flip_shadow` | .35 | Contact/self shadow strength, 0–1 |
| `flip_thickness` | .002 | Paper edge thickness as a fraction of reading-area height, 0–.02 |
| `flip_translucency` | .025 | Outgoing printing visible faintly through the back, 0–1 |
| `flip_corner` | `bottom_right` | Forward-turn corner: `top_left`, `top_right`, `bottom_left`, or `bottom_right`; backward turns mirror it horizontally |
| `curl_radius` | .12 | Native paired page-curl radius, .01–.5 |
| `flip` | unset | Explicit `{from,to,start=0,duration=flip_duration,progress?}` turn; page indices or IDs, optional progress 0–1 |
| `scroll` / `progress` | unset | Reactive 0–1 fraction of the page's overflow; `scroll` takes precedence |
| `scroll_y` | unset | Nonnegative pixel scroll; overrides normalized progress |
| `scroll_speed` | 0 | Nonnegative automatic pixel speed when explicit scroll is unset |
| `highlight` | unset | One block ID or dense array of block IDs; IDs are globally unique across pages |
| `highlight_color` | theme accent | Reactive highlight fill, rendered at 20% opacity |
| `color`, `background_color` | theme foreground, theme surface | Reactive colors; block color overrides text color |
| `radius` | theme radius | Fixed card corner radius |

Padding and footer must leave a positive reading area. Scroll is clamped to the selected page's actual overflow. With automatic page duration, automatic scrolling starts from zero on each page. Explicit normalized scroll applies independently to every retained page, so selecting a new page samples its current scroll immediately. Unknown page/highlight IDs and malformed arrays are rejected.

In the default `instant` mode, page selection switches immediately. Set `page_transition='flip'` at construction to turn the outgoing page over the incoming page. The reading area contains real retained text and a paper fill. A document-only material in the native paired `page_curl` renderer curls complete page captures: the backside inherits the outgoing page’s paper color, faint printing follows cylindrical arc length, and directional lighting, a thin rim, and contact/soft shadows give the bend depth. Curl radius grows during the lift and settles near the end. Generic page-curl transitions keep their existing appearance unless they explicitly enable the paper material. The turn is isolated from the surrounding composition. Its exact first frame shows the outgoing page, and its exact last frame shows the incoming page without a curl effect. Backward turns mirror the chosen corner. Timed turns ease into and out of the lift; explicit `flip.progress` remains a direct physical progress value. The outgoing sheet holds its last reading position while the incoming page can start at the top. That position comes from a deterministic timeline sample, never from remembered playback. The footer changes page number halfway through a turn.

With `page_duration`, a turn starts exactly at each automatic page boundary. For a scheduled or derived `page`, the component resolves recent source timeline samples at the composition frame interval (capped at 240 samples per second) and refines the most recent observed boundary. It never remembers the last rendered page, so reverse and repeated seeks produce the same curl. A new page change interrupts an unfinished turn and uses the previous selected page as its outgoing page. Changes that begin and end entirely between frame samples may be missed; use an explicit authored `flip` for subframe events or precise independent turn control.

A constant `set_state {page=...}` has no authored history and switches immediately. To animate it, provide `flip={from='page1',to='page2',start=2,duration=.6}` or drive `flip.progress` with a reactive 0–1 value. An explicit turn overrides `page`, displaying `from` before its start and `to` after its end. It requires `page_transition='flip'`.

`parts.background`, `parts.clip`, and `parts.page_number` expose the card and footer. `parts.pages[id]` contains `{root,content,blocks}`. `root` is the page's clipping viewport; `content` carries its vertical scroll. Each `blocks[id]` contains `{root,text,highlight}`. In instant mode only the selected page root is opaque. In flip mode both participating page roots are opaque during a turn; `parts.surface` isolates the reading area, `parts.pages[id].capture` owns the native effect/blend mode, and `parts.pages[id].paper` is the retained paper fill. The existing page root/content/block/text/highlight parts remain editable. Native text measurement produces explicit wrapped lines, while the text node retains matching font, weight, and line-height properties.

The internal paired effect enables `paper=true` and passes `paper-color`, `paper-shadow`, `paper-thickness`, and `paper-translucency`; the native parser also accepts underscored aliases for these material fields. These controls are opt-in at the renderer level.

Paper colors may include alpha. The captured sheet already includes the paper fill's opacity, so the curled backside uses the lower of captured opacity and `paper_color` alpha; it does not multiply them again. Lower coverage at captured edges remains lower. Printing visible through the back is limited to that same opacity, even when the original ink is opaque; `flip_translucency` changes its color contribution without making the sheet more opaque. Alpha zero makes the backside transparent, while alpha one preserves the captured sheet's opacity. Exact turn endpoints still show the original outgoing/incoming page, including its independently authored ink.
