# Productivity interfaces

These [animated interfaces](ui-components.md#ui-2) simulate gestures in
spreadsheets and calendars. Set `at` and `duration` in seconds or drive
`progress` from 0 to 1 to scrub a gesture. Set `show_cursor=false` to hide
the pointer.

## 03 Spreadsheet autofill

`scene.add:spreadsheet_autofill` (784 × 510) drags the handle of a two-cell
selection down column B. A tooltip previews the last number in the range.
On release, the new cells fill and their bars grow.

```lua
local sheet = scene.add:spreadsheet_autofill {
    title="Printing plan", header="Copies", rows=6, first=80, step=20,
}
```

- `rows` includes the two initial values. Choose 3–7 at creation, default 7.
- `first` and `step` are integers from −999999 to 999999, defaulting to 120
  and 40. Each bar shows magnitude relative to the largest absolute value.
  Negative numbers receive a coral bar.
- Parts include `reference`, `selection`, `handle`, `value_1`, `bar_1` and `preview`.

## 04 Date range picker

`scene.add:date_range_picker` (766 × 470) selects a start day, previews
an inclusive interval across calendar rows and confirms it with Apply.

```lua
local dates = scene.add:date_range_picker {
    year=2028, month=2, first_day=20, last_day=29,
}
```

- Choose `year` from 1–9999 and `month` from 1–12. The calendar uses
  Gregorian leap years and Monday as the first weekday.
- `first_day` and `last_day` must be valid dates in that month, in order.
  They may be equal. The default selection is September 8–18, 2026.
  If omitted, `last_day` is the later of day 18 and `first_day`.
- Parts include `month`, `day_1`, `range_1`, `endpoint_1`, `count` and `apply`.

## 05 Drag to schedule

`scene.add:drag_to_schedule` (870 × 498) moves a task from the unscheduled
list into a three-day planner. The pointer then drags its bottom edge to
change the end time.

```lua
local planner = scene.add:drag_to_schedule {
    task="Edit interview", day=3, hour=9.5, hours=2.5,
}
```

- `day` is 1 for Monday, 2 for Tuesday (default) or 3 for Wednesday.
- `hour` is a start time from 9 through 13. The initial block spans one
  hour. `hours` sets its final length to at least one hour, ending by
  14:00. Both values use half-hour steps. The default start is 10:30.
  The default length is two hours or the time left until 14:00, whichever
  is shorter.
- Parts include `origin`, `destination`, `task`, `block`, `range`, `resize` and `pointer`.
