# Signal and graph objects

Two retained Lua components combine native paths, shapes, and fitted text.
They work through `Layercake.components`, `scene.add`, and themed builders.
The radar uses authored target positions; the graph uses authored commits.

```lua
local radar = scene.add:radar_scope {
  x = 80, y = 80, duration = 6,
  targets = {
    {id = 'boat', x = .45, y = -.3, strength = .9, label = 'VESSEL 07'},
  },
}
radar:set_state {sweep_color = '#8cefc8', progress = .4}
```

## Shared contract

Each handle exposes `root`, `parts`, `layout`, bound `add`, and atomic
`set_state(patch)`. `parts.content` clips the component canvas. Unknown options,
unknown nested record fields, nonfinite values, invalid colors, and invalid
relationships fail before native node allocation or state publication.

| Common option | Default / range | Behavior |
|---|---|---|
| `x`, `y` | `0`, finite | Canvas placement. |
| `width`, `height` | Builder-specific; maximum `4096` | Fixed after construction. |
| `opacity`, `name` | `1` in `[0,1]`, `''` | Root opacity and native name. |
| `font_family`, `font_size`, `font_weight` | Theme, `16` in `[8,128]`, `600` | Fixed typography; text fits inside its box. |
| `at` | `.5` seconds, `[0,86400]` | Start on the enclosing sequence's local clock. |
| `duration` | Builder-specific, `[.001,86400]` | Bounded animation duration. |
| `progress` | Omitted, or `[0,1]` | Overrides elapsed time as `duration * progress`; use a state value to animate it. |
| `title` | Builder-specific string | Editable heading. |
| `background_color`, `border_color` | Theme surface/border | Panel appearance. |
| `text_color`, `muted_color` | Theme foreground/muted | Main and secondary text. |

All motion is a pure function of local time or explicit progress. It stops at
the duration endpoint. Scrubbing and repeated frames do not accumulate simulation state.
For reduced motion, set a fixed `progress`.

| Builder | Default canvas | Minimum canvas | Default duration |
|---|---:|---:|---:|
| `radar_scope` | 600 × 440 | 280 × 240 | 6 s |
| `git_graph` | 720 × 460 | 360 × 260 | 5.8 s |

## Radar scope

`radar_scope` draws range rings, a sweeping beam, target blips, soft halos, and
labels. A target appears after the beam passes its angular position. Its echo
decays exponentially until the next pass. Target positions are relative to the
radar center; positive X is right and positive Y is down.

| Option | Default / accepted values |
|---|---|
| `targets` | Four example returns; dense array of 0–24 target records. |
| `rings` | `4`, integer `2–8`; fixed. |
| `sweeps` | `2`, `.1–12` revolutions over the duration. |
| `start_angle` | `-90`, degrees `-3600–3600`; zero points right, positive turns clockwise. |
| `echo_decay` | `1.8`, `.01–30` seconds to decay by a factor of *e*. |
| `scan_width` | `38`, `5–90` degrees of trailing beam. |
| `target_size` | `4`, `1–12` pixels, target radius. |
| `show_labels` | `true`. |
| `scope_color`, `grid_color` | `#091e21`, `#2d665d`. |
| `sweep_color`, `target_color` | `#7fefbd`, `#baffd5`. |

A target is `{id, x, y, label?, strength?}`. `id` is a unique nonempty string;
`x` and `y` are finite in `[-1,1]` with `x*x + y*y <= 1`. `label` defaults to
`id`, and `strength` defaults to `1` in `[0,1]`. Target IDs, ordering, and count
stay fixed; positions, labels, and strengths may change. An empty array is valid.

Parts: `panel`, `title`, `scope`, `rings[]`, `crosshair`, `trail[]`, `sweep`,
`targets[]`, `by_id[id]`, `readout`. Each target exposes `blip`, `halo`, and
`label`. Layout adds `scope={x,y,radius}` and `target_count`.

## Git graph

`git_graph` reveals an authored directed acyclic graph in array order, growing
upward from the oldest commit at the bottom to the newest at the top. Parent
paths connect earlier commits to their children; a commit with multiple parents
is a merge. It never reads or changes a repository.

| Option | Default / accepted values |
|---|---|
| `lanes` | Main, feature, and release lanes; 1–5 records. |
| `commits` | Six example commits; 0–16 records. |
| `node_radius` | `6`, `3–10` pixels. |
| `line_width` | `2.4`, `1–6` pixels. |
| `lane_spacing` | `24`, `24–96` pixels between lanes; fixed. Must leave at least 35% of canvas width for commit labels. |
| `show_ids` | `true`; compact rows omit secondary IDs to preserve readable labels. |
| `lane_color` | Theme accent; fallback for lanes without an explicit color. |

A lane is `{id, label?, color?}`. A commit is
`{id, lane, parents?, label?, color?}`. All IDs are unique nonempty strings;
`lane` names an existing lane. `parents` is a dense array of 0–4 distinct IDs
that must already appear earlier in `commits`. Forward references, cycles,
missing references, duplicate edges, and self-parenting are rejected.

Lane and commit identities/order/counts, commit lanes, and parent connections
are fixed. Labels and colors may change. Empty commits are supported. Dense
graphs require at least 18 pixels between rows, so larger commit counts may
require a taller canvas. Compact rows omit secondary IDs. Each branch has a
compact colored badge beside its latest visible commit. The badge appears with
that commit, moves upward as later commits in the lane appear, and disappears
when the lane has no visible commits, including when seeking backward. Badges
sit between the graph and commit text; only their current rows reserve badge
width. Long branch names fit within a capped badge, and dense rows reduce badge
height to avoid overlap. Paths render behind the retained commit nodes.

```lua
scene.add:git_graph {
  lanes={{id='main'}, {id='feature', color='#a995ef'}},
  commits={
    {id='a', lane='main', label='Start'},
    {id='b', lane='feature', parents={'a'}, label='Feature'},
    {id='c', lane='main', parents={'a'}, label='Fix'},
    {id='d', lane='main', parents={'c','b'}, label='Merge'},
  },
}
```

Parts: `panel`, `title`, `lanes[]` (`line`, `badge`, `label`), `edges[]`, `commits[]`,
`by_id[id]`. A commit exposes `dot`, `core`, `label`, and `id` text nodes.
Layout adds `commit_count`, `lane_count`, `edge_count`, and `lane_spacing`.
