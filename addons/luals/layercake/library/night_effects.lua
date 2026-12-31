---@meta

---@class Layercake.NightEffectPosition
---@field x? number Left position in pixels.
---@field y? number Top position in pixels.
---@field opacity? number Opacity from 0 to 1.
---@field name? string Layer name.

---@class Layercake.NightEffectSize: Layercake.AttachmentOptions
---@field width? number Layout width in pixels.
---@field height? number Layout height in pixels.

---@class Layercake.NightEffectPlacement: Layercake.NightEffectPosition, Layercake.NightEffectSize

---@class Layercake.RetainedNightEffectSize: Layercake.AttachmentOptions
---@field width? Layercake.NumberValue Resolved when mounted and fixed for the life of the component.
---@field height? Layercake.NumberValue Resolved when mounted and fixed for the life of the component.

---@class Layercake.RetainedNightEffectPosition
---@field x? number|Layercake.Value<number>
---@field y? number|Layercake.Value<number>
---@field opacity? number|Layercake.Value<number>
---@field name? string|Layercake.Value<string>

---@class Layercake.NightTypeStyle
---@field font_family? string
---@field font_size? integer
---@field font_weight? integer
---@field font_style? 'normal'|'italic'|'oblique'
---@field font_stretch? integer
---@field letter_spacing? number
---@field color? string

---@class Layercake.NightTypeOptions: Layercake.NightEffectPlacement, Layercake.NightTypeStyle
---@field layer_id? string Explicit layer ID.
---@field start? number Scene-local start in seconds.

---@class Layercake.CaptionRelayChunk: Layercake.NightTypeStyle
---@field text string
---@field at? number Seconds after the component start.
---@field duration? number Entrance duration in seconds.

---@class Layercake.CaptionRelayOptions: Layercake.NightTypeOptions
---@field chunks? (string|Layercake.CaptionRelayChunk)[]
---@field stagger? number Default cue interval in seconds.
---@field duration? number Default entrance duration in seconds.
---@field gap? number Spacing in pixels before fitting.

---@class Layercake.LyricDuetOptions: Layercake.NightTypeOptions
---@field upper? string
---@field lower? string
---@field upper_style? Layercake.NightTypeStyle
---@field lower_style? Layercake.NightTypeStyle
---@field delay? number Seconds before the lower entrance.
---@field duration? number Entrance duration in seconds.
---@field travel? number Slide distance in pixels.
---@field pulse_color? string

---@class Layercake.StarPunctuationOptions: Layercake.NightTypeOptions
---@field text? string
---@field sparkles? integer Number of flanking stars.
---@field sparkle_size? number Star size in pixels.
---@field sparkle_color? string
---@field period? number Cycle duration in seconds.

---@class Layercake.LyricHandoffOptions: Layercake.NightTypeOptions
---@field outgoing? string
---@field incoming? string
---@field outgoing_style? Layercake.NightTypeStyle
---@field incoming_style? Layercake.NightTypeStyle
---@field duration? number Exchange duration in seconds.
---@field gap? number Distance between the phrases in pixels.

---@class Layercake.DefocusExitOptions: Layercake.NightTypeOptions
---@field text? string
---@field direction? 'left'|'right'
---@field amount? number Maximum travel in pixels.
---@field duration? number Exit duration in seconds.
---@field ghosts? integer Number of exposures.
---@field ghost_color? string

---@class Layercake.SyllableStutterOptions: Layercake.NightTypeOptions
---@field prefix? string
---@field suffix? string
---@field pulses? integer Number of prefix repetitions.
---@field interval? number Seconds between pulses.
---@field duty? number Visible fraction of each pulse.

---@class Layercake.CreditLockupLine: Layercake.NightTypeStyle
---@field text string

---@class Layercake.CreditLockupOptions: Layercake.NightTypeOptions
---@field lines? (string|Layercake.CreditLockupLine)[] Exactly three title lines.
---@field upper_credit? string
---@field lower_credit? string
---@field credit_style? Layercake.NightTypeStyle
---@field stagger? number Seconds between entrances.
---@field duration? number Seconds for each entrance.

---@class Layercake.DrivingEffectState: Layercake.RetainedNightEffectPosition
---@field speed? number|Layercake.Value<number> Signed motion speed. Zero freezes motion.
---@field phase? number|Layercake.Value<number> Initial cycle offset from 0 to 1.

