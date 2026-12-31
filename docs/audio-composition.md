# Audio composition

Declare `audio` on `Layercake.composition`. A single track or an array of tracks is
accepted. Audio is mixed natively and the same mix powers Preview and export.
No external preparation is required.

## Timed sound effects

Declare built-in effects directly through `scene.sfx` during setup. Each method
accepts one table containing scene-local times in **seconds** plus optional
`volume`, `pan` and (for key press, error, warning and unlock) `variant`. Methods return the same `scene.sfx`
object for chaining. The composition automatically includes these cues in its
Preview and export mix.

```lua
return Layercake.composition {
    setup = function(scene)
        scene.sfx:whoosh { 0.5 }
                 :click { 1.0 }
                 :key_press { 1.3, 1.5, 1.7 }
                 :key_press { 2.0, variant = 'clicky' }
                 :key_press { 2.5, variant = 'linear' }
                 :key_press { 3.0, variant = 'light' }
                 :pop { 3.5, volume = 0.6 }
                 :impact { 4.0, volume = 0.7, pan = -0.2 }
    end,
}
```

| Method | Sound | Length |
| --- | --- | --- |
| `scene.sfx:whoosh { ... }` | Airy transition sweep (Whoosh B) | 0.154 s |
| `scene.sfx:click { ... }` | A single recorded Raspberry mouse click. | 0.189 s |
| `scene.sfx:key_press { ... }` | Clicky key downstroke and release (default) | 0.156 s |
| `scene.sfx:pop { ... }` | Rounded confirmation pop | 0.12 s |
| `scene.sfx:impact { ... }` | Low transition thump | 0.3 s |
| `scene.sfx:notification { ... }` | A quiet, rounded message ping. | 0.382 s |
| `scene.sfx:success { ... }` | Confirmation (default), soft blip, or piano arpeggio. | 0.561 / 2.443 / 0.380 s |
| `scene.sfx:error { ... }` | Soft low tone (default), or compact buzz. | 0.848 / 0.302 s |
| `scene.sfx:warning { ... }` | Short chime (default), or warning beep. | 0.522 / 0.361 s |
| `scene.sfx:toggle { ... }` | A miniature toggle switch flick. | 0.108 s |
| `scene.sfx:snap { ... }` | A close, unpitched human finger snap. | 0.097 s |
| `scene.sfx:tick { ... }` | A short recorded wooden button tick. | 0.085 s |
| `scene.sfx:typewriter { ... }` | A compact typewriter press and release. | 0.275 s |
| `scene.sfx:shutter { ... }` | A recorded camera shutter and its mechanical release. | 0.355 s |
| `scene.sfx:page_turn { ... }` | The rustle of a real paper page. | 0.589 s |
| `scene.sfx:stamp { ... }` | One plastic stamp pressed down and released. | 0.761 s |
| `scene.sfx:lock { ... }` | A short recorded locking mechanism engaging. | 0.398 s |
| `scene.sfx:unlock { ... }` | Real tumbler lock (default), or padlock, opening. | 0.587 / 0.280 s |
| `scene.sfx:coin { ... }` | A single small coin landing on a surface. | 0.352 s |
| `scene.sfx:sparkle { ... }` | A delicate shimmer of recorded chimes. | 1.900 s |
| `scene.sfx:suspense { ... }` | Shiny cymbal buildup (default), cinematic buildup, or reversed harp. | 2.903 / 4.713 / 2.617 s |
| `scene.sfx:rewind { ... }` | A quick vinyl backspin. | 1.302 s |
| `scene.sfx:tape_stop { ... }` | A short tonal cue slowing down to a stop. | 2.000 s |
| `scene.sfx:modem { ... }` | A recorded 56k dial-up connection on an iBook G4. | 17.297 s |

```lua
-- Inside setup(scene), or an edit scene's build(scene):
scene.sfx:notification { 1.0 }
         :success { 3.0 }
         :error { 5.0 }
         :warning { 7.0 }
         :toggle { 9.0 }
         :snap { 13.0 }
         :tick { 15.0 }
         :typewriter { 17.0 }
         :shutter { 19.0 }
         :page_turn { 21.0 }
         :stamp { 23.0 }
         :lock { 25.0 }
         :unlock { 27.0 }
         :coin { 29.0 }
         :sparkle { 31.0 }
         :suspense { 35.0 }
         :rewind { 41.0 }
         :tape_stop { 43.0 }
         :modem { 46.0 }
```

`key_press` variants are `clicky` (default, 0.156 s), `linear` (0.180 s)
and `light` (0.174 s). Error variants are `tone` (default, 0.848 s)
and `buzz` (0.302 s):

```lua
scene.sfx:error { 1.0 } -- tone
         :error { 2.0, variant = 'buzz' }
```

Warning variants are `chime` (default, 0.522 s) and `beep` (0.361 s).
Unlock variants are `tumbler` (default, 0.587 s) and `padlock` (0.280 s).

```lua
scene.sfx:warning { 1.0 } -- chime (default)
         :warning { 2.0, variant = 'beep' }
         :unlock { 3.0 } -- tumbler (default)
         :unlock { 4.0, variant = 'padlock' }
```

Omit `variant` to select the default for that sound. All methods accept any
number of times followed by named options in the same table. An empty table
adds no cues but still validates its options. Unknown options and invalid calls
are rejected atomically.

`volume` is a multiplier, default 1, range 0–16. `pan` ranges from -1 (left) to
1 (right), with 0 centered. Recorded presets preserve their mastered stereo
levels at `volume=1, pan=0`. Equal-power hard panning boosts the retained channel
by 3 dB and mutes the other. Overlapping cues add together.

