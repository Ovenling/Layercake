# Alpha-edge source filters

Four animated filters attach to opacity boundaries in images, text, shapes and
groups. Use `Layercake.fx.burning_fire`, `Layercake.fx.smoke`,
`Layercake.fx.lightning`, or `Layercake.fx.growing_vines`.
Vulkan and OpenGL are supported; software rendering
reports these native filters as unsupported.

[Water Stream](edge-decorations.md) adds a flowing ribbon of water, ripples
and foam along the same opacity contours.

Only alpha changes create emitters. Color edges inside opaque artwork stay
untouched. Internal holes, disconnected pieces, partially transparent contours,
one-pixel details and the physical edges of an opaque image all participate.
Samples beyond the capture are transparent, so a fully opaque image still has
an edge on all four sides.

Fire and smoke rise from the contour. Positive `wind` carries them right;
negative wind carries them left. Fire develops hot yellow-white cores and
cooler translucent tips in uneven ignition clusters. Its tongues stretch and
curl as they rise, with older tips breaking up after their source quiets down.
Smoke's patchy emission forms overlapping puffs that roll, expand and thin out,
with soft depth shading and independently varying density, width and lifetime.
Fire and smoke also share a seeded gust model: a passing wind bends older gas
farther sideways, then fresh emission straightens while the remaining plume
settles. Gusts vary in direction, strength and duration, with quiet gaps.
Growing vines extend curling stems around the contour in uneven clusters.
Leaf counts, sizes, angles and shoot lengths vary between roots, with quiet
stretches between stronger growth and a little leaf movement after maturity.
Lightning fires jagged leaders and tapering
forks, with a bright initial strike, a return stroke and a fading glow.
All four composite over the source and can add
coverage in transparent areas. They never erase source coverage or generate
pixels from an empty source.

## Give outward effects room

Effects render within their capture bounds. A filter applied directly to an
image detects its physical borders, but its outward flames, smoke and glow
stop at that image's capture. Put the image in a larger transparent group to
show the full effect around it:

```lua
local burning = scene:group {
  x=80, y=80, width=840, height=520,
  effects={Layercake.fx.burning_fire {height=50, turbulence=.8}},
}
burning:image {x=60, y=100, width=720, height=380, src='graphic.png'}
burning:set_effect_params(1, {wind=12})
```

Allow at least `height + 2*width` above fire, or `rise + width + spread` above smoke,
plus space for wind and curl to either side. Gusts need up to another
`0.95*height*gust` pixels of horizontal padding for fire, or
`0.95*rise*gust` for smoke. When stacking the filters, add their margins.
Allow `reach + leaf_size + 2*width + 4` around vines. Allow `3.2*reach + width + 8`
around lightning when its branches are enabled. These are conservative starting margins;
capture boundaries always clip output. Padded images keep their own physical
alpha boundaries inside the larger capture.

## Controls

| Filter | Defaults beyond amount/phase/time offset | Behavior and shader bounds |
|---|---|---|
| `burning_fire` | `height=36, width=1.5, turbulence=0.7, wind=0, gust=0.85, gust_frequency=1, gust_duration=1, intensity=1, color={1,0.24,0.025}, core_color={1,0.98,0.86}, seed=853, speed=0.35` | Uneven ignition produces curling orange/yellow tongues, small hot cores and breaking translucent tips. height 4–96 px; width 0.5–4 px; turbulence and gust 0–1; wind −48–48 px; intensity 0–2. |
| `smoke` | `rise=44, width=1.5, spread=14, curl=0.65, wind=0, gust=0.85, gust_frequency=1, gust_duration=1, density=0.75, color={0.58,0.62,0.68}, seed=857, speed=0.22` | Overlapping soft puffs roll upward with varied density and depth, then dissipate into wisps. rise 4–96 px; width 0.5–4 px; spread 2–32 px; curl and gust 0–1; wind −48–48 px; density 0–1.5. |
| `growing_vines` | `growth=1, width=1.6, reach=18, leaf_size=9, density=0.7, curl=0.65, color={0.22,0.58,0.16}, seed=863, speed=0.18` | Stems spread around alpha contours and leaves unfurl. growth, density and curl 0–1; width 0.5–4 px; reach 0–32 px; leaf_size 0–18 px. Zero growth is an identity; zero leaf_size hides leaves; zero density leaves the main stems. |
| `lightning` | `width=1.25, reach=8, branching=0.55, flicker=0.65, glow=0.8, scale=22, intensity=1, color={0.25,0.65,1}, seed=859, speed=0.4, envelope=0` | Bright jagged bursts by default; an optional continuous envelope energizes the full outline. width 0.5–4 px; reach 0–20 px; branching, flicker, glow and envelope 0–1; scale 8–64 px; intensity 0–2. |

