# Camera aperture

`camera_aperture` is a retained native component available through
`Layercake.components.camera_aperture(parent, options)` or
`parent.add:camera_aperture(options)`. It returns `root`, editable `parts`, and
atomic `set_state`, and supports `with_theme`.

The overlapping blades respond directly to authored state and absolute scene
time, so forward, backward and repeated seeks reproduce the same geometry.
Width and height are fixed values from 180 to 8192 pixels. Placement options
`x`, `y`, `opacity` and `name` remain reactive. Fixed blade counts are captured
at construction; mutating the caller's options table cannot bypass validation.

Captions and readouts use native measured single-line fitting with retained
`label_clip` and `value_clip` handles. Long text shrinks then ellipsizes. Text
must be valid UTF-8 of at most 65536 bytes. Initial options are validated before
allocation; invalid patches preserve the previous view. Colors accept native
color strings, including alpha.

## Options and geometry


Defaults: `width=340`, `height=360`, `blades=8`, `opening=.5`, `rotation=0`,
`twist=28`, `show_outline=false`, and `label='CAMERA IRIS'`. Blade count is a
fixed integer from 5 to 12. Opening is reactive in 0–1; rotation is finite degrees
within ±1e12; twist is -60 to 60 degrees.

Each blade is a circular segment outside one edge of a regular polygon. These
blade regions overlap; their inner edges leave a true polygonal opening. The
blade normals turn by `rotation + twist*(1-opening)`. The opening's apothem is
`inner_radius*.72*opening`, so the normalized maximum leaves visible blades and
the housing. Opening zero closes the aperture completely. Polygon area varies
with the square of this normalized travel; this readout is not an optical f-stop.

`blade_color` (or `color`) defaults to theme alternate surface, `rim_color` to
theme surface, `edge_color` to theme border, and `aperture_color` to theme
background. Set `aperture_color='#00000000'` to reveal content placed beneath
the component through its polygonal window. The housing is a real annular path,
not a filled disk hiding the window. `show_outline` adds an optional native
outline of the exact polygon. Colors, opening, rotation, twist, outline visibility,
and label are reactive.

`parts` contains `aperture`, `blades`, `housing`, `screws`,
`aperture_outline`, `value`, and `label`. Each blade exposes `face` and `shade`;
the face path is the actual occluding geometry. The fixed screws belong to the
housing; this illustration does not model a cam-ring linkage or lens optics.