---@class Layercake.PerspectiveDrivingState: Layercake.DrivingEffectState
---@field horizon? number|Layercake.Value<number> Normalized vertical vanishing point from .15 to .85.
---@field vanishing_x? number|Layercake.Value<number> Normalized horizontal vanishing point from .15 to .85.

---@class Layercake.NeonCityState: Layercake.PerspectiveDrivingState
---@field rows? integer|Layercake.Value<integer> Window rows, 1 to 10.
---@field columns? integer|Layercake.Value<integer> Window columns, 1 to 7.
---@field seed? integer|Layercake.Value<integer>
---@field palette? (string|Layercake.Value<string>)[]|Layercake.Value<string[]> Window colors; count stays fixed.
---@field facade_color? string|Layercake.Value<string>
---@field side_color? string|Layercake.Value<string>

---@class Layercake.NeonCityOptions: Layercake.RetainedNightEffectSize, Layercake.NeonCityState
---@field buildings? integer|Layercake.Value<integer> Fixed buildings per side, 1 to 9.

---@class Layercake.LaneFlowState: Layercake.PerspectiveDrivingState
---@field lanes? (number|Layercake.Value<number>)[]|Layercake.Value<number[]> Signed lane positions across the road; count stays fixed.
---@field road_width? number|Layercake.Value<number> Road width as a fraction of layout width.
---@field dash_length? number|Layercake.Value<number> Dash length as a fraction of spacing.
---@field dash_width? number|Layercake.Value<number> Dash width as a fraction of layout width.
---@field color? string|Layercake.Value<string>

---@class Layercake.LaneFlowOptions: Layercake.RetainedNightEffectSize, Layercake.LaneFlowState
---@field dashes? integer|Layercake.Value<integer> Fixed dashes per lane.

---@class Layercake.SpeedRibbonsState: Layercake.PerspectiveDrivingState
---@field length? number|Layercake.Value<number> Trail length as a fraction of layout width.
---@field thickness? number|Layercake.Value<number> Trail thickness as a fraction of layout height.
---@field slope? number|Layercake.Value<number> Divergence from the horizon.
---@field seed? integer|Layercake.Value<integer>
---@field palette? (string|Layercake.Value<string>)[]|Layercake.Value<string[]>
---@field highlight_color? string|Layercake.Value<string>

---@class Layercake.SpeedRibbonsOptions: Layercake.RetainedNightEffectSize, Layercake.SpeedRibbonsState
---@field count? integer|Layercake.Value<integer> Fixed ribbon count.

---@class Layercake.RoadReflectionLight
---@field x number|Layercake.Value<number> Normalized horizontal position.
---@field y? number|Layercake.Value<number> Normalized vertical position, defaults to the horizon.
---@field width? number|Layercake.Value<number> Fraction of layout width.
---@field length? number|Layercake.Value<number> Fraction of layout height.
---@field color? string|Layercake.Value<string>
---@field intensity? number|Layercake.Value<number> Light intensity from 0 to 1.

---@class Layercake.RoadReflectionsState: Layercake.PerspectiveDrivingState
---@field lights? (Layercake.RoadReflectionLight|Layercake.Value<Layercake.RoadReflectionLight>)[]|Layercake.Value<Layercake.RoadReflectionLight[]> Light count stays fixed.
---@field shimmer? number|Layercake.Value<number> Ripple strength from 0 to 1.
---@field seed? integer|Layercake.Value<integer>

---@class Layercake.RoadReflectionsOptions: Layercake.RetainedNightEffectSize, Layercake.RoadReflectionsState
---@field segments? integer|Layercake.Value<integer> Fixed segments per light, 3 to 24.

---@class Layercake.OverheadLanesState: Layercake.DrivingEffectState
---@field rows? (number|Layercake.Value<number>)[]|Layercake.Value<number[]> Normalized vertical row positions; count stays fixed.
---@field dash_length? number|Layercake.Value<number> Dash length as a fraction of spacing.
---@field thickness? number|Layercake.Value<number> Fraction of layout height.
---@field color? string|Layercake.Value<string>

---@class Layercake.OverheadLanesOptions: Layercake.RetainedNightEffectSize, Layercake.OverheadLanesState
---@field dashes? integer|Layercake.Value<integer> Fixed dashes per row.

---@class Layercake.SignParallaxState: Layercake.DrivingEffectState
---@field horizon? number|Layercake.Value<number> Normalized vertical position from .15 to .85.
---@field seed? integer|Layercake.Value<integer>
---@field palette? (string|Layercake.Value<string>)[]|Layercake.Value<string[]>
---@field panel_color? string|Layercake.Value<string>

