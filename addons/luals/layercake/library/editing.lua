---@meta

---@alias Layercake.FrameCallback fun(ctx: Layercake.Context)

---@class Layercake.RenderSettings
---@field width integer
---@field height integer
---@field fps number
---@field durationInFrames? integer

---@class Layercake.CompositionMetadata
---@field duration_in_frames? integer

---@class Layercake.CompositionSettings
---@field incremental? boolean
---@field width? integer
---@field height? integer
---@field fps? number
---@field audio? Layercake.AudioTrack|Layercake.AudioTrack[]
---@field inputs? table<string, Layercake.InputDescriptor>
---@field assets? Layercake.AssetDeclaration[]
---@field stillRanges? Layercake.StillRange[]

---@class Layercake.StillRange
---@field from integer
---@field to integer

---@class Layercake.EditFrameContext: Layercake.Context
---@field edit_scene? string
---@field edit_scene_time? number

---@alias Layercake.EditBuilder fun(stage: Layercake.Sequence<Layercake.Children>, inputs: table<string, unknown>): Layercake.FrameCallback?

---@class Layercake.EditAuthoredScene
---@field name? string
---@field duration number Seconds.
---@field build Layercake.EditBuilder

---@class Layercake.EditVideoPlacement
---@field x? number
---@field y? number
---@field width? number
---@field height? number
---@field trim_before? number
---@field trim_after? number
---@field playback_rate? number
---@field loop? boolean
---@field volume? number|fun(ctx: Layercake.Context): number
---@field muted? boolean
---@field fade_in? number
---@field fade_out? number

---@class Layercake.EditVideoScene: Layercake.EditVideoPlacement
---@field name? string
---@field src string
---@field duration number Seconds.

---@class Layercake.EditAuthoredStinger: Layercake.EditAuthoredScene
---@field kind 'stinger'
---@field cut_at number Seconds into the transition.

---@class Layercake.EditVideoStinger: Layercake.EditVideoPlacement
---@field name? string
---@field kind 'stinger'
---@field src string
---@field duration? number Seconds, inferred from the playable range by default.
---@field cut_at number Seconds into the transition.

---@alias Layercake.EditEntry Layercake.EditAuthoredScene|Layercake.EditVideoScene|Layercake.EditAuthoredStinger|Layercake.EditVideoStinger|Layercake.Transition

---@class Layercake.EditOptions: Layercake.CompositionSettings
---@field fps number
---@field scenes Layercake.EditEntry[]
---@field setup? fun(root: Layercake.Scene<Layercake.Children>, inputs: table<string, unknown>): Layercake.Node<Layercake.Children>?, Layercake.FrameCallback?
---@field overlay? fun(parent: Layercake.Node<Layercake.Children>, inputs: table<string, unknown>)
---@field on_frame? fun(ctx: Layercake.EditFrameContext)

---@class Layercake.Edit: Layercake.Composition
---@field arrange fun(self: Layercake.Edit, entries: (Layercake.EditEntry|string)[]): self
---@field move fun(self: Layercake.Edit, entry: Layercake.EditEntry|string, index: integer): self
---@field composition fun(self: Layercake.Edit): self

---@class Layercake.CueOffset
---@field cue string
---@field offset? number

---@alias Layercake.TrackTime number|string|Layercake.Seconds|Layercake.Cue|Layercake.CueOffset

---@class Layercake.Keyframe
---@field at Layercake.TrackTime
---@field value number|string|boolean
---@field easing? Layercake.Easing

---@class Layercake.SampleTrack
---@field sample fun(time: number, ctx: Layercake.Context): unknown

---@alias Layercake.PropertyTrack Layercake.Keyframe[]|Layercake.SampleTrack

---@class Layercake.TransitionTrackOptions
---@field at? Layercake.TrackTime
---@field cue? Layercake.TrackTime
---@field duration? number|Layercake.Seconds
---@field easing? Layercake.Easing
---@field index? integer
---@field stagger? number

---@class Layercake.EnterOptions: Layercake.TransitionTrackOptions
---@field from table<string, number>
---@field to? table<string, number>

---@class Layercake.ExitOptions: Layercake.TransitionTrackOptions
---@field from? table<string, number>
---@field to table<string, number>

---@class Layercake.ChainStep
---@field name string
---@field duration number
---@field delay? number
---@field action? fun(cue: Layercake.AnimationTimelineCue)

---@class Layercake.ChainOptions
---@field at? Layercake.TrackTime