Success variants are `confirmation` (default), `blip` and `piano`.
Suspense variants are `cymbal` (default), `cinematic` and `harp`.

```lua
scene.sfx:success { 0.5 }
         :success { 1.0, variant = 'blip' }
         :success { 4.0, variant = 'piano' }
         :suspense { 5.0 }
         :suspense { 9.0, variant = 'cinematic' }
         :suspense { 14.0, variant = 'harp' }
```

The scene root, edit scene/stinger stages and nested sequences provide `sfx`.
Their times follow the visual local clock, including edit scene offsets and
sequence `time_origin`. A cue's tail continues across scene boundaries. Cues
before composition time zero are rejected. Define cues during setup/build;
frame callbacks cannot add them, and seeking does not reschedule them.

Whoosh, click, all three key presses and the 19 additional presets are bundled
CC0 recordings; pop and impact use native synthesis. The UI presets use brief
clicks, chimes and tonal feedback. Snap uses a recorded finger snap.
Tape stop edits a credited
piano/kalimba recording into a short slowdown. Modem plays a complete recorded
56k connection on an iBook G4 at its original speed. Rendering needs no Python
or downloads.
See [sound credits](../assets/sounds/CREDITS.md) for sources and edits. The mix
uses deterministic stereo 48 kHz samples in Rust, shared by Preview and export,
including selected frame ranges. Up to 100,000 cues fit within 24 hours.

There is no standalone sound builder or generic sound playback method. The
composition's `audio` property is for existing audio **files**, which mix with
scene SFX automatically. File tracks retain their placement, trimming, looping,
speed, fades and volume callbacks. Music generation APIs are absent.

Place cues in an edit’s root setup to use edit time, or inside a scene to use
that scene’s local time.

## File tracks and timeline controls

```lua
return Layercake.composition {
    audio = {
        {
            src = "music.wav",
            from = 0,
            duration = 1260,
            loop = true,
            volume = 0.25,
            fade_in = 60,
            fade_out = 90,
        },
        {
            src = "voice.wav",
            from = 120,
            duration = 480,
            trim_before = 30,
            trim_after = 510,
            playback_rate = 1.1,
            volume = function(ctx)
                return 0.8 + 0.2 * math.sin(ctx.time * 2)
            end,
        },
    },
    setup = function(scene)
        scene:text { text = "Audio composition", font_size = 64 }
    end,
}
```

All track timing fields use frames at the composition FPS, including source trimming.
Fractional frames are supported; placement is rounded to the nearest audio sample.

| Field | Meaning |
| --- | --- |
| `src` | Audio file, absolute or relative to the composition file. The first audio stream is used. |
| `from` | Start on the composition timeline; default 0. |
| `duration` | Track length on the timeline, exclusive end. Defaults to the remaining requested timeline. Set explicitly for reusable clips, especially fades. |
| `trim_before` | Source frames discarded from the beginning; default 0. |
| `trim_after` | Exclusive source end, before changing speed. Omit to use the source end. Must exceed `trim_before`. |
| `playback_rate` | Positive constant speed multiplier; default 1. Pitch is preserved. |
| `loop` | Repeat the trimmed, speed-adjusted audio until the track ends; default false. |
| `volume` | Non-negative number or function of `ctx`; default 1. |
| `fade_in` | Linear fade-in length in timeline frames; default 0. |
| `fade_out` | Linear fade-out length in timeline frames; default 0. Requires explicit `duration`. |
| `muted` | Skip the track; default false. |

`volume(ctx)` receives `ctx.frame`, `ctx.time` in seconds, and `ctx.fps`.
Frame and time are relative to the track's timeline start, independent of source
trimming, speed and loop repetitions. Native animation helpers may be used here.
Keep callbacks deterministic and independent of the visual update callback:
audio is evaluated separately, once when preparing the mix, not during playback.
Volume is evaluated at frame boundaries and interpolated between them per sample.
Fade gains multiply the volume envelope; overlapping fades multiply each other.

Trimming happens first, followed by speed adjustment, looping, volume/fades,
and placement on the timeline. A non-looping source shorter than its track becomes
silent after its source ends. Overlapping tracks are summed at their authored gain,
without automatic normalization; the final signal is clipped to [-1, 1]. Leave
headroom when combining loud tracks. Output is stereo, 48 kHz.

Preview builds the mix asynchronously on load/reload, then uses it for playback,
pause, seeking and timeline looping. Export range selections crop the same timeline;
they do not restart a track's envelope. `--audio` still overrides composition audio.

Native video export pulls stereo samples in blocks as video packets become
available. The audio encoder and video encoder share one container. Layercake
commits the output only after both encoders have drained and the container
trailer has been written. A failed export preserves an existing destination.

Exports with explicit frame files or a resource manifest validate the full
mix before publishing frames, then rewind the inputs. Set
`LAYERCAKE_DISABLE_AUDIO_OVERLAP=1` to request that preflight on other exports.
The manifest's virtual `memory:composition.wav` entry hashes the interleaved
48 kHz stereo float samples in little-endian order. With `--profile`,
`audioMixOverlapped` indicates that native video export streams the composition
mix without a separate validation pass.

Native video and audio-only exports use FFmpeg libraries for decoding, filters,
sample conversion, encoding and muxing. They require no intermediate soundtrack
or separate video file. Preview still prepares a seekable playback file.

Layercake handles track scheduling, looping, volume evaluation, sound presets
and sample mixing in Rust. Reverse playback, animated speed and live microphone
input are unsupported.
