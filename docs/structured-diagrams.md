# Structured diagrams

All six builders live in `scene.add.diagrams` and also support static nested
definitions through `Layercake.add.diagrams`. Use unique nonempty string IDs
and dense arrays (up to 512 entries each). Relationship validation happens
before attaching the component root.

Each returns `root` and `parts`: `content`, `nodes`, `by_id[id]`, `edges`,
`incoming[id]` (an edge array), and `layout={width,height,scale}`. Card handles
have `root`, `surface`, `label`, and `level`; edge handles have `root`, `path`,
`from`, `to`, and optional labels/decorations. Transform the root inside a
native `clip` to author zoom/pan motion.

Static rendering is the default. `animate=false` on the component overrides
later reveal calls. To reveal it, call `animate(stage, {at=0, duration=.4,
connector_duration=.3, level_gap=.1, easing='ease_out'})`, where `stage` is a
sequence. Connections grow from their source before the next level's cards
appear. `animate(stage, {animate=false})` immediately shows everything.
Scheduled actions and reveal/highlight timing use stage-local seconds and
sample directly on reverse seeks. All actions on a component must share a stage.

Common options include `x`, `y`, `width`, `height`, `padding` (20), `font_size`
(20), `radius` (12), `fill`, `accent`, `border_color`, `line_color`, and
`line_width` (2). Connector labels cut real gaps in all intersecting connectors.
Decision-tree choices and dependency-edge labels accept `label_background_color`
(transparent by default) and `label_background_radius` (0 px). The radius must
be finite and nonnegative. An optional background uses the native text renderer;
the connector gaps remain real, including under the rounded corners.
The original connector is revealed before its gaps are cut, keeping draw timing
independent of label size. Width/height fit and center the natural layout without
enlarging it. `highlight(stage, {'id', ...}, {at=...,duration=.35})` animates
card outlines and connections between selected cards; an empty ID array clears
the highlight.

Mind-map and decision-tree records also accept `rich_text` (native HTML) and
`image`. Rich text replaces `label`/`name` and supports formatting, colors and
line breaks. An image can be a local raster source string or a record:
`{src='artwork.png', width=48, height=48, position='left', fit='contain', gap=8}`.
Use `position='top'` to place it above the text and `fit='cover'` to crop it.
Remote sources must be declared in the composition's assets. Requested image
boxes are limited to the card's content area, preserving aspect ratio through
native media fitting. Text wraps and shrinks to fit the remaining area; diamond
decisions reserve a centered area inside the diamond. Increase `node_width`
and `node_height` for larger illustrations. Handles expose `image` (the clip)
and `image_content` (the image node), alongside `label`.

```lua
{id='prototype', parent='design',
 rich_text='<b>Prototype</b><br/><i>First pass</i>',
 image={src='prototype.png', width=64, height=48}},
```

## Mind map

`nodes` records accept `id`, `label`/`name`, and optional `parent`. One node
without a parent is the central topic. Set `layout='horizontal'` (default)
or `'radial'`. In horizontal layout, root children can specify
`side='left'|'right'`; unspecified sides alternate. Descendants follow their
root branch. Cycles, unknown parents and multiple central roots are rejected.

```lua
local stage = scene.add:sequence {duration=8}
local map = stage.add.diagrams:mind_map {
  nodes={
    {id='topic',label='Launch'},
    {id='design',label='Design',parent='topic',side='left'},
    {id='visuals',label='Visuals',parent='design'},
    {id='release',label='Release',parent='topic',side='right'},
  },
}
map:animate(stage)
map:collapse(stage,'design',{at=3,duration=.4})
map:collapse(stage,'design',{at=5,duration=.4,collapsed=false})
```

`collapsed={'id',...}` sets initial collapsed branches. Collapse hides the
branch's descendants and paths while retaining its own card and placement.
Cards do not display collapse icons. Layout options:
`node_width` (180, minimum 80), `node_height` (64, minimum 40), `gap` (32),
`level_gap` (110).

## Tournament bracket

`entrants={{id,name,seed},...}` supports up to 512 entrants. With no seeds,
input order supplies seeding; if using `seed`, every entrant needs a unique
positive integer. Seeding distributes byes in the first round and keeps the
top two seeds in opposite halves. Stable match IDs are `r1-m1`, `r1-m2`,
`r2-m1`, etc. Awaiting results are distinct from byes.

```lua
local bracket = stage.add.diagrams:tournament_bracket {
  entrants={{id='a',name='Alpha'},{id='b',name='Beta'},
            {id='c',name='Gamma'},{id='d',name='Delta'}},
}
bracket:animate(stage)
bracket:advance(stage,'r1-m1',{winner='a',scores={3,1},at=2})
bracket:advance(stage,'r1-m2',{winner='b',scores={2,0},at=2})
bracket:advance(stage,'r2-m1',{winner='a',scores={2,1},at=4})
```

