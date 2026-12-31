---@meta

---@class Layercake.NoiseOptions
---@field seed? number|string
---@field frequency? number
---@field octaves? integer
---@field lacunarity? number
---@field persistence? number

---@class Layercake.Math
---@field clamp fun(value: number, minimum?: number, maximum?: number): number
---@field lerp fun(from: number, to: number, amount: number): number
---@field mix fun(from: number, to: number, amount: number): number
---@field map_range fun(value: number, input_min: number, input_max: number, output_min: number, output_max: number, clamp?: boolean): number
---@field random fun(seed: string|number, key: string|number): number
---@field noise fun(time: number, options?: Layercake.NoiseOptions): number

---@class Layercake.AnimationTimelineEntry
---@field name string
---@field start? number
---@field duration number

---@class Layercake.AnimationTimelineOptions
---@field start? number

---@class Layercake.AnimationTimelineCue
---@field start number
---@field duration number
---@field finish number
---@field time? number
---@field progress? number
---@field active? boolean

---@class Layercake.AnimationTimeline
---@field finish number
---@field cue fun(self: Layercake.AnimationTimeline, name: string, time?: number): Layercake.AnimationTimelineCue

---@class Layercake.SpringOptions
---@field mass? number
---@field stiffness? number
---@field damping? number

---@class Layercake.ShakeOptions: Layercake.NoiseOptions
---@field start? number
---@field duration? number
---@field amplitude? number
---@field rotation? number
---@field decay? number
---@field fade_in? number

---@class Layercake.ShakePose: Layercake.Point
---@field rotation number

---@class Layercake.FollowKey<T>
---@field time number
---@field value T

---@class Layercake.FollowOptions<T>
---@field half_life? number
---@field initial? T

---@class Layercake.Follower<T>
---@field sample fun(self: Layercake.Follower<T>, time: number): T

---@class Layercake.FrameTimingOptions
---@field start? number
---@field duration? number
---@field easing? Layercake.Easing

---@class Layercake.FrameTransitionOptions: Layercake.FrameTimingOptions
---@field preset? 'fade'|'slide'|'zoom'|'soft'
---@field index? integer
---@field stagger? number
---@field x? number
---@field y? number
---@field scale? number
---@field opacity? number
---@field blur? number
---@field offset_x? number
---@field offset_y? number
---@field hidden_scale? number
---@field hidden_blur? number

---@class Layercake.FrameTransitionPose: Layercake.Point
---@field scale number
---@field opacity number
---@field blur number

---@class Layercake.FadeOptions: Layercake.FrameTimingOptions
---@field from? number
---@field to? number

---@class Layercake.SlideOptions: Layercake.FrameTimingOptions
---@field from_x? number
---@field from_y? number
---@field to_x? number
---@field to_y? number

---@class Layercake.WipeOptions: Layercake.FrameTimingOptions
---@field width number
---@field height number
---@field reverse? boolean
---@field direction? 'right'|'left'|'up'|'down'

---@class Layercake.Animation
---@field easing table<string, Layercake.EasingFunction>
---@field cubic_bezier fun(x1: number, y1: number, x2: number, y2: number): Layercake.EasingFunction
---@field between fun(value: number, minimum: number, maximum: number): boolean
---@field progress fun(time: number, start: number, finish: number): number
---@field ease fun(time: number, start: number, finish: number, easing?: Layercake.Easing): number
---@field tween fun(time: number, start: number, duration: number, from: number, to: number, easing?: Layercake.Easing): number
---@field interpolate fun(time: number, keys: number[], values: number[], easing?: Layercake.Easing): number
---@field stagger fun(index: integer, interval: number, start?: number): number
---@field spring fun(time: number, options?: Layercake.SpringOptions|false): number
---@field seconds fun(frames: number, fps: number): number
---@field frames fun(seconds: number, fps: number): number
---@field repeat_progress fun(time: number, period?: number, phase?: number): number
---@field ping_pong fun(time: number, period?: number, phase?: number): number
---@field oscillate fun(time: number, period?: number, minimum?: number, maximum?: number, phase?: number): number
---@field pulse fun(time: number, period?: number, duty?: number, phase?: number): number
---@field entrance fun(time: number, options?: Layercake.FrameTransitionOptions): Layercake.FrameTransitionPose
---@field exit fun(time: number, options?: Layercake.FrameTransitionOptions): Layercake.FrameTransitionPose
---@field fade fun(time: number, options?: Layercake.FadeOptions): number
---@field slide fun(time: number, options?: Layercake.SlideOptions): Layercake.Point
---@field wipe fun(time: number, options: Layercake.WipeOptions): Layercake.LayoutBounds, Layercake.Point
---@field crossfade fun(time: number, options?: Layercake.FrameTimingOptions): number, number
---@field follow fun<T>(keys: Layercake.FollowKey<T>[], options?: Layercake.FollowOptions<T>): Layercake.Follower<T>
---@field shake fun(time: number, options?: Layercake.ShakeOptions): Layercake.ShakePose
---@field timeline fun(entries: Layercake.AnimationTimelineEntry[], options?: Layercake.AnimationTimelineOptions): Layercake.AnimationTimeline