---@class Layercake.SignParallaxOptions: Layercake.RetainedNightEffectSize, Layercake.SignParallaxState
---@field count? integer|Layercake.Value<integer> Fixed sign count, 1 to 18.
---@field planes? integer|Layercake.Value<integer> Fixed depth planes, 1 to 5.

---@class Layercake.DashboardEffectState: Layercake.RetainedNightEffectPosition
---@field start? number|Layercake.Value<number> Scene-local start in seconds.

---@class Layercake.HeartLampsState: Layercake.DashboardEffectState
---@field color? string|Layercake.Value<string>
---@field second_color? string|Layercake.Value<string>
---@field highlight_color? string|Layercake.Value<string>
---@field spacing? number|Layercake.Value<number> Center separation in lamp radii.
---@field period? number|Layercake.Value<number> Seconds for one pulse.
---@field strength? number|Layercake.Value<number> Pulse strength.
---@field stagger? number|Layercake.Value<number> Cycle offset of the second lamp.
---@field highlight? boolean|Layercake.Value<boolean>

---@class Layercake.HeartLampsOptions: Layercake.RetainedNightEffectSize, Layercake.HeartLampsState

---@class Layercake.WheelGlintState: Layercake.DashboardEffectState
---@field rpm? number|Layercake.Value<number> Rim rotation in revolutions per minute.
---@field glint_speed? number|Layercake.Value<number> Glint rotation in degrees per second.
---@field color? string|Layercake.Value<string>
---@field glint_color? string|Layercake.Value<string>
---@field second_color? string|Layercake.Value<string>

---@class Layercake.WheelGlintOptions: Layercake.RetainedNightEffectSize, Layercake.WheelGlintState
---@field spokes? integer|Layercake.Value<integer> Fixed spoke count, 4 to 12.

---@class Layercake.SwingCharmState: Layercake.DashboardEffectState
---@field amplitude? number|Layercake.Value<number> Swing in degrees.
---@field period? number|Layercake.Value<number> Seconds for one swing.
---@field damping? number|Layercake.Value<number> Decay rate.
---@field length? number|Layercake.Value<number> Length relative to layout height.
---@field phase? number|Layercake.Value<number> Initial phase in degrees.
---@field color? string|Layercake.Value<string>
---@field highlight_color? string|Layercake.Value<string>
---@field wire_color? string|Layercake.Value<string>

---@class Layercake.SwingCharmOptions: Layercake.RetainedNightEffectSize, Layercake.SwingCharmState

---@class Layercake.RearviewMirrorState: Layercake.DashboardEffectState
---@field seed? integer|Layercake.Value<integer>
---@field speed? number|Layercake.Value<number> Reflection drift speed.
---@field sway? number|Layercake.Value<number> Frame sway in degrees.
---@field period? number|Layercake.Value<number> Sway period in seconds.
---@field frame_color? string|Layercake.Value<string>
---@field accent_color? string|Layercake.Value<string>
---@field light_color? string|Layercake.Value<string>
---@field background_color? string|Layercake.Value<string>

---@class Layercake.RearviewMirrorOptions: Layercake.RetainedNightEffectSize, Layercake.RearviewMirrorState
---@field lights? integer|Layercake.Value<integer> Fixed light count, 4 to 32.

---@class Layercake.DashIndicatorsState: Layercake.DashboardEffectState
---@field rate? number|Layercake.Value<number> Segments per second.
---@field tilt? number|Layercake.Value<number> Angle in degrees.
---@field color? string|Layercake.Value<string>
---@field second_color? string|Layercake.Value<string>
---@field housing_color? string|Layercake.Value<string>

---@class Layercake.DashIndicatorsOptions: Layercake.RetainedNightEffectSize, Layercake.DashIndicatorsState
---@field segments? integer|Layercake.Value<integer> Fixed segment count, 3 to 12.

---@class Layercake.ChromeInsigniaState: Layercake.DashboardEffectState
---@field text? string|Layercake.Value<string>
---@field color? string|Layercake.Value<string>
---@field accent_color? string|Layercake.Value<string>
---@field highlight_color? string|Layercake.Value<string>
---@field depth? number|Layercake.Value<number> Extrusion relative to fitted ink height.
---@field bevel? number|Layercake.Value<number> Bevel relative to fitted ink height.
---@field angle? number|Layercake.Value<number> Reflection angle in degrees.
---@field period? number|Layercake.Value<number> Reflection cycle in seconds.

