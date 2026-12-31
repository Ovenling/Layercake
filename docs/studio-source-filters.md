# Studio source filters

Twelve optical, photographic and signal treatments plus three character and shape
mosaics process existing graphics through `Layercake.fx`. They work on images,
text, shapes and groups, using Vulkan or OpenGL. Software rendering reports an
explicit unsupported-filter error.

```lua
local amount = Layercake.state.tween {
  from=0, to=1, duration=Layercake.seconds(1),
}
local graphic = scene:group {
  x=80, y=80, width=880, height=530,
  effects={Layercake.fx.seven_segment {amount=amount, size=24, change=.6}},
}
graphic:image {x=40, y=40, width=800, height=450, src='graphic.png'}
graphic:set_effect_params(1, {speed=.2})
```

Every numeric parameter accepts reactive values. Shared defaults are `amount=1`,
`phase=0` and `time_offset=0`; other defaults appear below. Amount clamps to 0–1,
and zero bypasses the filter exactly. Motion uses the clock
`phase + (composition_time + time_offset)*speed`, so zero speed freezes automatic
motion and negative speed reverses it. Animate phase directly for manual control.
Repeated and reverse seeks are deterministic; none of these filters stores frame
history. Offset sequence clocks with `time_offset=-sequence_start`.

Phase clamps to ±10,000, speed to ±100, time offset to ±100,000 seconds, and seeds
to 0–65535. Authored angles clamp to ±3600 degrees unless a narrower range appears
below; automatic rotations continue beyond that authored-angle range. Colors
accept `#RRGGBB` or three-number RGB vectors, clamped component-wise to 0–1.
Unknown options, invalid colors, nonnumeric controls and nonfinite values are rejected.

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `chromatic_breath` | `separation=8, radius=0.6, center_x=0.5, center_y=0.5, twist=0.2, speed=0.2` | Radial RGB separation breathes around an authored center. Separation 0–48 px; radius .05–1.5 of the shorter side; centers 0–1; twist −1–1. Separation 0 is an identity. |
| `focus_orbit` | `radius=0.22, feather=0.08, blur=10, orbit=0.25, center_x=0.5, center_y=0.5, speed=0.14` | A moving circle of sharp focus travels over a softly blurred image. Focus radius .04–1 and feather .005–.5 of the shorter side; blur 0–64 px; orbit radius 0–.6; centers 0–1. Blur 0 is an identity. |
| `spherical_wrap` | `radius=0.45, rotation=0, tilt=15, shading=0.6, gloss=0.4, speed=0.12` | The graphic wraps around a lit, rotating sphere. Radius .1–.8 of the shorter side; tilt −80–80 degrees; shading and gloss 0–1. Rotation sets the initial longitude. |
| `cylindrical_wrap` | `radius=0.42, rotation=0, tilt=0, shading=0.6, gloss=0.35, speed=0.14` | The graphic turns around a curved, shaded cylinder. Half-width .1–.7 of the capture width; tilt −80–80 degrees; shading and gloss 0–1. Rotation sets the starting texture offset. |
| `glass_orb` | `radius=0.24, magnify=1.8, refraction=12, gloss=0.55, orbit=0.2, center_x=0.5, center_y=0.5, speed=0.12` | An orbiting magnifying orb refracts the graphic. Radius .05–.8 and orbit 0–.6 of the shorter side; magnification .5–4; refraction 0–48 px; gloss 0–1; centers 0–1. |
| `xray_scan` | `contrast=1.5, edge_strength=1.2, scan=0.5, width=0.12, color={0.3,0.85,1}, speed=0.2` | Cool inverted tones and source contours respond to a passing scan. Contrast .3–3; edge strength 0–4; scan strength 0–1; scan width .02–.5 of capture height; color accepts RGB or hex. |
| `blueprint_scan` | `scale=24, width=1.5, grid=0.25, ink=0.9, color={0.3,0.85,1}, base=0.15, speed=0.18` | Source edges become a glowing technical drawing with a moving grid. Grid scale 6–128 px; edge sampling width .4–5 px; grid, ink and original-image base 0–1; color accepts RGB or hex. |
| `cyanotype` | `exposure=1.2, contrast=1.2, grain=0.15, develop=0.35, tint={0.03,0.2,0.55}, speed=0.15, seed=179` | The image develops into a grainy blue photographic print. Exposure .2–3; contrast .3–3; grain 0–.6; development modulation 0–.8; tint accepts RGB or hex. Grain remains fixed while development moves. |
| `echo_zoom` | `zoom=0.08, echoes=5, decay=0.6, strength=0.8, center_x=0.5, center_y=0.5, speed=0.15` | Sharp source copies spread outward in a breathing zoom trail. Zoom .01–.3 per echo; echoes rounded to 1–8; decay .05–.95; strength 0–3; centers 0–1. Strength 0 is an identity. |
| `echo_rotate` | `angle=6, echoes=5, decay=0.6, strength=0.7, center_x=0.5, center_y=0.5, speed=0.15` | Sharp source copies fan into a rotating echo. Angle −45–45 degrees per echo; echoes rounded to 1–8; decay .05–.95; strength 0–3; centers 0–1. Strength 0 is an identity. |
| `radar_sweep` | `width=0.12, trail=0.6, rings=0.2, detail=1.5, base=0.25, color={0.2,1,0.5}, center_x=0.5, center_y=0.5, speed=0.18` | A rotating beam reveals the source and its contours. Beam width .01–.4 turns; trail .05–1 turns; rings and base 0–1; edge detail 0–5; centers 0–1. Color accepts RGB or hex. |
| `signal_blocks` | `size=24, shift=16, density=0.2, chroma=2, hold=4, speed=0.5, seed=193` | Selected image blocks jump and split color in deterministic bursts. Block size 4–128 px; shift 0–96 px; density 0–1; chroma separation 0–12 px; hold 1–16 updates per clock cycle. Density 0 is an identity. This is a stateless signal-distortion treatment. |
| `seven_segment` | `size=18, thickness=0.1, gap=0.04, brightness=1.3, background=0.08, change=0.7, speed=0.3, seed=199` | Source-colored display digits change with image brightness and time. Digit height 12–64 px, width .65 of height; segment thickness .03–.2 and gap 0–.12 of a digit cell; brightness .2–3; background coverage 0–.5; changing fraction 0–1. Digits update at five clock steps per cycle. |
| `glyph_rain` | `size=14, trail=0.45, density=0.7, brightness=1.4, background=0.1, speed=0.3, seed=211` | Columns of changing characters fall through the source colors. Character height 8–48 px, width .75 of height; trail .08–.9 of capture height; active-column density 0–1; brightness .2–3; background coverage 0–.5. Falling heads and glyph changes use composition time directly. |
| `shape_mosaic` | `size=18, gap=0.15, morph=0.8, spin=0.4, brightness=1.1, speed=0.25, seed=227` | Source-colored tiles morph between circles, squares and triangles. Cell size 8–64 px; gap 0–.6; morph 0–1; spin −2–2 turns per clock cycle; brightness .2–3. Morph 0 selects circles. |

Seven Segment, Glyph Rain, and Shape Mosaic reconstruct the graphic
using source-colored digits, characters, or geometric cells. They can move or replace source
coverage within the capture.

X-ray Scan, Blueprint Scan, Cyanotype and Radar Sweep preserve source alpha
exactly. Chromatic Breath, Echo Zoom and Echo Rotate retain the
original coverage and can add source-derived pixels into transparent padding.
The other filters transform, blur or reconstruct coverage. All output is
premultiplied; empty input remains transparent. Filters run in authored order,
and a single image filtered directly matches the same image inside a filtered
group. `set_effect_params` merges the supplied parameters without resetting
other controls or effects. Unfiltered siblings remain unchanged.

Use explicit dimensions and leave padding inside the capture for displaced
content or light. The capture boundary clips the result. Focus Orbit uses a
bounded 17-sample blur; large radii trade fine detail for cost.
