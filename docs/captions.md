# Captions

`Layercake.captions` provides native caption parsing, grouping and timed playback.
All caption timestamps use **seconds**, with inclusive starts and exclusive ends.
Text is UTF-8. Inputs must be ordered by start time; overlapping cues are supported.

## SRT files

```lua
local captions = Layercake.captions
local cues = captions.load_srt("subtitles.srt")

return Layercake.composition {
    setup = function(scene)
        scene:captions(cues, {
            x = 80, y = 600, width = 1120, height = 100,
            font_size = 32, color = "#ffffff",
            highlight_color = "#ffd166",
        })
    end,
}
```

Paths resolve relative to the composition file. `parse_srt(text)` parses a string;
`to_srt(cues)` returns SRT text; `save_srt(cues, path)` writes it atomically.
SRT parsing accepts UTF-8 BOMs, CRLF/LF newlines, multiline text, comma or dot
milliseconds, and overlapping cues. Parsed cues are sorted by start time.
Malformed timestamps and reversed intervals produce errors.

SRT text is treated as plain text, with markup escaped during rendering. Export
renumbers cues and rounds to milliseconds. SRT cannot preserve word timing metadata;
exporting and importing again retains cue timing only. Cue text cannot contain
blank lines, which delimit SRT entries.

## Word highlighting

Supply real word timestamps when available:

```lua
local cues = {
    {
        start = 0.2, ["end"] = 1.5,
        text = "Hello world!",
        words = {
            {start = 0.2, ["end"] = 0.7, text = "Hello "},
            {start = 0.7, ["end"] = 1.2, text = "world!"},
        },
    },
}
```

`end` is a Lua keyword, hence the bracket notation. Word text must concatenate
exactly to the cue text, including spaces. Word intervals must lie inside their cue.
The full cue stays visible while its active word changes highlight color. Gaps
between words show the cue with no highlighted word. SRT imports do not invent
word timestamps.

`scene:captions(cues, attributes)` creates a RichText node and updates it automatically.
It works inside sequences, using sequence-local time, and hides itself outside
caption intervals. Visual properties are inline at the node. Configure the node
in `setup`; no stateful playback loop is required.

For manual integration, create a native track once:

```lua
local track = Layercake.captions.track(cues, {highlight_color = "#ffcc00"})
local state = track:at(time)
-- state.text: plain active text
-- state.rich_text: escaped markup for a RichText node
-- state.active: any cue is active
-- state.word_index: active word index, or 0 during gaps / for untimed words
```

The native track copies the input data. Edits to the original table do not modify it.
Overlapping active cues are joined with newlines; `word_index` is the last active
word's index within its cue. Both forward and backward seeking use absolute time.

## Grouping

```lua
local pages = Layercake.captions.group(cues, {
    max_words = 6,
    max_duration = 3,
    max_gap = 0.5,
})
```

These are the defaults. Timed words are grouped into pages while retaining their
original intervals. Without word metadata, whole cues are grouped as timed chunks:
a phrase is highlighted as a phrase, never assigned fabricated per-word timings.
An indivisible chunk longer than a limit stays intact. Overlapping chunks start
separate pages. The word-count limit counts whitespace-separated text units.

## Optional local transcription

Install the native [whisper.cpp CLI](https://github.com/ggml-org/whisper.cpp) and
provide a downloaded model explicitly. No Node, Python, network service, or
automatic model download is required by Layercake.

```lua
local captions = Layercake.captions
local words = captions.transcribe("speech.mp4", {
    model = "models/ggml-base.en.bin",
    language = "en",       -- default: "auto"
    program = "whisper-cli", -- default; an absolute executable path also works
})
local cues = captions.group(words, {max_words = 5})
```

Layercake uses FFmpeg libraries to prepare a mono 16 kHz PCM16 WAV, then invokes whisper.cpp with
SRT output and word splitting (`-osrt -ml 1 -sow`). This is a local subprocess
integration, not a linked Whisper library. Its word/chunk timings are model estimates,
not ground-truth alignment. Empty speech results produce an empty caption list.
Transcription is synchronous and can take time; call it when loading a composition,
not in a per-frame callback. Saving the result as SRT avoids retranscribing, but
loses per-word metadata if the saved cues have been grouped into phrases.
Errors and timeouts are reported through Lua diagnostics. No transcript or model
cache is created automatically. Actual recognition requires the optional executable
and model; the default test suite verifies the adapter with a deterministic fixture.

## Enlarging the active word

Set `active_word_scale = 1.3` on `scene:captions` to make the current word 30%
larger. The default is `1`, which disables enlargement. It can also be passed to
`captions.track` with `font_size` matching the RichText node's base size.
Only timed words/chunks enlarge; cue-only SRT text keeps its normal size.
Enlargement uses text layout, so allow extra height/width for line reflow.

## Raising words as they are spoken

Set `word_animation = "rise"` to start future words slightly dimmed and **16 px
below their normal baseline**. When each word starts, it eases upward and
brightens. The current word uses `highlight_color`; after its timing interval,
it returns to the normal text color and stays raised at full opacity.

```lua
scene:captions(cues, {
    x = 80, y = 600, width = 1120, height = 150,
    font_size = 48, color = "#ffffff", highlight_color = "#ffd166",
    word_animation = "rise",
    rise_distance = 16,
    rise_duration = 0.18,
    unspoken_opacity = 0.6,
})
```

| Option | Default | Meaning |
|---|---|---|
| `word_animation` | `"none"` | `"none"` keeps ordinary highlighting; `"rise"` adds word motion and dimming |
| `rise_distance` | `16` | Initial offset below the baseline, in logical pixels; nonnegative |
| `rise_duration` | `0.18` | Seconds to rise with an ease-out curve; capped to the word's duration; zero snaps |
| `unspoken_opacity` | `0.6` | Future-word opacity, from `0` to `1` |

This mode requires real word/chunk timestamps. Cue-only SRT captions keep their
ordinary appearance. Every word keeps its original position in the line layout,
so raising one word does not move its neighbors or change line breaks. Give the
caption box enough height for the extra 16 px below the last line. Existing
`active_word_scale` remains available and can itself cause text reflow.

The same options work on `Layercake.components.caption_track`, including
`:set_state` updates, and on `Layercake.captions.track`. Native track samples
include `word_spans`: zero-based UTF-16 `start` and `length` in the rendered
RichText, `offset_y` in logical
pixels, and `opacity`. For a manually managed RichText node, apply both
`text = state.rich_text` and `caption_word_spans = state.word_spans`; that metadata
keeps the word transforms attached to the rendered text. Built-in caption nodes
do this automatically. Absolute sampling supports independent frames and reverse
seeking, and captions inside sequences use the sequence's local clock.
