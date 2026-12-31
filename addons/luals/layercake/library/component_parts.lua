---@meta

---@class Layercake.SurfaceParts
---@field surface Layercake.Rectangle<Layercake.Children>
---@field content Layercake.Group<Layercake.Children>

---@class Layercake.WindowParts
---@field surface Layercake.Rectangle<Layercake.Children>
---@field header Layercake.Path<Layercake.Children>
---@field content Layercake.Group<Layercake.Children>

---@class Layercake.AppWindowParts: Layercake.WindowParts
---@field title Layercake.Text<Layercake.Children>

---@class Layercake.BrowserWindowParts: Layercake.WindowParts
---@field address Layercake.Rectangle<Layercake.Children>
---@field url Layercake.Text<Layercake.Children>

---@class Layercake.DialogParts
---@field surface Layercake.Rectangle<Layercake.Children>
---@field title Layercake.Text<Layercake.Children>
---@field message Layercake.Text<Layercake.Children>
---@field content Layercake.Group<Layercake.Children>

---@class Layercake.SplitPaneParts
---@field left Layercake.Group<Layercake.Children>
---@field right Layercake.Group<Layercake.Children>

---@class Layercake.DeviceFrameParts
---@field shell Layercake.Rectangle<Layercake.Children>
---@field screen Layercake.Rectangle<Layercake.Children>
---@field content Layercake.Mask<Layercake.Children>
---@field stand? Layercake.Group<Layercake.Children> Monitor and television stand.
---@field base? Layercake.Rectangle<Layercake.Children> Laptop base.
---@field notch? Layercake.Rectangle<Layercake.Children>
---@field buttons Layercake.Rectangle<Layercake.Children>[]

---@class Layercake.ButtonParts
---@field face Layercake.Rectangle<Layercake.Children>
---@field face_group Layercake.Group<Layercake.Children>
---@field bottom? Layercake.Rectangle<Layercake.Children> Raised button edge.
---@field right? Layercake.Rectangle<Layercake.Children> Alias of bottom for raised buttons.
---@field icon? Layercake.Group<Layercake.Children> Icon variant.
---@field label? Layercake.Text<Layercake.Children> All variants except icon.

---@class Layercake.CallScreenControlParts
---@field background Layercake.Ellipse<Layercake.Children>
---@field icon Layercake.Group<Layercake.Children>
---@field path Layercake.Path<Layercake.Children>
---@field slash Layercake.Path<Layercake.Children>

---@class Layercake.CallScreenAvatarParts
---@field root Layercake.Clip<Layercake.Children>
---@field content Layercake.Group<Layercake.Children>

---@class Layercake.CreatorAlertParts
---@field content Layercake.Clip<Layercake.Children>
---@field background Layercake.Rectangle<Layercake.Children>
---@field body Layercake.Group<Layercake.Children>

---@class Layercake.CreatorAlertAvatarParts: Layercake.CallScreenAvatarParts
---@field background Layercake.Rectangle<Layercake.Children>

---@class Layercake.CreatorAvatarAlertParts: Layercake.CreatorAlertParts
---@field avatar Layercake.CreatorAlertAvatarParts
---@field initials Layercake.Text<Layercake.Children>
---@field eyebrow Layercake.Text<Layercake.Children>
---@field identity Layercake.Text<Layercake.Children>
---@field note Layercake.Text<Layercake.Children>
---@field badge Layercake.Path<Layercake.Children>
---@field badge_background Layercake.Ellipse<Layercake.Children>
---@field celebration Layercake.Group<Layercake.Children>
---@field rays Layercake.Path<Layercake.Children>[]

---@class Layercake.DonationAlertParts: Layercake.CreatorAlertParts
---@field donor Layercake.Text<Layercake.Children>
---@field amount Layercake.Text<Layercake.Children>
---@field message Layercake.Text<Layercake.Children>
---@field icon Layercake.Path<Layercake.Children>
---@field rule Layercake.Path<Layercake.Children>

---@class Layercake.RaidAlertParts: Layercake.CreatorAvatarAlertParts
---@field viewers Layercake.Text<Layercake.Children>
---@field arrivals Layercake.Group<Layercake.Children>
---@field arrival_icon Layercake.Path<Layercake.Children>