`width` controls contour sampling and filament thickness in pixels. Wider values
broaden the emitting rim; soft alpha edges naturally produce softer emission. `height`
and `rise` are maximum upward travel in pixels, while `wind` is horizontal
travel over that distance. `seed` selects a deterministic pattern, clamped to
0–65535. Colors accept `#RRGGBB` or RGB vectors, clamped component-wise to 0–1.
Zero fire/lightning intensity or zero smoke density exactly reproduces the source.
Fire and smoke both expose `color`; fire's `core_color` separately colors its
hot interior and brightest highlights. For example:

```lua
Layercake.fx.burning_fire {color='#287dff', core_color='#d7f2ff'}
Layercake.fx.smoke {color='#b376e0'}
```

`wind` is the steady drift; `gust` sets the strength of the passing wind.
Use `gust=0` to keep the previous fire/smoke motion exactly. The two timing
controls default to `1`, preserving the existing gust animation:

- `gust_frequency`: multiplier for gust cadence. `2` starts gusts twice as often;
  `0.5` doubles the time between them. It does not speed up flames or smoke.
- `gust_duration`: multiplier for each gust's active duration. `0.5` makes brief
  bursts; `2` sustains the wind longer without changing when gusts begin.

Zero or negative values disable gusts; positive values clamp to `0.05`–`4`.
Episodes begin every `5/gust_frequency` effect-clock units, with a seeded delay
of 3–10% of the interval. Gusts last `2`–`2.4` clock units times `gust_duration`,
capped at 85% of the interval so opposing gusts cannot overlap. At high cadence,
old smoke can keep leaning through the shorter quiet gaps. These controls use
the shared effect clock: `speed=0` freezes them, and negative speed reverses
them. At the default fire speed (`0.35`), unit frequency gives an episode roughly
every 14.3 seconds; at the default smoke speed (`0.22`), roughly every 22.7 seconds.

```lua
Layercake.fx.burning_fire {gust=1, gust_frequency=2, gust_duration=.5}
Layercake.fx.smoke {gust=1, gust_frequency=.5, gust_duration=2}
```

To make stacked fire and smoke respond to the same gusts, give both the same
`seed`, `speed`, `phase`, `time_offset`, `gust_frequency` and `gust_duration`.
Their different gas lifetimes still produce different bends.
In lightning's default burst mode, `flicker=0` keeps its active arcs illuminated;
`flicker=1` allows them and their glow to go fully dark between strikes. `branching=0` keeps only
the main leaders. Lightning's hottest cores approach white; fire's hottest
cores approach `core_color`.

### Lightning coverage

```lua
Layercake.fx.lightning {}             -- Existing burst appearance (envelope=0).
Layercake.fx.lightning {envelope=1}    -- Constantly changing lightning on every edge.
```

`envelope=1` keeps the full opacity contour energized, including internal holes
and physical image borders. Its arcs continuously reshape; `flicker` varies
their brightness without switching the outline off. Zero `speed` still freezes
the effect. Values between 0 and 1 blend the two behaviors, and `envelope`
accepts reactive animation or updates through `set_effect_params`.

### Vine growth

Vines reveal once, then keep their mature coverage. Their reveal fraction is
`clamp(0.15 + 0.4*clock, 0, 1)*growth`, where `clock` is the shared clock below.
Use `phase=-0.375` to start from bare artwork. For direct control over growth,
freeze the mature clock and animate `growth`:

```lua
Layercake.fx.growing_vines {
  speed=0, phase=3,
  growth=Layercake.state.tween {
    from=0, to=1, duration=Layercake.seconds(6),
  },
}
```

Shared defaults are `amount=1`, `phase=0`, `time_offset=0`.
Amount clamps to 0–1 and zero exactly bypasses the shader. Motion follows
`phase + (composition_time + time_offset)*speed`: zero speed freezes,
negative speed reverses, and `time_offset=-sequence_start` gives a local clock.
All numeric controls accept reactive values. Parameter updates merge,
filter arrays run in authored order, and group opacity applies once.

Phase clamps to ±10,000, speed to ±100, and time offset to ±100,000 seconds.
Unknown fields, invalid colors and nonfinite numeric values are rejected.
The `smoke` and `lightning` transition constructors remain available under
`Layercake.transitions`.

## Validation

After [building with GPU tests enabled](../README.md#build-and-test),
run the scene and graphics suites with

```sh
devenv shell -- ctest --test-dir build-native -R '^(engine-scenes|engine-gpu)$' --output-on-failure
```

Render tests cover opaque borders, internal holes, narrow details, color-only
edges, controls, clocks, reverse seeks, opacity, empty input, stacking, bypass,
spatial plume variation and lightning's bright-discharge/quiet-interval behavior,
continuous full-contour coverage, envelope clamping and animation.
They also check left/right gust displacement and recovery during calm periods,
gust strength/timing clamps, independent cadence and duration, continuity across
episodes at the fastest cadence, progressive vine growth, growth endpoints, and attachment
to boundaries between two nonzero alpha levels. Long-contour probes check
clustered growth and broad quiet stretches across several seeds.
