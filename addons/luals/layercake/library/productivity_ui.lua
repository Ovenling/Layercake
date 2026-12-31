---@meta

---@class Layercake.SpreadsheetAutofillState: Layercake.UiState
---@field title? Layercake.StringValue
---@field header? Layercake.StringValue Heading for the numeric column.
---@field first? Layercake.NumberValue Starting integer.
---@field step? Layercake.NumberValue Signed integer increment.

---@class (exact) Layercake.SpreadsheetAutofillOptions: Layercake.SpreadsheetAutofillState, Layercake.UiSize
---@field rows? integer Total data rows, including both seed values (3–7).

---@class Layercake.DateRangePickerState: Layercake.UiState
---@field month? Layercake.NumberValue Month from 1 through 12.
---@field year? Layercake.NumberValue Year from 1 through 9999.
---@field first_day? Layercake.NumberValue First selected day within the displayed month.
---@field last_day? Layercake.NumberValue Last selected day, inclusive.

---@class (exact) Layercake.DateRangePickerOptions: Layercake.DateRangePickerState, Layercake.UiSize

---@class Layercake.DragToScheduleState: Layercake.UiState
---@field task? Layercake.StringValue
---@field day? Layercake.NumberValue Monday through Wednesday, numbered 1–3.
---@field hour? Layercake.NumberValue Start in half-hour steps from 9 through 13.
---@field hours? Layercake.NumberValue Final length in half-hour steps, at least 1 hour and ending by 14.

---@class (exact) Layercake.DragToScheduleOptions: Layercake.DragToScheduleState, Layercake.UiSize