---@class Layercake.ChromeInsigniaOptions: Layercake.RetainedNightEffectSize, Layercake.ChromeInsigniaState
---@field font_family? Layercake.StringValue Fixed font family.
---@field font_size? integer|Layercake.Value<integer> Fixed font size.
---@field font_weight? integer|Layercake.Value<integer> Fixed font weight.

---@class Layercake.NightOpticsOptions: Layercake.NightEffectPlacement
---@field layer_id? string Explicit layer ID.

---@class Layercake.LensGhostsOptions: Layercake.NightOpticsOptions
---@field center_x? number Normalized light position.
---@field center_y? number Normalized light position.
---@field angle? number Beam angle in degrees.
---@field period? number Seconds for one pulse.
---@field reach? number Maximum beam length relative to layout width.
---@field ghosts? integer Ghost count, 0 to 8.
---@field strength? number Light opacity from 0 to 1.
---@field color? string
---@field accent? string

---@class Layercake.BokehDriftOptions: Layercake.NightOpticsOptions
---@field count? integer Light count, 1 to 64.
---@field seed? integer
---@field speed? number Signed drift speed. Zero freezes motion.
---@field palette? string[]
---@field softness? number Defocus from 0 to 1.

---@class Layercake.PhosphorTitleOptions: Layercake.NightOpticsOptions
---@field text? string
---@field font_family? string
---@field font_size? integer
---@field font_weight? integer
---@field color? string
---@field accent? string
---@field rows? integer Scan row count, 3 to 32.
---@field period? number Seconds for one row of travel.
---@field duty? number Lit fraction of each row.

---@class Layercake.ComponentDimensions
---@field width number
---@field height number

---@class Layercake.InkComponentLayout: Layercake.ComponentDimensions
---@field ink_width number

---@class Layercake.CaptionRelayLayout: Layercake.InkComponentLayout
---@field baseline number

---@class Layercake.LyricHandoffLayout: Layercake.ComponentDimensions
---@field gap number

---@class Layercake.LensGhostsLayout: Layercake.ComponentDimensions
---@field center_x number Light origin in layout pixels.
---@field center_y number Light origin in layout pixels.

---@class Layercake.BokehDriftLayout: Layercake.ComponentDimensions
---@field count integer

---@class Layercake.PhosphorTitleLayout: Layercake.ComponentDimensions
---@field rows integer

---@class Layercake.CaptionRelayParts
---@field chunks Layercake.Path[]

---@class Layercake.LyricDuetParts
---@field upper Layercake.Path
---@field lower Layercake.Path
---@field pulse Layercake.Path

---@class Layercake.StarPunctuationParts
---@field title Layercake.Path
---@field sparkles Layercake.Group[]

---@class Layercake.LyricHandoffParts
---@field outgoing Layercake.Path
---@field incoming Layercake.Path

---@class Layercake.DefocusExitParts
---@field ghosts Layercake.Path[]
---@field title Layercake.Path

---@class Layercake.SyllableStutterParts
---@field prefix Layercake.Group
---@field title Layercake.Path

---@class Layercake.CreditLockupParts
---@field upper_credit Layercake.Path
---@field lines Layercake.Path[]
---@field lower_credit Layercake.Path

---@class Layercake.LensGhostsParts
---@field core Layercake.Ellipse
---@field beam Layercake.Ellipse
---@field bloom Layercake.Ellipse
---@field haze Layercake.Ellipse
---@field ghosts Layercake.Ellipse[]

---@class Layercake.BokehDriftParts
---@field lights Layercake.Ellipse[]

---@class Layercake.PhosphorTitleParts
---@field outline Layercake.Path
---@field ink Layercake.Path

---@class Layercake.RetainedNightEffectParts
---@field content Layercake.Clip

---@class Layercake.NeonCityBuildingParts
---@field face Layercake.Path
---@field side Layercake.Path
---@field windows Layercake.Path[]

---@class Layercake.NeonCityParts: Layercake.RetainedNightEffectParts
---@field buildings Layercake.NeonCityBuildingParts[]

---@class Layercake.LaneFlowLaneParts
---@field dashes Layercake.Path[]

---@class Layercake.LaneFlowParts: Layercake.RetainedNightEffectParts
---@field lanes Layercake.LaneFlowLaneParts[]

