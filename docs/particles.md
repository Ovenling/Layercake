# Authoring particles

Built-in presets and custom constructors live in `Layercake.particles`.
`Layercake.motion.particles` has been removed. `Layercake.particles.styles` lists
`confetti`, `sparks`, `dust`, `snow`, `trails`, `burst`, `smoke` and `custom`.
The native `Layercake.particles.particle_emitter` API remains available.
Emitter shape constructors live separately under `Layercake.emitter`.

The seven built-in preset trajectories are sampled in Rust, once per field and
time sample. Authoring, reactive parameters, scene timing and reverse seeking
keep the same Lua API.

```lua
scene:particles {
  x=80, y=120, width=640, height=360,
  duration=Layercake.seconds(8),
  style=Layercake.particles.custom {
    count=80, seed='petals', size=24, lifetime=3,
    emission='continuous',
    emitter=Layercake.emitter.line {x=0, y=0, x2=640, y2=0},
    direction=90, spread=15, speed={30,60}, spin={-45,45},
    images={
      {src='petal.png', probability=.8},
      {src='leaf.png', probability=.2},
    },
  },
}
```

The builder accepts a particle `style`, `at` or `cue`, and `duration` directly.
Count is a fixed integer 1–512. Capacity defaults to the initial style's count;
reserve a larger `capacity` if later presets need more slots. The returned Clip
node supports effects and ordinary element motion. Append `:motion` declarations
for repeated events or changing presets. Particle declarations default to four
seconds and expose `particles:start`, `particles:end` and numbered cues.

## Emission and motion

| Option | Default | Meaning |
|---|---|---|
| `count` | 32 | Retained slots; emitted once in burst mode, reused in continuous mode |
| `seed` | `'particles'` | Fixed string or finite number for repeatable random values |
| `size` | 12 | Nominal diameter / maximum image dimension, .1–128 pixels |
| `lifetime` | 2 | Seconds per emission, .05–60 |
| `emission` | `'continuous'` | `'continuous'` or `'burst'` |
| `rate` | `count/lifetime` | Fixed emissions per second, .01–4096; continuous mode only |
| `speed` | 40 | Initial speed, 0–4096 pixels per second |
| `direction` | -90 | Launch angle, -360–360 degrees; -90 is upward |
| `spread` | 0 | Angular half-width, 0–180 degrees |
| `gravity_x`, `gravity_y` | 0 | Acceleration, -4096–4096 pixels per second squared |
| `rotation` | 0 | Initial angle, -360–360 degrees |
| `spin` | 0 | Rotation speed, -4096–4096 degrees per second |
| `scale` | 1 | Initial size multiplier, 0–16 |
| `end_scale` | 1 | Final multiplier relative to initial scale, 0–16 |
| `opacity` | 1 | Initial opacity, 0–1 |
| `fade_in`, `fade_out` | .1 / .3 | Fractions of lifetime used to fade in/out, 0–1; zero disables |
| `colors` | `{'#FFFFFF'}` | Fixed palette for the default circular Path appearance |

Speed, rotation, spin, scale and opacity accept a number or `{minimum,maximum}`.
Numeric controls and range endpoints accept reactive values except fixed count,
seed and rate. Appearance choices, image probabilities and emitter type are fixed.
Unsupported or misspelled options fail explicitly.

Burst mode emits all slots together. Continuous mode spreads births across the
pool and reuses each slot; at high rates the newest emission replaces that slot's
previous particle. Count bounds simultaneous particles, not total emissions.
The first birth is at the declaration start. The field is exactly hidden at and
before its start and at and after its end, including zero-duration declarations.
It also has short fades at the start/end of the overall event.

## Emitter shapes

Set `emitter` with a constructor from `Layercake.emitter`. Each constructor
takes its shape parameters directly and returns a reusable emitter descriptor.
Omitting `emitter` uses a point at the field's center. Coordinates are local to
the particle field. Numeric shape controls can be reactive.

