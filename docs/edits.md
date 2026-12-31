# Edits

`Layercake.edit` arranges authored scenes and stingers in one array. It returns
a composition, so a `.motion.lua` file can return the edit directly. Scene
durations and stinger cut points are in seconds; `fps` converts the summed scene
duration to the composition's frame count.

For reusable scene transitions, see
[Edit transitions](transitions.md).

```lua
local intro = {
  name = "Intro", duration = 2.5,
  build = function(stage)
    local title = stage:text {text = "Hello", x = 80, y = 80,
                              width = 800, height = 100, font_size = 80}
    stage:on_frame(function(ctx)
      title:set {opacity = Layercake.animation.progress(ctx.time, 0, .5)}
    end)
  end,
}
local demo = {
  name = "Demo", duration = 3,
  build = function(stage)
    stage:rectangle {width = 1920, height = 1080, fill = "#131d2a"}
  end,
}
local sweep = {
  name = "Sweep", kind = "stinger", duration = .8, cut_at = .4,
  build = function(stage)
    local panel = stage:rectangle {
      x = -1920, width = 1920, height = 1080, fill = "#ef476f",
    }
    stage:on_frame(function(ctx)
      panel:set {x = -1920 + 4800 * ctx.time}
    end)
  end,
}

local edit = Layercake.edit {
  fps = 60,
  scenes = {intro, sweep, demo},
}
return edit
```

The `intro` scene runs from 0 to 2.5 seconds and `demo` from 2.5 to 5.5.
The sweep starts at 2.1, covers the scene cut at 2.5, and ends at 2.9.
Stingers overlay the adjacent scenes and add no time to the edit. Their nodes
render above both scenes. A stinger must be between two regular scenes, begin
within the preceding scene, and end within the following scene. A regular scene
used as a bumper *does* add its duration.

Preview divides the seek bar at the arranged scene boundaries. Each section
uses its scene's duration; a stinger appears as a hatched span across the cut,
within the neighboring scene sections. A hard cut remains a narrow gap. These
sections come from `Layercake.edit` timing, so ordinary sequences and arbitrary
visual changes do not create inferred scene boundaries.

Replace a scene stinger's `build` with `src = "transition.mov"` to use a video
stinger. Its playable duration is inferred from the source, trimming, and speed
unless `duration` is supplied. Video
stingers accept `x`, `y`, `width`, `height`, trimming, playback rate, and embedded
audio controls from [`scene:video`](video-composition.md). Remote sources must
also be listed in the edit's `assets`, like any other remote composition asset.

A regular scene can also use `{name = "Clip", src = "clip.mp4", duration = 3}`
instead of `build(stage)`. The video starts at that scene's cut. During a simple
transition, its first or last frame holds across the overlapping visibility
span while its embedded audio keeps the scene's original timeline placement.

Scene definitions are reusable tables. `edit:arrange {demo, sweep, intro}` or
`edit:arrange {"Demo", "Sweep", "Intro"}` replaces the order without rebuilding
the definitions. `edit:move("Demo", 1)` moves one entry to a one-based position.
Each named entry must have a unique name, and every arrangement must contain
each declared entry once. Arrange the edit before returning it from the Lua file;
the scene tree is created on the first render. A stinger remains at its explicit
position in the array when another scene moves.

`build(stage, inputs)` runs once during setup. The stage is a sequence, so `stage:on_frame`
gets local `ctx.time` and `ctx.frame`; returning a frame function from `build`
also registers it on that stage. `setup(root, inputs)` may return a parent node for the
edit's scenes and an optional frame callback. `overlay(parent, inputs)` adds content
above the scenes but below stingers. `on_frame(ctx)` runs before sequence
callbacks and receives `ctx.edit_scene` and `ctx.edit_scene_time` for the active
regular scene. The edit computes `duration_in_frames` automatically; its total
duration must align with whole frames at the declared `fps`.

## Scene cues and property tracks

Declare named moments on a stage, then attach property tracks to nodes:

```lua
build = function(stage)
  stage:cue {name="headline", at=Layercake.seconds(.5)}
  local title = stage:text {text = "Hello", x = 40, y = 160}
  stage:animate(title, {
    y = {
      {at = "headline", value = 220},
      {at = {cue = "headline", offset = .65}, value = 160, easing = "out_cubic"},
    },
    opacity = {
      {at = "headline", value = 0},
      {at = {cue = "headline", offset = .65}, value = 1, easing = "out_cubic"},
    },
  })
end
```