---@class Layercake.SpeedRibbonParts
---@field halo Layercake.Path
---@field body Layercake.Path
---@field core Layercake.Path

---@class Layercake.SpeedRibbonsParts: Layercake.RetainedNightEffectParts
---@field ribbons Layercake.SpeedRibbonParts[]

---@class Layercake.RoadReflectionParts
---@field glow Layercake.Path
---@field segments Layercake.Path[]

---@class Layercake.RoadReflectionsParts: Layercake.RetainedNightEffectParts
---@field reflections Layercake.RoadReflectionParts[]

---@class Layercake.OverheadLaneRowParts
---@field dashes Layercake.Rectangle[]

---@class Layercake.OverheadLanesParts: Layercake.RetainedNightEffectParts
---@field rows Layercake.OverheadLaneRowParts[]

---@class Layercake.ParallaxSignParts
---@field root Layercake.Group
---@field plane integer
---@field halo Layercake.Rectangle
---@field panel Layercake.Rectangle
---@field stripes Layercake.Path
---@field edge Layercake.Rectangle

---@class Layercake.SignParallaxParts: Layercake.RetainedNightEffectParts
---@field signs Layercake.ParallaxSignParts[]

---@class Layercake.HeartLampParts
---@field root Layercake.Group
---@field halo Layercake.Ellipse
---@field housing Layercake.Path
---@field lens Layercake.Path
---@field spill Layercake.Path
---@field tube Layercake.Path
---@field core Layercake.Path
---@field highlight Layercake.Path

---@class Layercake.HeartLampsParts: Layercake.RetainedNightEffectParts
---@field lamps Layercake.HeartLampParts[]

---@class Layercake.WheelGlintParts: Layercake.RetainedNightEffectParts
---@field body Layercake.Group
---@field tire Layercake.Ellipse
---@field tread Layercake.Path
---@field seam Layercake.Ellipse
---@field rim Layercake.Ellipse
---@field lip Layercake.Ellipse
---@field barrel Layercake.Ellipse
---@field inner_lip Layercake.Ellipse
---@field rotor Layercake.Group
---@field spokes Layercake.Path[]
---@field spoke_edges Layercake.Path[]
---@field hub Layercake.Ellipse
---@field cap Layercake.Ellipse
---@field bolts Layercake.Ellipse[]
---@field valve Layercake.Ellipse
---@field glint Layercake.Group
---@field arc_glow Layercake.Path
---@field arc_segments Layercake.Path[]
---@field arc_core Layercake.Path

---@class Layercake.SwingCharmParts: Layercake.RetainedNightEffectParts
---@field mount Layercake.Group
---@field clasp Layercake.Ellipse
---@field pivot Layercake.Group
---@field wire Layercake.Rectangle
---@field wire_edge Layercake.Rectangle
---@field charm Layercake.Group
---@field bail Layercake.Ellipse
---@field housing Layercake.Rectangle
---@field gem Layercake.Path
---@field facets Layercake.Path[]
---@field rim Layercake.Path
---@field gleam Layercake.Path

---@class Layercake.RearviewMirrorParts: Layercake.RetainedNightEffectParts
---@field mount Layercake.Rectangle
---@field mirror Layercake.Group
---@field bloom Layercake.Path
---@field shell Layercake.Path
---@field frame Layercake.Path
---@field lens Layercake.Mask
---@field background Layercake.Rectangle
---@field horizon Layercake.Path
---@field far_lights Layercake.Ellipse[]
---@field near_lights Layercake.Ellipse[]
---@field coating Layercake.Path
---@field edge Layercake.Path
---@field lower_edge Layercake.Path

---@class Layercake.DashIndicatorSegmentParts
---@field seat Layercake.Path
---@field key Layercake.Path
---@field spill Layercake.Path
---@field lamp Layercake.Path
---@field mark Layercake.Path

---@class Layercake.DashIndicatorsParts: Layercake.RetainedNightEffectParts
---@field bank Layercake.Group
---@field shell Layercake.Path
---@field panel Layercake.Path
---@field edge Layercake.Path
---@field trim Layercake.Path
---@field segments Layercake.DashIndicatorSegmentParts[]

---@class Layercake.ChromeInsigniaParts: Layercake.RetainedNightEffectParts
---@field side Layercake.Path[]
---@field bevel Layercake.Path
---@field face Layercake.Path
---@field reflection Layercake.Path
