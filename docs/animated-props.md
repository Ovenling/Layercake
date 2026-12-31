# Animated props

Three reusable native components: `poker_chip_stacks`,
`balloon_cluster`, and `megaphone`.

```lua
local chips = scene.add:poker_chip_stacks {
  x = 120, y = 80, width = 640, height = 400,
  at = 0.5, duration = 6,
}
chips:set_state {progress = 0.75} -- deterministic pose, including reverse seeks
```

Use `scene.add`, themed factories or `Layercake.components.<name>(parent, options)`.
Every builder returns `root`, `parts`, `layout`, `add` and `set_state`. Native parts
remain editable; component-owned animated properties update when its state changes.

## Shared controls

Mutable `x`, `y`, `opacity`, `name`, `at` (default .5 seconds), `duration` (default 6)
and `progress` (0..1) follow the enclosing sequence's clock. `progress` overrides
timing; otherwise the component holds its final pose after `duration`. Durations
must be positive, up to 86400 seconds. No audio or network access occurs.

Canvas dimensions (default 640×400, min 240×200, max 4096 each), fonts and structural
arrays are fixed at construction. Font controls: `font_family`, `font_size` (8..128,
responsive default) and `font_weight` (1..1000, default 600). Text fits its available
space. `seed`, where supported, is a mutable integer 0..2147483646, default 17.

`set_state` rejects invalid changes atomically. Unknown fields, invalid colors,
nonfinite numbers and malformed records fail before attaching component nodes.
Schedule records need unique nonempty `id` values, and times are relative to `at`.

## poker_chip_stacks

- Fixed `stacks`: 1..5 `{id, count, value, color?, label?}` records. Counts 0..12, total 1..48 chips; numeric values 0..1000000. Default stacks: 1×3, 5×5, 25×4, 100×6, 500×3.
- Values 1, 5, 10, 25, 50, 100, 500, 1000, 5000, 10000 have distinct built-in colors. Other values use slate; `color` overrides any preset. Exact thousands print compactly (`1K`, `5K`, `10K`); `label` overrides face text, including an empty label.
- Fixed `mode='stack'|'transfer'|'scatter'` default stack; `from=1`, `to=2` are stack indices, distinct for transfer; `transfer_count=2` integer 1..12, no more than the source count.
- Mutable `spread=1` in 0..1; `stagger=min(.12,duration*.3/max(1,chip_count-1))` seconds 0...5, with stagger*(chip_count−1)≤duration*.6; `seed`.
- Colors: `edge_color='#26384a'`, `stripe_color='#f4ead5'`; optional `text_color` overrides automatically contrasting ink.
- Parts: `chips[].{id,root,side,face,ring,stripes[6],label}`, `shadows[]`. Layout: `chip_count`, `stack_count`, `initial_destinations[]` contains construction-time final x,y for each chip; it stays fixed when mutable spread/seed changes. Transfer starts at duration*.2, finishes by duration*.8, preserves IDs/counts and appends the source's top chips above the destination.

```lua
scene.add:poker_chip_stacks {
  stacks = {
    {id = 'small', count = 4, value = 1},
    {id = 'high', count = 3, value = 5000},
    {id = 'custom', count = 2, value = 2.5, label = 'VIP', color = '#a6c5a2'},
  },
}
```

## balloon_cluster
- Fixed `balloons`: 1..8 `{id:string,color:color,message:string,inflate_at:number[0,duration],pop_at:nil|number[0,duration]}`. Default3 balloons coral '#ef8295' 'JOY' inflate0 popnil; blue '#7abbe0' 'UP' inflate duration*.04 pop duration*.72; gold '#edc975' '!' inflate duration*.08 popnil. pop must >= inflate_at+inflate_duration.
- Mutable `inflate_duration=min(.8,duration*.14)` (0,duration], `bob=1` [0,2], `string_color='#a7b7ca'`, `text_color='#fffaf1'`, `seed`.
- Parts: `balloons[].{id,root,body,shine,knot,string,message,fragments[8]}`; layout `balloon_count`. Pops shrink body over .12s, fade/hide strings, expand/fade retained fragments over .45s.

## megaphone

Announcements sit close to the speaker's rim, vertically centered on its mouth.
The responsive default font is larger; long text fits the remaining width.

- Mutable `direction='right'|'left'` default right. Horn and waves mirror, while text remains readable and aligns toward the speaker.
- Fixed `messages`: 1..12 `{id,at,text?}` records, strictly increasing times. Default 0 'HEY!', duration*.33 'LISTEN', duration*.66 'LET’S GO'. Text defaults empty.
- Fixed `wave_count=5` integer 1..12. Mutable `burst_duration=min(.9,duration*.15)` positive seconds through duration; every message's at+burst_duration must fit duration. `wave_rate=2` in .1..8, `shake=.5` in 0..1.
- Colors: `body_color='#e1ab68'`, `horn_color='#f2d5a0'`, `handle_color='#667f9d'`, `wave_color='#85cfdf'`, `text_color=theme.foreground`.
- Parts: `body`, `horn`, `rim`, `mouth`, `rear`, `handle`, `button`, `waves[]`, `messages[]`; layout `message_count`.

```lua
scene.add:megaphone {
  direction = 'left',
  burst_duration = 1.3,
  messages = {{id = 'news', at = 1, text = 'BIG NEWS'}},
}
```
