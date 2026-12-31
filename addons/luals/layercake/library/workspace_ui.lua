---@meta

---@class Layercake.RadialMenuState: Layercake.UiState
---@field choice? Layercake.NumberValue One-based index in the brush submenu.
---@field color? Layercake.StringValue Ink color. Defaults to the accent.

---@class (exact) Layercake.RadialMenuOptions: Layercake.RadialMenuState, Layercake.UiSize
---@field sizes? integer[] Two to five brush widths, each 1–32.

---@class Layercake.VariableFontInspectorState: Layercake.UiState
---@field weight? Layercake.NumberValue Weight from 100 to 900.
---@field stretch? Layercake.NumberValue Horizontal scale in percent, 60–140.
---@field slant? Layercake.NumberValue Shear angle in degrees, −20 to 0.

---@class (exact) Layercake.VariableFontInspectorOptions: Layercake.VariableFontInspectorState, Layercake.UiSize
---@field text? string One-line type sample.
---@field family? string Font family to preview.