Cue times are in seconds relative to the stage. A keyframe's `at` can be a
number, a cue name, or `{cue = "name", offset = seconds}`. Moving the cue
retimes every referenced keyframe. Cue names are local to a stage; Preview
shows them on a continuous line below the seek ruler. Click a cue name or
marker to jump to that moment, or focus the lane and use the left and right
arrow keys to move between cues. Cues at the same frame share a count marker;
click it to choose a name. Keyframe times must increase. Finite numeric
values interpolate using the easing on the ending keyframe, or linearly by
default. Use `easing = "hold"` for a step change. String and boolean values
always hold until the next keyframe. Tracks hold their first and last values
outside the keyframe range and sample directly from scene time on every seek.

When a composition has audio, Preview can suggest cue points from beats and
sharp audio onsets. Use the **Cues / Audio suggestions** switch below the Play
button to choose which markers occupy the lane; scene sections remain visible in
either mode. Click an audio marker to seek, focus the lane and press Alt+Left or Alt+Right to
browse suggestions, or right-click a marker to copy its time in seconds or its
progress within the containing scene as a Lua-ready fraction (`0.25` for
`at = 0.25`). Scene intervals include their start
and exclude their end, so a cue at a cut belongs to the following scene. Without
separate scene sections, progress uses the whole composition duration. These
are suggestions only: copy a useful time into a stage's `cues` table to name
and use it in property tracks. Preview analyzes the mixed soundtrack once per
audio render and caches the result by audio content and analysis settings in
the application cache directory.

For procedural values, use `{sample = function(time, ctx) ... end}` as a
property track. `time` is local to the stage. The function can return text,
colors, path data, or a finite number. A `visible` track accepts booleans and
calls `node:show()` for you. For example:

```lua
stage:animate(label, {
  text = {{at = 0, value = "Searching"}, {at = 1, value = "Found"}},
  visible = {{at = 0, value = true}, {at = 2, value = false}},
  rotation = {sample = function(time) return math.sin(time * 2) * 8 end},
})
```

### Ordered action chains

Use `stage:chain(steps, {at = ...})` when animations depend on the preceding
step's finish. Each named step has a duration and an optional
`action(step)` function. Layercake calls the actions once during scene setup;
each receives `{start, duration, finish}` in stage-local seconds to use when
declaring tracks or entrances. The step names also appear as Preview cues.
`delay` offsets a step from the preceding step's finish: positive values add a
gap, and negative values overlap the actions.

```lua
stage:chain({
  {name = "type_query", duration = typing_duration, action = function(step)
    stage:animate(query, {text = {sample = function(time)
      return Layercake.text.typewriter("Layercake", time,
        {start = step.start, duration = step.duration})
    end}})
  end},
  {name = "reveal_results", delay = .25, duration = .4, action = function(step)
    stage:enter(results, {at = step.start, duration = step.duration,
                          from = {opacity = 0}})
  end},
  {name = "move_cursor", delay = -.15, duration = .5, action = function(step)
    stage:animate(cursor, {x = {
      {at = step.start, value = 0},
      {at = step.finish, value = 100},
    }})
  end},
}, {at = .5})
```

Changing `typing_duration` moves both later steps while retaining the gap and
overlap. The first step's delay is relative to the chain's `at` time; omitted
delays are zero. `at` accepts a local time, cue name, or cue-plus-offset table,
and defaults to zero. Steps must start at or after zero and finish within the
stage. The returned timeline supports `chain:cue("move_cursor")` and
`chain.finish` (the latest step finish). A step may have zero
duration for an instantaneous event or omit `action` for a timed pause. Steps
must fit inside their stage and cannot reuse an existing cue name. Since actions
declare animations during setup, frame evaluation stays deterministic for
forward and reverse seeks.

### Cue-aware entrances and exits

Use one declaration for a node's coordinated entrance or exit. `at` accepts the
same local time, cue name, or cue-plus-offset value as a keyframe:

```lua
stage:cue {name="headline", at=Layercake.seconds(.5)}
stage:cue {name="leave", at=Layercake.seconds(2.4)}
local title = stage:text {text = "Hello", y = 160}
stage:enter(title, {
  at = "headline", duration = .65,
  from = {y = 220, opacity = 0},
})
stage:exit(title, {
  at = "leave", duration = .4,
  to = {y = 130, opacity = 0},
})
```

Unspecified endpoints use the node's authored numeric properties. Common
transform defaults such as `y = 0`, `scale = 1`, and `opacity = 1` apply when a
property was not authored. Duration defaults to `.65` seconds. Entrances use
`out_cubic` easing and exits use `in_cubic`; pass `easing` to override either.
`index` and `stagger` offset the start for a series of nodes. Declarations may
appear in either order; overlapping transitions on the same property are
rejected. These tracks hold their values outside the transition and support
reverse seeks. The older `node:entrance(time, options)` and
`node:exit(time, options)` frame methods remain available.