An advance requires an entrant in the actual matchup, with resolved opponents
in later rounds. Scores refer to the top/bottom slots and are optional
nonnegative values. Winners propagate with a fade into the next round.
`results={{match='r1-m1',winner='a',scores={3,1}},...}` supplies static results.
Later advances must remain consistent with previously scheduled rounds.
Winner connections highlight automatically. When that entrant loses the next
match, its outgoing connection fades back to `line_color`; the advancing
winner's connection stays highlighted. Static results use the same rule, and
manual card highlighting does not restore a losing connection.
`parts.rounds[round][match]`, `parts.by_id[match].slots[i]` (`label`, `score`,
`marker`, `id`), per-match `winner`, and `parts.winner` expose standings.
Options: `match_width` (240, minimum 160), `match_height` (104, minimum 90),
`gap` (24), `round_gap` (140). A single entrant advances by bye; empty lists are valid.

## Database schema

`tables` records contain `id`, `name`, and `fields`. Fields have `id` (or
`name` as the identifier), optional display `name`, `type`, and
`key='primary'|'foreign'|'unique'`. Keys show PK/FK/UQ markers. Relationships
attach to specific field rows; schema cycles and self relationships are valid.

```lua
local schema = stage.add.diagrams:database_schema {
  tables={
    {id='users',fields={{id='id',type='uuid',key='primary'}}},
    {id='orders',fields={{id='id',type='uuid',key='primary'},
                       {id='user_id',type='uuid',key='foreign'}}},
  },
  relationships={{from='users',from_field='id',to='orders',to_field='user_id',kind='one_to_many'}},
}
schema:animate(stage)
schema:highlight(stage,{'users','orders'},{at=3})
```

`kind` is `one_to_one`, `one_to_many` (default), `many_to_one`, or
`many_to_many`. A bar means one, and a three-pronged endpoint means many;
markers appear after their connecting line arrives. Table handles expose
`fields[id]` and `fields_list[i]`, each with `key`, `label` and `type`.
Options: `columns` (defaults to a square grid), `table_width` (260, minimum
180), `field_height` (34, minimum 24), `header_height` (48, minimum 32),
`gap` (150), `row_gap` (110). Complex schemas can have crossing relationships.

## Dependency graph

`nodes={{id,label},...}` and `edges={{from,to,label},...}` describe directed
prerequisite-to-dependent connections. Shared prerequisites have a single
card. Longest-path layering places sources on the left. Cycles, self links,
duplicate edges and missing IDs are rejected.

```lua
local graph = stage.add.diagrams:dependency_graph {
  nodes={{id='source',label='Source'},{id='parse',label='Parse'},
         {id='assets',label='Assets'},{id='render',label='Render'}},
  edges={{from='source',to='parse'},{from='source',to='assets'},
         {from='parse',to='render'},{from='assets',to='render'}},
}
graph:animate(stage)
graph:highlight_dependencies(stage,'render',{at=3})
```

`highlight_dependencies` includes the target and every recursive prerequisite.
Node sizing/spacing options match the mind map. Large graphs can have crossing
edges; the layout does not duplicate shared prerequisite nodes.

## Decision tree

`nodes={{id,label,parent,choice},...}` form one or more rooted trees.
Decisions with children use diamonds; outcomes use rounded cards. `choice`
labels the incoming branch. Node sizing/spacing match the mind map.

```lua
local decision = stage.add.diagrams:decision_tree {
  nodes={{id='ready',label='Ready?'},
         {id='ship',label='Publish',parent='ready',choice='Yes'},
         {id='wait',label='Revise',parent='ready',choice='No'}},
}
decision:animate(stage)
decision:select_path(stage,{'ready','ship'},{at=3})
```

`selected_path={'id',...}` selects an initial route. Paths must start at a root
and follow contiguous parent/child connections; a partial route is valid.
Selecting an empty path clears the route highlight.
Branch labels always use their connection's current color, including during
route transitions.

## Fishbone

`effect` is the problem statement. `categories={{id,label,causes={{id,label}}},...}`
alternate above and below the spine. Category and cause IDs are globally
unique; `effect` and `spine` are reserved IDs. Reveal draws the spine, then
category bones/cards, then cause branches/cards. `parts.spine` exposes the path.

```lua
local causes = stage.add.diagrams:fishbone {
  effect='Late delivery',
  categories={
    {id='people',label='People',causes={{id='training',label='Training'}}},
    {id='process',label='Process',causes={{id='handoff',label='Handoff'}}},
  },
}
causes:animate(stage)
causes:highlight(stage,{'people','training'},{at=3})
```

Options: `cause_width` (160, minimum 100), `cause_height` (32, minimum 28),
`category_width` (180, minimum 120), `column_gap` (360), and `effect_fill`.
The natural vertical extent grows with the largest cause list.
