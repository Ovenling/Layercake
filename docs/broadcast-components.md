# Social post

`social_post` is available through `Layercake.components`, themed factories, and `scene.add`. It returns `{root,parts,set_state}`. The native card includes author/avatar, handle, wrapped body, an optional media slot, and engagement counts. Every node is retained, and nested animations sample the normal composition timeline, including reverse seeks.

The media slot can contain any Layercake component. Use the existing `media.content` callback and the slot’s normal constructor namespaces. It runs once during setup; each nested component keeps its own editable handle and reactive state.

```lua
local value = Layercake.state.derived(function(ctx)
  return math.min(100, ctx.time * 20)
end)
local post = scene.add:social_post {
  author='Ovenling Studio', handle='@ovenling',
  body='Native components can tell the story inside this post.',
  media={id='dashboard',content=function(slot,width,height)
    slot.add:number_display {
      x=12,y=12,width=120,height=48,value=value,
    }
    slot.add.charts:bar_chart {
      x=144,y=12,width=width-156,height=height-24,
      min=0,max=100,values={{id='score',value=value}},
    }
    -- slot.add.diagrams and every other normal namespace are available too.
  end},
}
```

`post.parts.media.content.add` remains available after construction for adding more native content during setup. `parts.media.root` clips everything in the slot, including content that deliberately extends past its bounds. There is no second component-embedding API. If a media record has neither `content` nor `src`, its retained group starts empty. Omitting `media` reserves that empty slot; `media=false` omits it entirely.

For an image, use `media={id='photo',src='image.png',fit='cover'}`; `fit` also accepts `contain`. Sources resolve relative to the composition. Remote images must be declared assets. A record cannot specify both `src` and `content`.

| Option | Default | Meaning |
| --- | --- | --- |
| `x`, `y`, `name`, `opacity` | Native node defaults | Initial placement and identity; bind subsequent placement/opacity on `root` |
| `width`, `height` | 480, 460 | Fixed dimensions, minimum 240 × 280 |
| `font_size`, `font_family` | 18, theme font | Fixed body font; integer size 1–4096 and line height font size × 1.4 |
| `author`, `handle` | `Ovenling Studio`, `@ovenling` | Reactive strings |
| `initials` | First Unicode character of author, uppercased | Avatar fallback |
| `avatar_src` | unset | Fixed optional image, cropped to a 42-pixel circle |
| `body` | A short inspirational paragraph | Complete native wrapped text |
| `body_scroll` | 0 | Reactive 0–1 fraction of body overflow within its reading clip |
| `media` | `{id='media'}` | Fixed media record with empty content, or `false` to omit the slot |
| `media_height` | min(height × .4, height - 176) | Fixed height when media is present |
| `likes`, `comments`, `shares` | 0, 0, 0 | Reactive nonnegative counts, formatted as grouped integers |
| `background_color`, `accent`, `color` | theme surface, accent, foreground | Card, avatar, and author/body colors |

The author header reserves 80 pixels; the footer and separator gap reserve 56. A media post reserves a 16-pixel gap beneath its body. At least 24 body pixels must remain. Long body text stays complete and scrolls inside `body_clip`; it is never shortened to fit.

`set_state(patch)` changes documented reactive values. Width, height, typography, avatar source, media height, media presence, media ID, callback, image source, and fit are fixed after construction. Declare nested component structure during setup and animate its retained properties afterward. Invalid patches restore the previous configuration. Invalid options are rejected before the card root is attached.

`parts` contains `background`, `avatar`, `initials`, optional `avatar_clip`/`avatar_image`, `author`, `handle`, `body_clip`, `body`, optional `media`, `stats`, and `divider`. `parts.media` contains `root` (clip), `content` (ordinary group with `.add`), and optional `image`.
