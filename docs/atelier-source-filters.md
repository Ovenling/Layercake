# Atelier source filters

10 animated effects process existing images, native text, shapes and groups
through `Layercake.fx`. They support Vulkan and OpenGL. Software rendering
reports an unsupported-filter error.

```lua
local graphic = scene:group {
  x=80, y=80, width=880, height=530,
  effects={Layercake.fx.polar_twist {amount=1, speed=.2}},
}
graphic:image {x=40, y=40, width=800, height=450, src='graphic.png'}
graphic:set_effect_params(1, {speed=.1})
```

## Animation and focal points

Every numeric control accepts reactive values. Shared defaults are `amount=1`,
`phase=0` and `time_offset=0`. Amount clamps to 0–1; zero reproduces the source
exactly. Motion uses `phase + (composition_time + time_offset)*speed`.
Zero speed freezes motion; negative speed reverses it. Use
`time_offset=-sequence_start` for a sequence-local clock, or animate phase.
Repeated, fractional and reverse seeking are stateless and deterministic.

Phase clamps to ±10,000, speed to ±100, time offset to ±100,000 seconds and
seeds to 0–65535. Authored angles clamp to ±3600 degrees; automatic rotations
continue beyond that range. Colors accept `#RRGGBB` or three-number RGB vectors,
clamped component-wise to 0–1. Unknown options and nonfinite values are rejected.

Polar Twist expose animatable `center_x` and
`center_y`, normalized from top-left `(0,0)` to bottom-right `(1,1)` and clamped
to 0–1. Defaults are `.5,.5`. Tile effects use local cell centers.

## Monochrome ASCII reconstruction

`ascii_mono` shares the printable ASCII palette **space, `.`, `:`, `-`, `+`, `=`, `#`, `@`**
with `ascii_mosaic`. Ink coverage increases across the palette. Sixteen samples across each cell average
premultiplied brightness, so both source tone and partial shape coverage affect
the character choice. It draws each complete character, including at shape
edges; the original per-pixel alpha does not cut holes through characters.
Cells at the capture boundary sample only their visible footprint.
Every character uses fixed white ink. Fully covered cells have a black
background; partially covered cells retain transparent space between the
complete character strokes. Empty cells remain transparent. The characters
reconstruct the silhouette without adding black boxes along its edges.

`contrast`, `exposure` and `gamma` affect character selection, never ink color.
`dither=0` makes selection static. Positive dither animates the threshold by
less than half a glyph step, with seeded cell phases. `invert=1` swaps black
and white while preserving glyph selection and cell coverage. The 5×7 bitmap
sits in a 6×8 cell. Full-strength output uses binary colors; lower `amount`
crossfades with the original. Group opacity applies normally. The separate
`ascii_mosaic` effect uses source-colored printable ASCII characters.

## Catalog

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `polar_twist` | `turns=0.3, radius=0.7, falloff=2, center_x=0.5, center_y=0.5, speed=0.17` | A spiral distortion winds and unwinds around the center. Turns −2–2; radius .1–1.8 of the shorter side; falloff .5–5; centers 0–1. Turns 0 is an identity. |
| `brushed_steel` | `grain=0.25, brush_scale=3, angle=0, metallic=0.75, highlight=0.65, speed=0.18, seed=239` | Fine directional grooves and a moving highlight give the image a steel finish. Grain 0–.8; brush scale .5–12 px; angle in degrees; metallic desaturation 0–1; highlight 0–2. |
| `mosaic_grout` | `size=28, grout=0.08, bevel=0.15, relief=0.6, variation=0.12, speed=0.18, seed=257` | Beveled ceramic tiles reconstruct the graphic around fine grout gaps. Tile size 6–96 px; grout 0–.3 and bevel .02–.4 of a tile; relief 0–1; seeded brightness variation 0–.5. |
| `chain_mail` | `size=24, thickness=0.13, overlap=0.25, shine=0.8, tilt=0.35, speed=0.2, seed=263` | Overlapping metallic rings sample the source and rock in the light. Cell size 8–72 px; ring thickness .04–.24 of a cell; overlap 0–.5; shine 0–2; tilt 0–.7. Neighboring rings can overlap. |
| `carbon_fiber` | `size=12, angle=45, depth=0.6, shine=0.7, tint={0.12,0.14,0.16}, speed=0.2` | A dark woven filament finish catches directional light. Weave size 4–48 px; angle in degrees; depth 0–1; shine 0–2; tint accepts RGB or hex. |
| `herringbone` | `size=32, angle=0, grain=0.25, bevel=0.12, gloss=0.6, speed=0.18, seed=271` | Source-colored inlaid planks form a grainy chevron pattern. Plank short side 8–96 px, long side twice that; angle rotates the diagonal layout; grain 0–.7; bevel .02–.3 of the short side; gloss 0–1.5. |
| `stipple` | `size=8, contrast=1, coverage=0.85, jitter=0.5, animate=0.4, speed=0.25, seed=277` | Animated ink dots represent the image through their coverage. Dot-cell size 4–32 px; contrast .2–3; coverage .2–1.5; jitter and animate 0–1. Black ink on white, retaining source alpha. |
| `line_wave` | `spacing=12, thickness=0.65, bend=3, frequency=80, angle=0, contrast=1, speed=0.2` | Travelling ink waves vary their width with the image brightness. Line spacing 4–48 px; thickness .1–1.5; bend 0–12 px; wave period 16–256 px; angle in degrees; contrast .2–3. Black ink on white. |
| `rosette_tiles` | `size=28, petals=6, radius=0.4, pinch=0.4, spin=0.4, brightness=1.1, speed=0.2, seed=281` | Rotating petal shapes reconstruct the image in colored cells. Cell size 10–80 px; petals rounded to 3–12; radius .15–.6 of a cell; pinch 0–.8; spin −2–2 turns per clock cycle; brightness .2–3. |
| `ascii_mono` | `size=16, contrast=1, exposure=1, gamma=1, dither=0.35, invert=0, speed=0.2, seed=293` | Whole monochrome ASCII characters reconstruct source tone and coverage. Cell height 8–64 px and width .75 of height; contrast .2–3; exposure .1–4; gamma .2–3; dither 0–1; invert switches polarity at .5. Glyph colors are fixed. |

## Capture, transparency and validation

Brushed Steel, Carbon Fiber, Stipple, Line Wave preserve the original source alpha.
The other effects displace or reconstruct coverage. Empty input remains
transparent, output is premultiplied, and group opacity applies once.
Use explicit capture dimensions and padding for displaced graphics; capture
boundaries clip the result. Filters run in authored order, parameter updates
merge, direct image filtering matches grouped filtering, and siblings are unchanged.

After [building with GPU tests enabled](../README.md#build-and-test),
run the scene and graphics suites with

```sh
devenv shell -- ctest --test-dir build-native -R '^(engine-scenes|engine-gpu)$' --output-on-failure
```

Render tests cover every
control, forward/reverse clocks, opacity, empty input, stacking, text, shapes
and zero-amount bypass.