---@class Layercake.SubscriberAlertParts: Layercake.CreatorAvatarAlertParts
---@field membership Layercake.Text<Layercake.Children>
---@field months Layercake.Text<Layercake.Children>

---@class Layercake.CallScreenParts
---@field content Layercake.Clip<Layercake.Children>
---@field background Layercake.Rectangle<Layercake.Children>
---@field ring Layercake.Ellipse<Layercake.Children>
---@field avatar_background Layercake.Ellipse<Layercake.Children>
---@field avatar_content Layercake.CallScreenAvatarParts
---@field initials Layercake.Text<Layercake.Children>
---@field name Layercake.Text<Layercake.Children>
---@field status Layercake.Text<Layercake.Children>
---@field timer Layercake.Text<Layercake.Children>
---@field mute_label Layercake.Text<Layercake.Children>
---@field speaker_label Layercake.Text<Layercake.Children>
---@field action_label Layercake.Text<Layercake.Children>
---@field mute Layercake.CallScreenControlParts
---@field speaker Layercake.CallScreenControlParts
---@field action Layercake.CallScreenControlParts

---@class Layercake.RollingDigitParts
---@field root Layercake.Clip<Layercake.Children>
---@field current Layercake.Text<Layercake.Children>
---@field next Layercake.Text<Layercake.Children>

---@class Layercake.NumberDisplayParts
---@field value Layercake.Text<Layercake.Children>
---@field clip? Layercake.Clip<Layercake.Children> Present in rolling mode.
---@field digits Layercake.RollingDigitParts[]

---@class Layercake.MetricCardParts
---@field background Layercake.Rectangle<Layercake.Children>
---@field title Layercake.Text<Layercake.Children>
---@field value Layercake.Text<Layercake.Children>
---@field delta Layercake.Text<Layercake.Children>
---@field trend Layercake.Path<Layercake.Children>

---@class Layercake.KeyboardKeyParts
---@field root Layercake.Group<Layercake.Children>
---@field shadow Layercake.Rectangle<Layercake.Children>|Layercake.Path<Layercake.Children>
---@field background Layercake.Rectangle<Layercake.Children>|Layercake.Path<Layercake.Children>
---@field label Layercake.Text<Layercake.Children>

---@class Layercake.KeyboardKeyLayout
---@field x number
---@field y number
---@field width number
---@field height number
---@field rotation number
---@field shape 'rounded_rectangle'|'iso_enter'
---@field points number[][] Key outline in local coordinates.
---@field corners number[][] Key outline in keyboard coordinates.
---@field bounds Layercake.PathBounds

---@class Layercake.KeyboardVisualizerParts
---@field content Layercake.Clip<Layercake.Children>
---@field background Layercake.Rectangle<Layercake.Children>
---@field keys table<string, Layercake.KeyboardKeyParts> Key names for this layout, including plus for the equals key.
---@field title Layercake.Text<Layercake.Children>
---@field badge Layercake.Text<Layercake.Children>
---@field status Layercake.Text<Layercake.Children>

---@class Layercake.KeyboardVisualizerLayout: Layercake.ComponentDimensions
---@field kind 'tkl'|'full'|'iso_tkl'|'iso'|'compact'|'split'
---@field keys table<string, Layercake.KeyboardKeyLayout> Key names for this layout, including plus for the equals key.
---@field key_order string[] Canonical key names in visual order.

---@class Layercake.ComponentBounds: Layercake.Size
---@field x number
---@field y number

---@class Layercake.VoiceNoteRegions
---@field title Layercake.ComponentBounds
---@field speaker Layercake.ComponentBounds
---@field avatar Layercake.ComponentBounds
---@field initials Layercake.ComponentBounds
---@field total Layercake.ComponentBounds
---@field elapsed Layercake.ComponentBounds
---@field transcript Layercake.ComponentBounds
---@field lines integer Maximum transcript lines.
---@field waveform Layercake.ComponentBounds
---@field button Layercake.ComponentBounds

---@class Layercake.VoiceNoteLayout: Layercake.ComponentDimensions
---@field kind 'card'|'compact'|'vertical'|'minimal'
---@field regions Layercake.VoiceNoteRegions
---@field waveform Layercake.ComponentBounds
---@field avatar Layercake.ComponentBounds
---@field button Layercake.ComponentBounds

