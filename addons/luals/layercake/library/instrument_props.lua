---@meta

---@class (exact) Layercake.InstrumentPlacementState
---@field x? number|Layercake.Value<number>
---@field y? number|Layercake.Value<number>
---@field opacity? number|Layercake.Value<number>
---@field name? string|Layercake.Value<string>

---@class (exact) Layercake.SpeedGaugeRange
---@field from number|Layercake.Value<number> Inclusive lower end inside the gauge domain.
---@field to number|Layercake.Value<number> Must exceed from and lie inside the gauge domain.
---@field color? string|Layercake.Value<string>

---@class (exact) Layercake.SpeedGaugeState: Layercake.InstrumentPlacementState
---@field value? number|Layercake.Value<number> Displayed value in min..max, default min.
---@field min? number|Layercake.Value<number> Default 0.
---@field max? number|Layercake.Value<number> Default 240; must exceed min.
---@field unit? string|Layercake.Value<string> Default km/h; up to 32 characters.
---@field decimals? integer|Layercake.Value<integer> 0..2, default 0.
---@field start_angle? number|Layercake.Value<number> Clockwise degrees from the right; default 135, range -36000..36000.
---@field sweep_angle? number|Layercake.Value<number> Signed sweep; absolute value 15..360, default 270.
---@field ranges? Layercake.SpeedGaugeRange[]|Layercake.Value<Layercake.SpeedGaugeRange[]> Range count stays fixed; maximum 16.
---@field show_labels? boolean|Layercake.Value<boolean> Default true.
---@field show_value? boolean|Layercake.Value<boolean> Default true.
---@field show_unit? boolean|Layercake.Value<boolean> Default true.
---@field show_ranges? boolean|Layercake.Value<boolean> Default true.
---@field face_color? string|Layercake.Value<string>
---@field track_color? string|Layercake.Value<string>
---@field needle_color? string|Layercake.Value<string>
---@field tick_color? string|Layercake.Value<string>
---@field text_color? string|Layercake.Value<string>
---@field muted_color? string|Layercake.Value<string>

---@class (exact) Layercake.SpeedGaugeOptions: Layercake.SpeedGaugeState
---@field ref? string
---@field children? (Layercake.Node<Layercake.Children>|Layercake.Component<Layercake.Children,Layercake.Parts>)[]
---@field width? number Fixed 160..4096, default 320.
---@field height? number Fixed 160..4096, default 280.
---@field major_ticks? integer Fixed 2..25 inclusive marks, default 9.
---@field minor_ticks? integer Fixed 0..8 ticks per major interval, default 3.
---@field font_size? integer Fixed readout font size 8..128; fitted by default.
---@field font_family? string Fixed nonempty font family.
---@field font_weight? integer Fixed 1..1000.

---@class (exact) Layercake.HourglassState: Layercake.InstrumentPlacementState
---@field at? number|Layercake.Value<number> Local start time, default 0; 0..86400 seconds.
---@field duration? number|Layercake.Value<number> Positive duration, default 6; .001..86400 seconds.
---@field progress? number|Layercake.Value<number> Optional manual progress 0..1 overrides the local clock.
---@field sand_color? string|Layercake.Value<string>
---@field glass_color? string|Layercake.Value<string>
---@field frame_color? string|Layercake.Value<string>

---@class (exact) Layercake.HourglassOptions: Layercake.HourglassState
---@field ref? string
---@field children? (Layercake.Node<Layercake.Children>|Layercake.Component<Layercake.Children,Layercake.Parts>)[]
---@field width? number Fixed 80..4096, default 200.
---@field height? number Fixed 120..4096, default 300.

---@class (exact) Layercake.DashedOutlineState: Layercake.InstrumentPlacementState
---@field color? string|Layercake.Value<string> Continuous band color; default theme accent.
---@field dash_color? string|Layercake.Value<string> Inner dash color; automatically light or dark for contrast by default.
---@field stroke_width? number|Layercake.Value<number> Continuous band width, 1..24 pixels, default 10.
---@field dash_width? number|Layercake.Value<number> 0 selects min(3, 40% of the band); otherwise .25..stroke_width-.5 pixels.
---@field dash_length? number|Layercake.Value<number> Fixed dash length 1..256 pixels, default 12; unaffected by perimeter changes.
---@field gap_length? number|Layercake.Value<number> Fixed inner-mark gap 0..256 pixels, default 8; zero is a solid inner stripe.
---@field speed? number|Layercake.Value<number> Signed pixels per local second, -100..100, default 36.
---@field dash_offset? number|Layercake.Value<number> Signed phase offset in pixels, -1000000..1000000, default 0.

---Component options are separate from Layercake.DashedOutlineOptions (the native filter).
---@class (exact) Layercake.DashedOutlineComponentOptions: Layercake.DashedOutlineState
---@field ref? string
---@field children? (Layercake.Node<Layercake.Children>|Layercake.Component<Layercake.Children,Layercake.Parts>)[] Combined visible silhouette; isolated open strokes use their authored centreline.
---@field width? number Fixed capture width 1..4096, default 640.
---@field height? number Fixed capture height 1..4096, default 360.

---@class Layercake.SpeedGaugeParts
---@field content Layercake.Clip
---@field ticks Layercake.Path[]
---@field labels Layercake.Text[]
---@field ranges Layercake.Path[]
---@field face Layercake.Ellipse
---@field track Layercake.Path
---@field needle Layercake.Group
---@field pointer Layercake.Path
---@field hub Layercake.Ellipse
---@field value Layercake.Text
---@field unit Layercake.Text

---@class Layercake.HourglassParts
---@field content Layercake.Clip
---@field frame Layercake.Group
---@field frame_parts Layercake.Rectangle[]
---@field grains Layercake.Ellipse[]
---@field glass_fill Layercake.Path
---@field upper_sand Layercake.Path
---@field lower_sand Layercake.Path
---@field stream Layercake.Path
---@field glass Layercake.Path

---@class Layercake.DashedOutlineParts
---@field content Layercake.Clip

---@class (exact) Layercake.BatteryIndicatorState
---@field charge? number|Layercake.Value<number> Fraction from 0 to 1.
---@field charging? boolean|Layercake.Value<boolean>
---@field color? string|Layercake.Value<string>
---@field inactive_color? string|Layercake.Value<string>

---@class (exact) Layercake.BatteryIndicatorOptions: Layercake.BatteryIndicatorState, Layercake.InstrumentPlacementState, Layercake.AttachmentOptions
---@field width? number Fixed at construction.
---@field height? number Fixed at construction.
---@field segments? integer Fixed segment count from 1 to 32.

---@class Layercake.BatteryIndicatorParts
---@field body Layercake.Rectangle
---@field terminal Layercake.Rectangle
---@field segments Layercake.Rectangle[]
---@field value Layercake.Text
---@field charging Layercake.Path
