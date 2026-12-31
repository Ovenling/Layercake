# Simulation props

`dice_roll` and `galton_board` use retained native paths, ellipses and text. They work with software and Vulkan renderers and reconstruct every frame from local time. Backward seeking, repeated frames and nested sequences do not depend on previously rendered frames.

```lua
local dice = scene.add:dice_roll {
    width = 760, height = 360,
    results = {6, 2, 4}, seed = 31,
    camera_angle = 66, throw_strength = 1,
    colors = {"#f1d08b", "#e8e8ef", "#a4dfce"},
    at = 0.5, duration = 4,
}

local board = Layercake.components.galton_board(scene, {
    x = 800, width = 640, height = 640,
    rows = 8, balls = 48, seed = 73, bias = 0.5,
    palette = {"#82dfbf", "#8bbcff", "#efd28c"},
    at = 0.5, duration = 5.2,
})
```

Both builders also work through `Layercake.components.with_theme(theme)`. Each returns `root`, `parts`, `layout`, `set_state(patch)` and bound `add` constructors. Shapes stay editable through `parts`.

## Shared options and state

| Option | Meaning |
|---|---|
| `x`, `y`, `opacity`, `name` | Placement and identification; opacity is in `[0, 1]`. |
| `width`, `height` | Fixed canvas, at most 4096 on either axis. |
| `font_size`, `font_family`, `font_weight` | Fixed text styling; defaults are 16, the theme family and 600. |
| `at` | Local start time in seconds, default `0.5`; must be finite and nonnegative. |
| `duration` | Positive duration in seconds. |
| `progress` | Optional normalized override in `[0, 1]`; supersedes the local clock. |

Canvas, font settings and structural counts are fixed after construction. Motion, colors, placement and the documented nonstructural options can use reactive state or `set_state`. Invalid values and unknown option names are rejected before native nodes are created or an update is published. Color strings use Layercake's native color parser, including alpha.

## Dice roll

Dice start at varied seeded locations above a tabletop viewed from an angle. Their actual centers immediately fall under constant gravity and rebound with a seeded coefficient of restitution. Rotation does not add an offset to airborne center height. The initial tumble levels while there is still clearance for every orientation; later tilts are bounded by the space below the center and vanish at contact. Horizontal motion and heading lose momentum at each contact. Finite ground friction and damped rocking bring them to rest in a seeded scatter; only this grounded rocking follows the changing support height. Vertical trajectories are analytical. Horizontal motion uses deterministic continuous pair and wall collision events, with exact contact knots between 32 damping intervals. Nonoverlapping seeded starts and conservative discs enclosing all cube rotations prevent penetration or tunneling, including between sampled frames. These envelopes can contact slightly before flat cube surfaces touch. A bounded eight-entry cache stores trajectories by physical parameters; backward seeking follows the same flights and collisions. Ivory or colored bodies have shaded bevels, recessed-looking circular pips, and layered soft shadows that stay on the table. All six physical faces retain their own pip geometry; rear faces are culled and each chosen result lands on the visible upward-facing top surface. Opposite sides sum to seven. Bodies are depth-sorted from their floor position and world height as the drop unfolds. Result captions and the total readout are hidden by default; the pips show the outcome.

| Option | Default | Meaning |
|---|---|---|
| `width`, `height` | `680`, `360` | Minimum canvas is `240 × 180`. |
| `results` | `{2, 5, 3}` | Dense array of 1–6 integer results, each from 1 through 6. The array length is fixed; its values can change. |
| `seed` | `17` | Integer in `[0, 2147483646]`; varies the launch position and height, restitution, momentum damping, tumble, yaw and resting position without changing the requested results. |
| `duration` | `4` | All dice settle by the end. |
| `camera_angle` | `66` | Elevation above the table in degrees, from `50` to `80`. Higher values give a more overhead view. |
| `throw_strength` | `1` | Scales the initial drop height and gravity from `0.25` to `1.5`; stronger throws have larger rebounds while still settling within the duration. |
| `die_size` | Fitted to canvas | Nominal cube edge length; at least 8 and no larger than `layout.max_die_size`. The fit reserves every rotation and the strongest supported throw at the shallowest camera angle. |
| `die_color` | `#f3e7cf` | Shared cube color. |
| `colors` | None | Optional dense array containing exactly one color per die; overrides `die_color`. |
| `pip_color`, `edge_color` | `#172234`, `#b7aa91` | Pip interiors and the subtle tint of the bevel material. |
| `shadow_color` | Theme shadow | Floor shadow color. |
| `background_color`, `border_color` | Theme surface, border | Table surface and rim colors. |
| `text_color` | Theme foreground | Per-die labels and total. |
| `show_results` | `false` | Show captions and the roll total when the dice settle. By default only the pips show the result. |

