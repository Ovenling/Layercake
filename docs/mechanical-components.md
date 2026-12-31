# Mechanical motion components

`Layercake.components.split_flap_board(parent, options)` and
`Layercake.components.exploded_view(parent, options)` create retained native scene
nodes and return `{root, parts, set_state}`. They also work through
`components.with_theme(...)`. Every frame samples absolute scene time or explicit
progress; seeking backwards and rendering frames out of order do not advance an
internal simulation. `set_state(patch)` validates the resulting state and rolls
back an invalid patch.

## Split-flap board

```lua
local board = Layercake.components.split_flap_board(scene, {
  width = 500, height = 124, columns = 10,
  from = 'READY  007', to = 'TAKE   024',
  start = 1, duration = .6, stagger = .04,
  caption = 'STUDIO 03',
})
board:set_state { to = 'OVENLING  ', start = 3 }
```

Each cell contains a new upper half, an old lower half, an outgoing upper flap,
and an incoming lower flap. During the first half of its transition the old upper
flap rotates toward the horizontal hinge. During the second half the new lower
flap unfolds from the hinge. Each moving leaf is a projected slab with finite thickness: a free-edge face,
left/right edge faces, and a lit card face. Glyph halves are cut in object space
before projection, so their ink follows the card face outside the fixed half
clips. The slab rotates about an axis half its thickness behind the board; this
keeps both settled endpoints at exactly the original board plane. Perspective
foreshortening, different illumination of outgoing/incoming faces, contact shade,
and layered cast shadows make the raised leaf read as depth. At edge-on angles
the broad face collapses while the solid free edge remains visible. Static upper
and lower leaves stay behind the moving slab. Hinge strips and pins stay fixed.

The implementation uses native paths and perspective projection through
`Path:rotate_x`, with no image or shader dependency. A board viewport clips its outer bounds. Each cell also has a depth compartment
that reaches one quarter into the existing gaps on all sides. Neighboring
compartments leave half the original gap clear, so simultaneous slab turns stay
in their own slots without
changing spacing. Perspective, edge faces, lighting and shadows remain visible
inside each compartment. At exact settled endpoints, one untouched full native
glyph replaces the moving and stationary halves, preserving the original glyph
contours and counters without a Boolean cut at the hinge.

| Option | Default / behavior |
| --- | --- |
| `columns`, `rows` | `8`, `1`; positive integers, at most 64 columns, 16 rows, 256 total cells |
| `width`, `height` | `480`, `rows*88 + caption_height` |
| `from`, `to` | Empty string; `to` defaults to `from`; reactive UTF-8 strings |
| `start` | `0` seconds in the containing scene; finite, may be negative |
| `duration` | `.6` seconds per changed cell; finite and strictly positive |
| `stagger` | `.05` seconds between consecutive cells; finite and nonnegative |
| `progress` | Omitted: use absolute time. If supplied, finite progress clamped to 0–1 across `duration + stagger*(cell_count-1)` |
| `caption` | Empty string; reactive |
| `padding`, `gap` | `10`, `5` pixels; fixed, nonnegative |
| `caption_height` | `26` pixels, reserved even with an empty caption |
| `font_size` | Floor of `min(cell_width*.85, cell_height*.65)`, 1–4096 |
| `font_family`, `font_weight` | Theme monospace family, `600`; fixed. Family is a string; weight is an integer from 1 to 1000, validated before creating nodes. |
| `perspective` | `max(1024, cell_height*8)` pixels; fixed, greater than cell height. Smaller values increase perspective; silhouettes are bounded by their cell compartments. |
| `flap_thickness` | `max(.6, min(4, cell_height*.028, cell_width*.12))` pixels; reactive, positive, at most one quarter of the smaller half-flap dimension |
| `shadow_strength` | `.65`; reactive finite number from 0 to 1, controlling cast/contact shadow opacity |
| `background_color`, `cell_color`, `color` | Theme surface, `#242a34`, theme foreground |
| `hinge_color`, `pin_color` | `#10151d`, theme muted |
| `caption_font_size` | `12`; fixed |

Common placement options are `x`, `y`, `name`, and `opacity`. Dimensions, grid,
font, projection, and spacing are fixed at construction. Cells must be at least
12×20 pixels after padding, gaps, and caption reservation. Colors are construction
styles; edit their native handles to change them after creation.

Text fills cells in row-major order. Missing characters become spaces. Text
exceeding capacity, invalid UTF-8, and ASCII control characters fail validation.
Letters, numbers, punctuation, and Unicode codepoints are shaped using the chosen
font; glyph availability depends on installed fonts. Combining marks, emoji
sequences, and scripts requiring shaping across cells do not form grapheme
clusters: each Unicode codepoint occupies its own independent cell. Very wide
glyphs can meet the cell clip; choose a larger cell or a smaller font.

