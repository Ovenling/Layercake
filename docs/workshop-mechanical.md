# Motion Workshop: mechanical odometer

The `mechanical_odometer` constructor is available through `Layercake.components`, `scene.add`,
and themed factories. Handles expose `root`, `parts`, `layout`, bound `add`, and
atomic `set_state(patch)`. Native geometry and text are retained while sampling.
Unknown options and invalid values fail before a root is attached. Rejected
patches preserve the complete previous state.

## Common options

All values below may change with `set_state`, except fields marked fixed.

| Field | Default and accepted values |
|---|---|
| `x`, `y` | 0; finite placement coordinates |
| `width`, `height` | Component defaults below; fixed, from component minimum through 4096 |
| `opacity` | 1; finite 0–1 |
| `name` | Empty UTF-8 string |
| `at` | .5; local start in seconds, 0–86400 |
| `duration` | 5 seconds; .001–86400 |
| `progress` | Omitted; optional finite 0–1 override of local elapsed/duration |
| `font_size` | Responsive per-label sizing capped at 512px; fixed integer 8–128 override |
| `font_family` | Theme family (mono family for drums/readouts); fixed nonblank UTF-8 string |
| `font_weight` | 600; fixed integer 1–1000 |
| `color` | Theme foreground; valid color for glyphs and readouts |
| `background_color` | Theme background; canvas fill |
| `surface_color` | Theme surface; drum fill |
| `accent_color` | Theme accent; odometer housing |
| `muted_color` | Theme muted; secondary text |
| `label` | Component heading below; UTF-8 string, up to 65536 bytes; fitted/truncated |

The shared string bound is 65536 bytes, including `name` and fonts. Each canvas
clips all artwork. Drum labels are fitted and validated before root attachment,
including on the maximum 4096×4096 canvas. Time is local to the enclosing sequence; seeking in any order
reconstructs the same reading. Progress overrides time; duration remains validated. No playback-history state or frame-time node creation
is used.

## `mechanical_odometer`

Default canvas 520×260; minimum 280×160. Heading `DISTANCE`.

| Field | Default and accepted values |
|---|---|
| `digits` | 6; fixed integer 1–8, includes fractional digits |
| `fractional_digits` | 0; fixed integer 0–min(3,digits−1) |
| `from` | min(98,capacity); finite 0–capacity |
| `to` | min(105,capacity); finite 0–capacity |
| `leading_zeros` | true; boolean |

Capacity is `(10^digits−1)/10^fractional_digits`. Readings interpolate linearly.
Each drum moves only when its lower places enter their final unit before a carry,
so 99.5 rolls all three drums through 099→100; descending readings retrace the
same geometry. Fractional digits use the same carry model. The decimal point is
retained and fixed by fractional count. With leading zeros disabled, positions
before the first significant digit are hidden; an incoming significant digit stays
visible throughout its carry, including reverse motion. The units position remains visible.

Parts: `background`, `housing`, `title`, `readout`, optional `decimal`, `drums`.
Each drum has a clipped `root`, `surface`, `seam`, and three `glyphs` representing
previous/current/next digits. `glyphs[2]` carries the current integer digit; its
negative y offset shows the fraction of the current roll. The readout rounds to
the selected precision while the physical drums preserve fractional motion.

See the [component implementation](../src/lua/modules/workshop_mechanical_components.lua)
and [odometer fixture](../tests/fixtures/lua/workshop_mechanical.lua).
