# Social discovery components

Five native builders live in ordinary `scene.add`. All return `root`, editable
`parts`, a bound `add` namespace, and `set_state`. Values can use Layercake state
bindings. Width, height, font options, collection IDs/order, and callbacks are
fixed after creation; other documented values can change atomically.
Collection patches replace the whole array; include unchanged fields and callbacks.

```lua
local creators = scene.add:creator_list {
  width = 640, height = 300,
  items = {
    {id='ana', name='Ana', handle='@anacreates', followers=12400,
     bio='Motion and illustration.', follow_state='not_following'},
    {id='sam', name='Sam', handle='@samdraws', followers=8200},
  },
}
creators:set_state {items={
  {id='ana', name='Ana', handle='@anacreates', followers=12400,
   bio='Motion and illustration.', follow_state='following'},
  {id='sam', name='Sam', handle='@samdraws', followers=8200},
}}
```

All five accept `color`, `muted_color`, `accent`, `surface_color`,
`secondary_color`, and `border_color`. Typography uses measured native text;
long descriptive labels may be shortened. Exact numeric values are never
silently shortened. Invalid or unreadable layouts fail before allocation.

## Story highlights

`story_highlights` defaults to 640×230. `items` is an ordered list of zero to
eight `{id, label, initials?, seen=false, cover?}` records. `cover(group,w,h)`
runs once inside a circular mask and clipped native slot. `selected` is an ID
or an empty string; `progress` (0–1, default 1) draws the selected ring.
`reveal` (0–1, default 1) reveals the collections in order. A cover needs at
least 28 pixels; enlarge the canvas for longer collections. Empty lists show
`empty_text`, default “No highlights yet”.

Parts: `items[id].root`, `halo`, `cover`, `initials`, `ring`, `label`, and `empty`.

## Mention chip

`mention_chip` defaults to 420×100. Set `name`, `handle`, optional `initials`
or `avatar(group,w,h)`, `verified=false`, and `selected=false`. Verification
uses a native checkmark, independent of installed emoji fonts. The avatar is
circular and clipped. Parts: `background`, `avatar`, `initials`, `handle`,
`verification`, `badge`, and `check`.

## Hashtag board

`hashtag_board` defaults to 640×380. Set `title` and zero to six `items`:
`{id, tag, category, posts=0, growth=0}`. Post counts are integers from zero to
10¹²; growth is a signed percentage from −1000 to 1000, displayed with at most
two decimals. Set `selected` and `reveal`. Each row needs at least 44 pixels.
`success_color` and `error_color` override growth colors.

Parts: `background`, `title`, `empty`, and `items[id]` containing `root`,
`background`, `rank`, `tag`, `category`, `count`, `caption`, and `growth`.

## Creator list

`creator_list` defaults to 640×400. Zero to five `items` accept
`{id, name, handle, bio, followers=0, initials?, avatar?, follow_state}`.
`follow_state` is `not_following` (default), `following`, or `requested`.
Follower counts are exact integers through 10¹². `title`, `selected`, and
`reveal` are dynamic. Each row needs at least 72 pixels; a smaller canvas
does not squeeze identities into unreadable type.

Parts: `background`, `title`, `empty`, and `items[id]` containing `root`,
`background`, `avatar`, `initials`, `name`, `handle`, `bio`, `followers`,
`button`, and `follow_label`.

## Social link hub

`social_link_hub` defaults to 520×480. Set `name`, `handle`, `bio`, `initials`
or a fixed `avatar(group,w,h)` callback. Zero to six `links` accept
`{id, label, url, enabled=true}`; URLs are displayed text, not network actions.
`selected` and `reveal` control emphasis. Each link row needs at least 38 pixels.

Parts: `background`, `avatar`, `initials`, `name`, `handle`, `bio`, `empty`, and
`links[id]` containing `root`, `background`, `label`, `url`, and `arrow`.