---@class Layercake.BarcodeLayout: Layercake.ComponentDimensions
---@field symbol_width number Width of the EAN-13 symbol including quiet zones.

---@class Layercake.IsometricBlocksLayout: Layercake.ComponentDimensions
---@field draw_order string[] Block IDs in painter order.

---@class Layercake.DiceRollLayout: Layercake.ComponentDimensions
---@field table_bounds Layercake.ComponentBounds
---@field die_count integer
---@field max_die_size number

---@class Layercake.GaltonBoardLayout: Layercake.ComponentDimensions
---@field rows integer
---@field balls integer
---@field spacing number
---@field peg_radius number
---@field peg_positions Layercake.Point[][]
---@field bin_centers number[]

---@class Layercake.BurningFuseLayout: Layercake.ComponentDimensions
---@field path_length number
---@field start Layercake.Point
---@field finish Layercake.Point

---@class Layercake.PathGlyphParts
---@field root Layercake.Group<Layercake.Children>
---@field ink Layercake.Path<Layercake.Children>
---@field text string

---@class Layercake.TextOnPathParts
---@field path? Layercake.Path<Layercake.Children> Present when show_path is enabled.
---@field glyphs Layercake.PathGlyphParts[]
---@field by_id table<string, Layercake.PathGlyphParts>

---@class Layercake.CloudWordParts
---@field root Layercake.Group<Layercake.Children>
---@field ink Layercake.Path<Layercake.Children>

---@class Layercake.WordCloudParts
---@field words Layercake.CloudWordParts[]
---@field by_id table<string, Layercake.CloudWordParts>
---@field outline? Layercake.PathGeometry Present when a non-grid outline or shape children are supplied.

---@alias Layercake.ComponentEasing 'linear'|'ease_in_out'|'ease_out'

---@class Layercake.AnimatedSelectionState
---@field selected? integer Selected item index, starting at 1.
---@field from? number Starting selection position.
---@field progress? number Interpolation fraction from 0 to 1.

---@class Layercake.AnimatedSelectionTiming
---@field selected integer Target item index, starting at 1.
---@field from? number Starting position. Defaults to the selection sampled at the declared start.
---@field at? number Start in local seconds.
---@field duration? number Duration in seconds.
---@field easing? Layercake.ComponentEasing

---@alias Layercake.TabsState Layercake.AnimatedSelectionState
---@alias Layercake.SidebarState Layercake.AnimatedSelectionState
---@alias Layercake.TabsAnimateToOptions Layercake.AnimatedSelectionTiming
---@alias Layercake.SidebarAnimateToOptions Layercake.AnimatedSelectionTiming
---@alias Layercake.MenuAnimateToOptions Layercake.AnimatedSelectionTiming

---@class Layercake.MilestoneItem
---@field at? number Position from 0 to 1 on a timeline.
---@field label? string
---@field size? number
---@field shape? 'circle'|'square'|'rounded'|'diamond'
---@field state? string
---@field color? string
---@field outlined? boolean
---@field fill? string
---@field border_color? string
---@field border_width? number
---@field content? string|fun(node: Layercake.Group)
---@field content_color? string
---@field icon? 'check'|'close'

---@class Layercake.MilestoneState
---@field items? (string|Layercake.MilestoneItem)[] Replaces all items with the same count.
---@field index? integer One-based index to replace a single item.
---@field item? Layercake.MilestoneItem

---@class Layercake.TimelineState: Layercake.MilestoneState
---@field events? (string|Layercake.MilestoneItem)[]

---@class Layercake.StepPathState: Layercake.MilestoneState
---@field steps? (string|Layercake.MilestoneItem)[]

---@class Layercake.TimelineAnimateToOptions: Layercake.TimelineState
---@field at? number
---@field duration? number
---@field easing? Layercake.ComponentEasing

---@class Layercake.StepPathAnimateToOptions: Layercake.StepPathState
---@field at? number
---@field duration? number
---@field easing? Layercake.ComponentEasing

---@class Layercake.MilestoneAnimation
---@field at? number
---@field duration? number
---@field easing? Layercake.ComponentEasing
---@field stagger? number
---@field connector_duration? number

---@alias Layercake.TimelineAnimateOptions Layercake.MilestoneAnimation
---@alias Layercake.StepPathAnimateOptions Layercake.MilestoneAnimation
