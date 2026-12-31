---@meta

---@class (exact) Layercake.AnimatedObjectState
---@field x? Layercake.NumberValue
---@field y? Layercake.NumberValue
---@field opacity? Layercake.NumberValue
---@field name? Layercake.StringValue
---@field accent? Layercake.StringValue Accent color, defaults to the component theme.
---@field value? Layercake.NumberValue Object-specific control from 0 to 1.
---@field speed? Layercake.NumberValue Signed motion rate in cycles per second. Use 0 for a still.
---@field time_offset? Layercake.NumberValue Local time offset in seconds.
---@field phase? Layercake.NumberValue Additional motion offset in cycles.
---@field label? Layercake.StringValue Optional short text on objects with a printed label.

---@class (exact) Layercake.AnimatedObjectOptions: Layercake.AnimatedObjectState
---@field width? number Fixed width (64–4096, default 640).
---@field height? number Fixed height (36–4096, default 360).
---@field font_family? string Fixed typeface for labels.
---@field ref? string
---@field children? (Layercake.Node<Layercake.Children>|Layercake.Component<Layercake.Children,Layercake.Parts>)[]