`parts.tray`, `parts.rim`, `parts.table_edge` and `parts.readout` address the surrounding presentation. `parts.dice[i]` contains a depth-sorted `root`, the three table shadows `shadow_soft`, `shadow` and `shadow_contact`, a hidden-by-default `label`, twenty native `bevels` paths, and `faces[1..6]`. Each face entry contains its native `face` polygon plus `pip_rims`, `pip_highlights` and combined `pips` paths. Face indices are physical numbers, so `faces[6]` always has six pips even while hidden. Body polygons are filled without strokes so software and Vulkan can antialias the silhouette directly. All these nodes are retained throughout the throw.

`layout.die_count` and `layout.max_die_size` describe the fitted population. `layout.table_bounds = {x, y, width, height}` exposes the fixed usable tabletop in component coordinates; projected bodies and shadows stay within it. Each die reserves a fixed floor rectangle large enough for its highest launch, every orientation, and its widest airborne shadow; the floor path does not follow the changing bounce height. Changing camera angle or throw strength preserves the canvas, native nodes and chosen results.

```lua
dice:set_state {results = {1, 3, 5}, progress = 1}
-- The same die nodes now show the chosen numbers on their top faces.
```

## Galton board

Seeded balls fall through a triangular field of staggered pegs. A per-ball random stream chooses left or right at every impact. Each path touches the crown of the chosen peg, rebounds along a parabola, and exits into the bin selected by those same decisions. Balls pass through the bin entrance before settling into individual pile positions. The displayed counts are the balls that have actually reached each bin at the sampled time.

| Option | Default | Meaning |
|---|---|---|
| `width`, `height` | `640`, `480` | Minimum canvas is `320 × 320`. |
| `rows` | `7` | Fixed integer count, 2–12. There are `rows + 1` bins. |
| `balls` | `36` | Fixed integer count, 1–96. |
| `seed` | `17` | Integer in `[0, 2147483646]`; determines each ball's choices. |
| `bias` | `0.5` | Probability of choosing right, in `[0, 1]`. `0` sends every ball left; `1` sends every ball right. |
| `duration` | `5.2` | Includes all drops and the final ball's travel. |
| `drop_interval` | Automatically fitted | Seconds between balls. Automatic spacing uses 60% of the duration for releases, leaving 40% for travel. Zero releases all balls together. |
| `ball_color` | Theme accent | Shared ball color. |
| `palette` | `{ball_color}` | Dense array of 1–16 colors, cycled by ball index. |
| `peg_color` | Theme muted | Peg faces. |
| `bin_color` | Theme accent | Subtle accumulation fill behind settled balls. |
| `background_color`, `border_color`, `text_color` | Theme background, border, foreground | Frame, rails and label colors. |
| `show_counts` | `true` | Show bin counts and the collected-ball status. |
| `title` | `GALTON BOARD` | Header text; an empty string hides it. |

An explicit `drop_interval` must leave at least `max(0.001, duration × 0.08)` seconds after the last release. Impossible schedules are rejected, so all balls reach their bins by `progress = 1`. Ball radius and pile columns fit the actual maximum bin population, including fully biased runs. Dense extreme cases therefore use smaller balls.

`parts.balls[i]` is the native ellipse for ball `i`. `parts.pegs[row][column]` contains `body`, `shadow` and `shine`; `parts.bins[i]` contains `fill` and `count`. The frame, hopper, floor, rails, title and status are also exposed. `layout` includes the fixed `rows`, `balls`, `spacing`, `peg_radius`, `peg_positions[row][column] = {x, y}` and `bin_centers` for aligning annotations.

These are reproducible authored visual simulations, not a rigid-body solver or a statistical measurement. There are no mutable integration checkpoints and no native node allocation while frames are sampled.
