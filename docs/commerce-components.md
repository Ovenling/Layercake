# Commerce components

`price_tag`, `barcode` and `review_summary` are available from `Layercake.components` and every native `add` namespace. All three construct with `{}` and return `root`, native editable `parts`, `add`, `layout`, and atomic `set_state(patch)`. These are authored graphics for prices, product identifiers and review distributions.

```lua
scene.add:price_tag{
  currency='EUR',price_cents=1299,old_price_cents=1799,
  title='WEEKEND SPECIAL',tilt=-6,
}
```

## Shared options and state

`width`/`height`, `font_family` (theme family), `font_size` (18; integer 8–128), and `font_weight` (500; integer 1–1000) are fixed after setup. Maximum width and height are 4096. Root `x`, `y`, and `opacity` accept reactive options and atomic `set_state` patches; `root:set` also supports direct native placement edits. Root `name` follows the native component convention. Each component clips its artwork to its declared rectangle. Native text uses measured integer font fitting; labels may ellipsize, while monetary values, counts and other important readouts must fit completely or validation rejects them.

`progress` defaults to 1 and accepts an authored or reactive number from 0 to 1. Components never accumulate animation state: backward and repeated seeks derive the same geometry from the requested values. All native nodes are created once. Colors accept native color strings: `color`, `muted_color`, `surface_color`, `surface_alt_color`, `border_color`, and `accent` default to the corresponding theme colors. Component-specific overrides are listed below. Text must be valid UTF-8 and at most 65536 bytes. Nonfinite numbers, invalid colors, malformed arrays and invalid fixed-property changes reject before attaching a root or publishing a patch.

Money uses nonnegative integer cents, avoiding floating-point rounding. Accepted two-decimal currencies are `USD` (default `$`), `EUR` (`€`), `GBP` (`£`), `CAD` (`CA$`), `AUD` (`A$`), `CHF` (`CHF `), and `RSD` (`RSD `). Prices and individual charges are at most 999999999 cents. Amounts use a decimal point and exactly two fractional digits. Zero-decimal and three-decimal currencies are deliberately outside this cent-based API.

## Price tag

Default 600×320; minimum 240×180. `title='A LITTLE EVERYDAY LUXURY'`, `price_cents=1299`, optional `old_price_cents`, and the shared currency options. `paper_color` defaults to the theme accent; `color` defaults to theme background. `tilt=-6` accepts −18 to 18 degrees. `progress` scales the retained tag from 88% to 100% and fades it in. The shape is fitted to the available bounds before rotation.

The punched hole is subtracted from the native silhouette, so underlying content remains visible through it. It is not a background-colored dot. Parts: `tag`, `face`, `title`, `price`, `old_price`, `old_strike`; `shape` is the immutable native path geometry used by `face`.

## Barcode

Default 600×340; minimum 226×150. `code='4006381333931'` accepts exactly 12 ASCII digits and derives the thirteenth check digit, or 13 digits with a valid check digit. Leading zeroes are preserved. `title='EAN-13 / PRODUCT IDENTIFIER'`, `paper_color='#ffffff'`, and `color='#111111'`. Code and colors may change dynamically without changing the 95 retained module nodes or 13 text nodes.

The symbol uses the standard EAN-13 L/G parity selected by the first digit and R encoding on the right. Its 95 modules include `101` end guards and a `01010` center guard; guard bars extend 5 module widths below the other bars. The native layout reserves 11 modules on the left and 7 on the right, retains the 69.242424-module regular bar height, and centers an undistorted symbol within the available rectangle. All 13 digits remain native text, including the first digit to the left. `progress` reveals the existing symbol through a clip; it never rewrites or stretches the encoded bars. The complete symbol is visible at 1.

The encoding tables were checked against the primary [Zint EAN/UPC implementation](https://github.com/zint/zint/blob/master/backend/upcean.c), which identifies its ISO/IEC 15420 tables. Guard extension positions follow its [native vector renderer](https://github.com/zint/zint/blob/master/backend/vector.c), using the [five-module default descent](https://github.com/zint/zint/blob/master/backend/library.c). Quiet-zone dimensions follow [GS1 Denmark’s EAN-13 size guidance](https://www.gs1.dk/en/vejledninger/hvor-store-skal-ean-13-og-ean-8-vaere). The fixture validates the complete bit pattern for `4006381333931` and the `629104150021` → `6291041500213` check-digit example from [GS1’s calculation guide](https://www.gs1.org/services/how-calculate-check-digit-manually). These are graphics-space dimensions; printing and physical scanning qualification depend on the exported size, contrast and output medium.

Parts: `surface`, `title`, `reveal` (native clip), `bars[1..95]` (one retained rectangle per module; spaces have zero opacity), and `digits[1..13]`. `layout.symbol_width` includes the two quiet zones.

## Review summary

Default 600×340; minimum 280×220. `title='What people are saying'`. `counts={3,5,12,34,96}` is a dense five-entry array ordered from **one star to five stars**, with integer counts from 0 to 1000000000. The exact total and weighted mean derive from these buckets. Mean text rounds to one decimal; the five native stars preserve the unrounded average through fractional clips. Empty distributions show `—` and `No reviews yet`.

Rows are displayed from five stars down to one. Each full-width rail represents all reviews, so bar width equals count / total × rail width; the five shares sum to 1. `progress` reveals bars and star fills without falsifying the score or counts. Parts: `surface`, `title`, `score`, `total`, `stars[1..5]={empty,clip,fill}`, and `rows[rating]={label,track,bar,count}`.

The native contract fixture is `tests/fixtures/lua/commerce_components.lua`.
