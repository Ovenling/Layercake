---@meta

---@class Layercake.Seconds
---@field seconds number

---@class Layercake.Cue Opaque timing reference scoped to a scene or element.

---@alias Layercake.ReactiveTime number|Layercake.Seconds|Layercake.Cue

---@class Layercake.CueOptions
---@field at Layercake.ReactiveTime Scene fraction, absolute seconds or cue.
---@field name? string Optional name for Preview's timeline marker.

---@alias Layercake.EasingFunction fun(progress: number): number
---@alias Layercake.Easing string|Layercake.EasingFunction

---@class Layercake.StateChange<T>
---@field value? T Supply the new value here or in the first position.
---@field [1]? T
---@field at? Layercake.ReactiveTime Supply either at or cue.
---@field cue? Layercake.Cue
---@field duration? Layercake.ReactiveTime
---@field easing? Layercake.Easing

---@class Layercake.Value<T>
---@field get fun(self: Layercake.Value<T>): T
---@field set fun(self: Layercake.Value<T>, change: Layercake.StateChange<T>): self
---@field map fun<R>(self: Layercake.Value<T>, callback: fun(value: T, ctx: Layercake.Context): R): Layercake.Value<R>
---@field [string] Layercake.ValueField Reactive access to a named field in a table-valued cell.
---@overload fun(): T
---@overload fun(change: Layercake.StateChange<T>): Layercake.Value<T>
---@operator add(number|Layercake.Value<number>): Layercake.Value<number>
---@operator sub(number|Layercake.Value<number>): Layercake.Value<number>
---@operator mul(number|Layercake.Value<number>): Layercake.Value<number>
---@operator div(number|Layercake.Value<number>): Layercake.Value<number>
---@operator idiv(number|Layercake.Value<number>): Layercake.Value<number>
---@operator mod(number|Layercake.Value<number>): Layercake.Value<number>
---@operator pow(number|Layercake.Value<number>): Layercake.Value<number>
---@operator unm: Layercake.Value<number>
---@operator concat(string|number|Layercake.Value): Layercake.Value<string>
---@operator len: Layercake.Value<number>

---@class Layercake.ValueField: Layercake.Value<unknown> Field reads follow the current value, even when a scheduled change replaces its shape.
---@field [integer] Layercake.ValueField

---@class Layercake.ArrayValue<T>: Layercake.Value<T[]>
---@field [integer] Layercake.Value<T>

---@alias Layercake.NumberValue number|Layercake.Value<number>|Layercake.ValueField
---@alias Layercake.StringValue string|Layercake.Value<string>|Layercake.ValueField
---@alias Layercake.BooleanValue boolean|Layercake.Value<boolean>|Layercake.ValueField

---@class Layercake.StateProgressOptions
---@field at? Layercake.ReactiveTime
---@field duration? Layercake.ReactiveTime
---@field easing? Layercake.Easing

---@class Layercake.StateTweenOptions: Layercake.StateProgressOptions
---@field from? Layercake.NumberValue
---@field to? Layercake.NumberValue

---@class Layercake.StateCycleOptions: Layercake.StateTweenOptions
---@field period? Layercake.ReactiveTime
---@field phase? number

---@class Layercake.StateOscillateOptions: Layercake.StateCycleOptions
---@field center? Layercake.NumberValue
---@field amplitude? Layercake.NumberValue

---@class Layercake.StateNoiseOptions
---@field center? Layercake.NumberValue
---@field amplitude? Layercake.NumberValue
---@field seed? number|string
---@field frequency? number
---@field octaves? integer

---@class Layercake.StateRampOptions
---@field from? Layercake.NumberValue
---@field at? Layercake.ReactiveTime
---@field rate? Layercake.NumberValue

---@class Layercake.StatePulseOptions: Layercake.StateCycleOptions
---@field duty? number

---@class Layercake.StateTween
---@overload fun(options?: Layercake.StateTweenOptions): Layercake.Value<number>
---@overload fun(from: Layercake.NumberValue, to?: Layercake.NumberValue, duration?: Layercake.ReactiveTime): Layercake.Value<number>

---@class Layercake.StateCycle
---@overload fun(options?: Layercake.StateCycleOptions): Layercake.Value<number>
---@overload fun(from: Layercake.NumberValue, to?: Layercake.NumberValue, period?: Layercake.ReactiveTime): Layercake.Value<number>

---@class Layercake.StateFactory
---@overload fun<T>(value: T[]): Layercake.ArrayValue<T>
---@overload fun<T>(value: T): Layercake.Value<T>

---@class Layercake.State
---@overload fun<T>(value: T[]): Layercake.ArrayValue<T>
---@overload fun<T>(value: T): Layercake.Value<T>
---@field global Layercake.StateFactory
---@field derived fun<T>(callback: fun(ctx: Layercake.Context): T): Layercake.Value<T>
---@field time fun(): Layercake.Value<number>
---@field progress fun(options?: Layercake.StateProgressOptions): Layercake.Value<number>
---@field tween Layercake.StateTween
---@field ping_pong Layercake.StateCycle
---@field bounce Layercake.StateCycle
---@field bump Layercake.StateTween
---@field noise fun(options?: Layercake.StateNoiseOptions): Layercake.Value<number>
---@field oscillate fun(options?: Layercake.StateOscillateOptions): Layercake.Value<number>
---@field ramp fun(options?: Layercake.StateRampOptions): Layercake.Value<number>
---@field pulse fun(options?: Layercake.StatePulseOptions): Layercake.Value<number>
