# Workspace and design controls

These [animated interfaces](ui-components.md#ui-2) demonstrate one gesture
on the local scene timeline. Set `progress` to hold a frame, or specify `at`
and `duration` in seconds. The default animation runs from 0.2 to 4.8 seconds.

## 01 Radial menu

`scene.add:radial_menu` opens eight tool sectors around a press, follows
the brush into a size submenu and draws a stroke with the selected tip.

```lua
local menu = scene.add:radial_menu {
    sizes={3, 6, 10, 20}, choice=4, color="#FFB37A",
}
menu:set_state {progress=.56}
```

- Supply two to five integer brush widths in `sizes` at creation, each
  from 1 to 32. The default is `{4, 9, 16, 24}`.
- `choice` selects a one-based submenu entry. It defaults to the third
  entry or the second if there are only two. `color` defaults to the accent.
- The 828 × 474 stage exposes `menu`, `sector_1`, `item_1`, `sample` and
  `pointer` in `parts`.

## 02 Variable font inspector

`scene.add:variable_font_inspector` scrubs three sliders while keeping the
type sample centered and its point size constant.

```lua
local typeface = scene.add:variable_font_inspector {
    family="Inter Variable", text="Orbit", stretch=92,
}
typeface:set_state {weight=750, slant=-12}
```

- Choose the sample `family` and `text` at creation. The default sample
  is “Forma” in Inter Variable. The inspector displays the resolved font
  when the requested family has to be substituted. Text must fit on one line and contain
  at most 60 characters. The shared `font_family` styles the controls.
- Override any slider to hold its value or drive it with a reactive number.
  `weight` (100–900) uses the installed and declared font weights. Families with
  only a few weights can change in steps. `stretch` (60–140 percent) and
  `slant` (−20 to 0 degrees) apply horizontal scale and shear to the sample.
- The 808 × 474 stage exposes `specimen`, `preview`, `knob_1`, `value_1`
  and `pointer`.
