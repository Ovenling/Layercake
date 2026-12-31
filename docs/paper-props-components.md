# Paper prop components

`folder_files` is available through `Layercake.components` and every native `add` handle. It works with `{}`. Geometry is native vector artwork; text remains editable, and callback slots support arbitrary native Layercake components.

```lua
local open = Layercake.state.derived(function(ctx)
  return .5 - .5 * math.cos(ctx.time)
end)
local folder = scene.add:folder_files {
  width=520, height=340, progress=open,
  files={{id='brief', label='Project brief', content=function(slot,w,h)
    slot.add:number_display {width=w,height=h,value=open*100,suffix=' ideas'}
  end}},
}
folder.parts.files.brief.content.content.add.charts:bar_chart {
  width=180,height=90,values={{id='one',value=42}},
}
```

The result has `root`, `parts`, `add`, `layout`, and atomic `set_state(patch)`. Callback functions execute once during setup, receive `(native_group,width,height)`, and retain the full bound `add`, `add.charts`, and `add.diagrams` namespaces. Slots clip their content; oversized native children stay within their allocated reading area. Callbacks and slot dimensions are fixed. Callback exceptions are ordinary setup errors.

It accepts `width`/`height` (180–4096), root placement `x`/`y`/`name`/`opacity`, fixed `font_family` (theme family) and `font_size` (roughly 4.7% of the shorter dimension, clamped to 12–128; explicit sizes must be integers in 8–128). Root placement is editable through `root:set`. Text fits its allocated boxes using native font measurement; long labels shrink or ellipsize. An outer clip reserves four pixels within declared bounds. Colors accept native color strings: `paper_color='#f5ecd8'`, `color='#263548'`, `accent` (theme accent). Color and text values may be reactive.

`progress` is an optional reactive 0–1 value. If omitted, pure sequence-local time computes `clamp((ctx.time-start)/duration)` with `start=-.45` seconds and `duration=3` seconds. The early start gives `{}` visible initial content. Explicit progress takes precedence. All state is derived from the requested time, so arbitrary forward, backward and repeated seeks reproduce the same retained nodes. `duration` must be positive; `start` must be finite.

## Folder files

Defaults to 520×340. A tabbed back cover holds fanning document cards while the front cover hinges toward its base. `label='PROJECT FILES'` labels the front. `files` contains 1–8 fixed records `{id,label,subtitle,color,content?}`; defaults provide a brief, research notes and draft. Labels default to IDs, subtitle to empty, paper color to the common paper color. Each optional fixed content callback receives the clipped lower half of its card. Without a callback, four native writing lines are shown.

Parts: `back`, `front`, `front_shade`, `label`, `files[id]={root,paper,label,subtitle,content,lines?}`. Each document's root exposes its pixel-centered rotation anchor at the lower edge, plus the complete editable slot content namespace.

## State and limits

Dimensions, fonts, callbacks, array lengths, IDs and record order are fixed after setup. Arrays must be dense and nonempty. Unknown IDs, sparse/malformed records, invalid colors, nonfinite numbers, out-of-range progress reject before publishing a state change. Initial validation, including native fitting of every built-in label at its actual bounds, runs before attaching native nodes. Text must be valid UTF-8 within the native 65536-byte limit. Scaled fitting bounds are rounded to positive integers before calling the native helper. Failed `set_state` patches restore the previous configuration; they do not partially update parts. Declare topology once and animate existing records. No frame creates or removes nodes.
