# Presentation props

Three native builders are available through `Layercake.components.NAME(parent,
options)` and `parent.add:NAME(options)`. They return `{root, parts, set_state}`
and support `with_theme`. Their graphics are retained native shapes and text;
there are no external assets, fonts, images or simulation dependencies.

All builders accept common `x`, `y`, `opacity`, and `name` placement options.
Root placement and opacity remain reactive. Width and height are fixed after
construction; both must be finite values from 100 to 8192 pixels. Structural
options listed below are fixed. Numeric controls, labels and documented colors
accept state values and `set_state` patches. Invalid patches roll back atomically;
invalid constructors validate before attaching native nodes. Progress controls
are finite numbers in 0–1 and reject values outside that range. Progress has no
implicit playback history: animate it with state, reverse it, or sample it in any
frame order. Color options accept the same colors as native text math colors.
Construction styles such as the theme palette remain directly editable through
native part handles. Long labels are the author's responsibility; choose strings
that fit the declared component dimensions.


## film_countdown

Defaults: `width=300`, `height=300`, `from=5`, `start=0`, `duration=1`,
`label='PICTURE START'`, and `color=theme.accent`. `from` is an integer from 0 to
99; `duration` is strictly positive seconds per count; `start` is finite scene
seconds. The default number is `max(0, from-floor(max(0,time-start)/duration))`.
Its radial wipe covers the current count interval, then resets; it remains empty
when the countdown reaches zero. Before `start`, the first count is held with an
empty wipe.

Optional integer `value` (0–99) overrides the displayed number. Optional
`progress` independently controls the radial wipe. These controls make the film
leader useful for externally driven counts and static graphics as well as the
default timed countdown. `face_color` is a construction color defaulting to the
theme surface. `parts` contains `face`, `wipe`, `rings`, `horizontal`, `vertical`,
`number`, and `label`.



## award_rosette

Defaults: `width=300`, `height=330`, `pleats=20`, `progress=1`, `label='1ST'`,
`subtitle='OUTSTANDING'`, `color=theme.accent`. `pleats` is a fixed integer from
8 to 48. The alternating pleat faces, two swallowtail ribbons, center ring and
editable labels form the award. `progress` controls an opacity/scale reveal of
the complete medal group, from hidden at 0 to its exact authored size at 1.
`parts` contains `medal`, `ribbons`, `pleats`, `ring`, `label`, and `subtitle`.


## flip_calendar

Defaults: `width=280`, `height=300`, `from_day=21`, `to_day=22`,
`month='OCTOBER'`, `year='2026'`, `progress=0`. Days are integers from 1 to 31;
month and year are labels, not a date validator. Both dates are native shaped
paths using the theme font, the same weight (700), and the same font size. Their
actual ink rectangles are centered horizontally and vertically in the paper area
below the header; font line boxes do not influence date placement.

`progress` rotates the old leaf and its day around the top paper hinge. The leaf
renders in front of the header, labels, rings, and perforations. After progress
.55 it detaches and moves upward along a smooth deterministic path; after .75 it
also fades. At 1 it is fully absent, including its shading, leaving the centered
target date and header clean. The back of the outgoing page is blank after its
face turns away. The outer clip bounds all departing geometry. This is an
authored tear-calendar leaf, not an inferred multi-page book.

`parts` contains `clip`, `body`, `day`, `page`, `face`, `old_day`, `shade`,
`header`, `month`, `year`, `rings`, and `perforations`. `day` and `old_day` are
native Path nodes; change date text through `set_state {to_day=...,from_day=...}`.
Paper uses warm cream, dark date ink, and a theme accent header. Date geometry is
cached for the bounded set of 31 possible day numbers.