| Constructor | Options and defaults |
|---|---|
| `emitter.point {}` | `x=width/2`, `y=height/2` |
| `emitter.line {}` | First endpoint `x=0,y=height/2`; second `x2=width,y2=height/2` |
| `emitter.box {}` | `x=0,y=0,width=fieldWidth,height=fieldHeight`; uniform interior |
| `emitter.circle {}` | `x=width/2,y=height/2,radius=min(width,height)/2`; uniform disk, or `edge=true` for circumference |
| `emitter.path {path=...}` | Required non-empty native `path`; optional `x=0,y=0` offset; sampled along its length |

Constructor options are copied, including a path emitter's native Path. Particle
styles also copy their emitter descriptor, so later input edits do not change an
existing style. Width, height and radius must be non-negative. Controls that do
not apply to the selected shape are rejected. Plain `{type=...}` emitter tables
are replaced by these constructors.

## Images and probabilities

`images` accepts a dense list of 1–64 source strings or `{src, probability}` records.
Plain strings and records can be mixed in the same list:

```lua
images={
  'spark.png',                         -- default relative probability: 1
  {src='star.png', probability=.5},
  {src='rare.png', probability=.1},
}
```

Probabilities are relative and normalized over the list. Omitted probabilities
are 1; supplied values must be finite in 0–1. A zero entry is never randomly
selected, and the total must be positive. For exact 80%/20% selection, assign
`.8` and `.2` to both entries. Selection is seeded once per emission and remains
stable throughout that particle's life. Repeated/backward seeking selects the
same image. Inputs are copied, including their probabilities.

Images preserve their aspect ratio, are centered on the particle origin and
fit within `size` before scale animation. Sources use ordinary composition asset
resolution, including declared remote assets. Invalid image resources fail during
binding. Without `images` or `create`, custom particles draw colored circles.

## Custom appearance and sampling

Use `create(parent,info)` to define a retained appearance once per reserved slot.
Add ordinary native paths, images, shapes or groups to `parent`. The visual is
centered at `(0,0)` in units where one unit is the nominal particle size:

```lua
local diamonds=Layercake.particles.custom {
  count=32, seed=7, lifetime=3, size=20,
  emitter=Layercake.emitter.circle {radius=80, edge=true}, speed=0,
  create=function(parent,info)
    parent:path {
      data=Layercake.geometry.polyline({0,-.5,.5,0,0,.5,-.5,0},true),
      fill='#65E1C2',
    }
  end,
  sample=function(p)
    return {
      x=p.x+math.sin(p.age*2+p.random('phase',0,math.pi*2))*12,
      scale=p.size*(1+p.progress),
      opacity=math.sin(math.pi*p.progress)^2,
    }
  end,
}
scene:particles {width=640,height=360,style=diamonds}
```

`create` receives fixed `index`, initial `count`, reserved `capacity`, `seed`,
unit `width=1,height=1`, `field_width`, `field_height`, and keyed `random`.
It must add content; it can return a node, but its return value is unused.
Declare the creation function in the field's initial style. Later declarations
can reuse that function, change motion/images, or switch to built-in presets;
a different creation function needs another field. `images` and `create` are
mutually exclusive. Failed factories do not attach a partial field to the scene.

`sample(p)` runs once per active particle per render and returns overrides for
`x`, `y`, `rotation`, `scale`, `scale_x`, `scale_y`, `opacity`, `fill`, and optional
`image_index`. Omitted properties retain the default ballistic motion. Scale is
the final size in pixels. Opacity must remain in 0–1, scale factors non-negative,
and all numbers finite. `image_index` selects a one-based entry from `images`.
`fill` changes the default circle; images and creation-hook visuals retain their
authored paint.

Its context contains `id` (unique emission number), pool `index`, `cycle`,
`count`, `age`, `progress`, `lifetime`, `birth`, `elapsed`, event `duration`,
field `width,height`, nominal `size`, `origin_x,origin_y`, current
`velocity_x,velocity_y`, default transform/opacity/fill, selected `image_index`
and `image` source, and `random(key,min=0,max=1)`. The same key yields the same
value for that emission, regardless of evaluation order.

Sampling must be a pure function of its context and reactive values. Do not
accumulate positions, advance global random state or create nodes in `sample`.
Layercake samples requested scene time directly; it does not replay custom
callbacks or retain simulation checkpoints. The fixed pool never grows during
rendering. The event's global start/end fade applies after custom opacity.
