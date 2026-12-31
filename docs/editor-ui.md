# Editor UI

Both components support `progress` from 0 to 1 or local `at` and
`duration` in seconds. By default each demonstration starts at 0.2 seconds
and lasts 4.6 seconds. `width` and `height` scale the drawing uniformly and
center it. Set `show_cursor=false` to hide the pointer. Use `accent` and a
component theme to coordinate colors with a scene.

## 05 Collaborative cursors

`scene.add:collaborative_cursors` (864 × 486) shows participants moving,
selecting regions and leaving comments. The default includes an illustrated
postcard. For an overlay, place the component above your artwork at the
same position and size.

```lua
local people = scene.add:collaborative_cursors {
    width=1280, height=720, overlay=true,
    cursors={
        {name="Eli", from={.1,.8}, to={.45,.5},
         selection={.16,.24,.28,.24}, color="#B68BFF"},
        {name="Aya", from={.9,.75}, to={.74,.45},
         at=.18, duration=.75, comment="Ready to ship!"},
    },
}
people:set_state {progress=.85}
```

- `overlay` and the cursor count are fixed at creation. Supply one to six
  cursors with a nonempty `name` and `from` and `to` points. The default
  cursor color is the accent. Optional `selection` rectangles use
  `{left, top, width, height}`. Both points and rectangles use fractions
  of the design canvas, measured from the top left.
- Each cursor's `at` and `duration` are fractions of the component's
  progress. The interval must fit inside 0–1. By default a cursor starts
  at 0 and uses the entire remaining interval. `comment` appears as the
  pointer comes to rest. Individual cursor fields accept reactive values.
- Parts include `cursor_1`, `tag_1`, `selection_1` and `comment_1`.

## 06 Video timeline

`scene.add:video_timeline` (912 × 444) draws a time ruler, an animated
playhead and up to four tracks. A trim handle moves the end of a clip
toward a target. The frame strips are vector illustrations. Supply audio
samples to draw a specific waveform.

```lua
local edit = scene.add:video_timeline {
    length=10, trim_track=1, trim_clip=1, trim_to=5.94, snap=true,
    tracks={
        {kind="video", name="Camera", clips={
            {name="Intro", start=0, duration=4},
            {name="Close-up", start=6, duration=4, color="#FFAD72"},
        }},
        {kind="audio", name="Score", clips={
            {name="Piano", start=0, duration=10, samples={.2,.7,.6,1,.5,.35}},
        }},
    },
}
edit:set_state {playhead=6}
```

- `length` is the visible time in seconds (0.25–86400, default 12).
  Each track has a `name`, a `kind` of `title`, `video` or `audio` and
  one to eight nonoverlapping clips in time order. Give each clip a
  `name`, `start` and `duration` in seconds and optionally a `color`.
  Clip durations must cover at least 26 of the ruler's 716 design units.
  Optional `samples` arrays contain 1–512 numbers from −1 to 1.
- `tracks`, `length`, `trim_track` and `trim_clip` are fixed at creation.
  A custom timeline selects its first clip by default. Track and clip
  numbers are one-based. `trim_to` is an absolute end time in seconds,
  bounded by the next clip and the minimum width. A custom clip keeps
  its duration when no target is provided.
- `snap` defaults to true. The trim snaps to the nearest clip edge
  within 11 design units across all tracks. A guide marks alignment.
  `playhead` overrides the automatic sweep with a position in seconds.
- Parts include `clip_1_1`, `trim_handle`, `snap_guide`, `playhead` and
  `timecode`.