`from`, `to`, `start`, `duration`, `stagger`, `progress`, `flap_thickness`,
`shadow_strength`, and `caption` accept state
values and `set_state` patches. A patch defines the complete transition at its
absolute start. It does not infer a transition from previously displayed frames.
For several transitions, declare deterministic reactive `from`, `to`, and `start`
values, or create separate boards in scenes. Unchanged cells stay settled.

`parts` contains `background`, `caption`, `viewport`, and `cells`. Each cell exposes `root`,
`upper_clip`, `lower_clip`, `upper`, `lower`, `front`, `back`, `front_surface`,
`back_surface`, `front_glyph`, `back_glyph`, `hinge`, `pin_left`, and `pin_right`.
`settled` is the untouched full-glyph path used at exact endpoints;
`settled_clip` bounds it to its original cell without modifying path contours. `compartment`
is the nonoverlapping clip and `depth_layer` compensates its origin for the
moving geometry. Depth handles are `front_edge`, `front_left`, `front_right`, `back_edge`,
`back_left`, `back_right`, `front_shade`, `back_shade`, `front_glint`, `back_glint`,
`shadow`, `shadow_soft`, and `contact_shadow`. Edge geometry is a solid projected
quadrilateral. Lighting overlays follow the same native face paths as their ink;
shadow handles stay behind the moving leaf. At settled endpoints their added
lighting and depth shadow opacities are zero.
`upper` and `lower` are the stationary glyph paths. `front` and `back` are groups;
their opacity selects the active half. These handles can be styled directly;
properties managed by a reactive binding should be changed via `set_state`.

## Exploded view

```lua
local product = Layercake.components.exploded_view(scene, {
  width = 520, height = 320, progress = 0,
  parts = {
    {id='shell', width=160, height=100,
     assembled={x=160,y=100}, exploded={x=60,y=180,rotation=-8},
     label='Aluminum shell', label_x=350, label_y=200,
     content=function(group, part)
       group:rectangle {width=part.width,height=part.height,
         radius=14,fill='#718498'}
     end},
  },
  caption = 'FIELD RECORDER',
})
product:set_state {progress = 1}
```

This component lays out authored 2D graphics. Supply the product's individual
parts and their poses; it does not decompose a 3D model or infer hidden geometry.
Native groups keep their children editable. `progress=0` is exactly assembled,
`progress=1` is exactly exploded, and intermediate values linearly interpolate
position and rotation. Animate progress back toward zero to reassemble.
Rotation is in degrees around each part's center. Leaders attach to that moving
center and end at the closest horizontal edge of each stationary label.

| Option | Default / behavior |
| --- | --- |
| `width`, `height` | `520`, `320`; fixed |
| `parts` | Required dense array of 1–64 records, with unique nonempty string `id` values |
| `progress` | `0`; reactive finite number, clamped to 0–1 |
| `caption`, `caption_height` | Empty string, `28` pixels |
| `label_width`, `label_height` | `130`, `26` pixels, strictly positive |
| `font_size`, `caption_font_size` | `13`, `12` |
| `leader_color` | Theme muted |

Part records use `width=100`, `height=60` by default, both strictly positive.
`assembled` and `exploded` are pose tables with finite `x=0`, `y=0`, and
`rotation=0`. Coordinates are top-left positions in the component; overflow is
permitted for authored layouts. `label` defaults to the ID. `label_x` defaults
to `width-label_width-12`, and `label_y` to `12+(index-1)*32`. Positions and labels
are reactive. `visible=false` hides a part and its annotation;
`show_label=false` hides only its annotation. Labels, anchor dots, and leaders
fade linearly with progress to keep the assembled view clean.

`content(group, record)` runs once during construction. It receives a native
group and a copied part record. Author any native shapes, paths, text, images,
or other supported content there. Without a callback, a rounded surface uses
`fill=theme.surface_alt` and `radius=8`. Part `leader_color` and `label_color`
override their theme colors at construction.

The part count, order, IDs, dimensions, and callbacks are fixed. `set_state` can
replace the full `parts` array with matching IDs and dimensions to alter poses,
labels, visibility, and annotation positions. Width/height, label dimensions,
caption height, and font size are fixed. Arbitrary shape editing is available
through the content handles. There is no automatic depth sorting or occlusion:
array order defines back-to-front artwork order.

`parts.items[index]` and `parts.by_id[id]` reference the same record containing
`root`, `content`, `leader`, `label`, `anchor`, `width`, and `height`; a default
surface additionally exposes `surface`. `parts.caption` is the caption text.
Leaders are below all product artwork; labels and center dots are above it.
