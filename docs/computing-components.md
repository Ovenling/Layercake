# Profiling component

`Layercake.components.flame_graph(parent, options)` and `scene.add.charts:flame_graph(options)` create native nested profiling spans. They return `root`, stable `parts`, and transactional `set_state(patch)`. Nested content accepts state values; forward and backward seeks are deterministic.

Arrays must be dense. IDs are unique nonempty strings; dimensions, span IDs/order and hierarchy stay fixed. Invalid patches preserve the previous state and handles.

| Builder | Exact input schema/defaults | Stable parts, reactive fields and constraints |
|---|---|---|
| `flame_graph` | `width=720,height=depth*42+28,min=0,max=10,selected_id=nil,spans={...}`. Recursive span `{id,label=id,start,duration,children={...}}`; start/duration are explicit absolute domain units. | `spans[i]` in depth-first order and `by_id[id]` contain `{body,label}`, plus `domain`. 1–128 total spans; at most 24 populated depths. Minimum width 180 and height `depth*25+24`. Reactive start/duration/labels/domain/selection; topology fixed. Domain max>min with finite max−min. Durations finite positive and each start+duration finite; children contained within parent; siblings ordered and nonoverlapping; roots fit domain. selected_id must exist. Width proportional to duration; labels omitted below 28px and clipped to allotted text width. |

Spans are authored presentation data; this component does not collect profiler events.
