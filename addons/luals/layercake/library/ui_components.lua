---@meta

---@class Layercake.UiState
---@field x? Layercake.NumberValue
---@field y? Layercake.NumberValue
---@field opacity? Layercake.NumberValue
---@field name? Layercake.StringValue
---@field accent? Layercake.StringValue
---@field show_cursor? Layercake.BooleanValue
---@field at? Layercake.NumberValue Local start in seconds. Default 0.2.
---@field duration? Layercake.NumberValue Seconds of motion. Default 4.6.
---@field progress? Layercake.NumberValue Explicit progress from 0 to 1 overrides local timing.

---@class Layercake.UiSize: Layercake.AttachmentOptions
---@field width? number
---@field height? number
---@field font_family? string

---@class (exact) Layercake.DockApp
---@field label string
---@field icon string Bundled Lucide name.
---@field color? string
---@field running? boolean
---@field badge? integer

---@class Layercake.AppDockState: Layercake.UiState
---@field hover? Layercake.NumberValue Fractional one-based index.
---@field launch? Layercake.NumberValue
---@field magnification? Layercake.NumberValue

---@class (exact) Layercake.AppDockOptions: Layercake.AppDockState, Layercake.UiSize
---@field apps? Layercake.DockApp[]

---@class (exact) Layercake.UiRow
---@field label string
---@field detail? string
---@field meta? string
---@field color? string

---@class Layercake.TokenInputState: Layercake.UiState
---@field title? Layercake.StringValue
---@field query? Layercake.StringValue
---@field pick? Layercake.NumberValue
---@field remove? Layercake.NumberValue

---@class (exact) Layercake.TokenInputOptions: Layercake.TokenInputState, Layercake.UiSize
---@field items? (string|Layercake.UiRow)[]
---@field selected? integer[]

---@class Layercake.ReorderableListState: Layercake.UiState
---@field title? Layercake.StringValue
---@field from_index? Layercake.NumberValue
---@field to_index? Layercake.NumberValue

---@class (exact) Layercake.ReorderableListOptions: Layercake.ReorderableListState, Layercake.UiSize
---@field items? (string|Layercake.UiRow)[]

---@class Layercake.SwipeActionsState: Layercake.UiState
---@field title? Layercake.StringValue
---@field row? Layercake.NumberValue
---@field action? 'archive'|'pin'|'delete'|Layercake.Value<string>
---@field undo? Layercake.BooleanValue

---@class (exact) Layercake.SwipeActionsOptions: Layercake.SwipeActionsState, Layercake.UiSize
---@field items? (string|Layercake.UiRow)[]

---@class (exact) Layercake.Collaborator
---@field name Layercake.StringValue
---@field color? Layercake.StringValue
---@field from Layercake.NumberValue[] Normalized x and y.
---@field to Layercake.NumberValue[] Normalized x and y.
---@field selection? Layercake.NumberValue[] Normalized left, top, width and height.
---@field comment? Layercake.StringValue
---@field at? Layercake.NumberValue
---@field duration? Layercake.NumberValue

---@class Layercake.CollaborativeCursorsState: Layercake.UiState
---@field cursors? Layercake.Collaborator[]

---@class (exact) Layercake.CollaborativeCursorsOptions: Layercake.CollaborativeCursorsState, Layercake.UiSize
---@field overlay? boolean

---@class (exact) Layercake.TimelineClip
---@field name string
---@field start number
---@field duration number
---@field color? string
---@field samples? number[]

---@class (exact) Layercake.TimelineTrack
---@field name string
---@field kind 'video'|'audio'|'title'
---@field clips Layercake.TimelineClip[]

---@class Layercake.VideoTimelineState: Layercake.UiState
---@field playhead? Layercake.NumberValue Seconds.
---@field trim_to? Layercake.NumberValue Desired out point in seconds.
---@field snap? Layercake.BooleanValue

---@class (exact) Layercake.VideoTimelineOptions: Layercake.VideoTimelineState, Layercake.UiSize
---@field length? number
---@field trim_track? integer
---@field trim_clip? integer
---@field tracks? Layercake.TimelineTrack[]
