# Presentation components

These native retained components use the active Layercake theme. Create them with `Layercake.components.<name>(scene, options)` (or their matching collection namespace). Each returns `{root, parts}` and `component:set_state(patch)`. Numeric content and nested records can contain Layercake states/derived states. Sampling is a pure function of composition time, so backward seeking restores the same native properties. These components do not read wall time.

Widths/heights and capacities are construction options; attempts to change them fail. All arrays must be dense. Record IDs are nonempty unique strings, and record count/order/IDs remain fixed. `set_state` validates the entire resolved patch before exposing it; rejected patches preserve the previous source and retained node handles. Theme, x/y, names, font styles and background colors are construction styling. Reactive fields listed below update retained nodes.

| Builder | Schema and defaults | Stable parts and limits |
| --- | --- | --- |
| `metric_card` | `width=320,height=190,title='Metric',value=0,delta=0,trend={},suffix='',delta_suffix='%',delta_decimals=1,max_points=64`. Numeric format options (`prefix`, `suffix`, `decimals`, etc.) apply to value; suffix is emitted exactly once. | `background,title,value,delta,trend` (native path). Minimum 160×144, reserving separate rows for the value, delta and trend; max_points integer 2–256. Trend samples and the nonempty trend max−min span must be finite; delta/value finite. Reactive title/value/delta/trend/format/suffix fields. A flat trend is drawn along its baseline; an empty trend is hidden. |
| `poll_results` | `width=480,height=#options*64+12,options={...},selected=nil`; option `{id,label=id,votes=0}`. | `options[i]` and `by_id[id]` contain `selection,track,bar,label,value`. 1–12 fixed options, minimum width 180 and 40px per option. Nonnegative finite votes normalize with a maximum-scaled sum to avoid overflowing large totals; all-zero votes produce zero bars/percentages. Reactive options and selected; selected must be a declared ID. Vote totals and percentages round to at most two decimal places, omitting trailing zeros. Totals of one million or more use compact scientific notation with at most two mantissa decimals. |
| `scoreboard` | `width=560,height=220,teams={...},period='PERIOD 1',clock=0`; exactly two team records `{id,label=id,score=0}`. | `background,teams[i],by_id[id],period,clock`; team parts `label,score`. Minimum 240×150. Scores nonnegative finite integers. Authored clock seconds 0≤clock<360000 displayed as minutes:seconds (floored). Reactive scores/labels/period/clock. |

```lua
local card = Layercake.components.metric_card(scene, {
  title='Revenue', value=Layercake.state.tween{
    from=12000,to=18000,duration=Layercake.seconds(2)},
  prefix='$',decimals=0,delta=14,trend={2,3,2,6,9}
})
card:set_state{delta=18}
-- card.parts.value is the same native text node after each patch.
```

Long labels stay within their declared text rectangles; layouts do not automatically add rows or resize to fit content. Scoreboard clocks are authored presentation content.
