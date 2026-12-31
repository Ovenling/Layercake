---@meta

-- Layercake adds these Rust functions to Lua's existing standard math table.
-- This file describes the native API for editors; it is never executed.
---@param value number
---@param minimum? number Default 0.
---@param maximum? number Default 1.
---@return number
function math.clamp(value, minimum, maximum) end
---@param value number
---@param start number
---@param finish number Must be >= start; equal endpoints form a step.
---@return number
function math.prog(value, start, finish) end
---@param from number
---@param to number
---@param amount number Allows extrapolation.
---@return number
function math.lerp(from, to, amount) end
---@param progress number Clamped to [0,1].
---@return number
function math.expo(progress) end
---@param progress number Clamped to [0,1].
---@return number
function math.expin(progress) end
---@param progress number Clamped to [0,1].
---@return number
function math.cubic(progress) end
---@param progress number Clamped to [0,1].
---@return number
function math.quart(progress) end
---@param seconds? number Default 0.
---@param stiffness? number Positive; default 100.
---@param damping? number Nonnegative; default 10. Critical approximation when overdamped.
---@return number
function math.spring(seconds, stiffness, damping) end
---@param beats? number Default 0.
---@param beat_duration? number Positive seconds per beat; default 1.
---@return number
function math.snap(beats, beat_duration) end
---@param beats? number Default 0.
---@param beat_duration? number Positive seconds per beat; default 1.
---@return number
function math.soft(beats, beat_duration) end
---@param beats? number Default 0.
---@param decay? number Nonnegative; default 1.
---@return number
function math.pulse(beats, decay) end
---@param value number
---@return number value Rounded to a finite float32.
function math.f32(value) end
---@param a number
---@param b number
---@return number value Float32 multiplication.
function math.mul(a, b) end
---@param a number
---@param b number
---@return number value Float32 addition.
function math.add(a, b) end
---@param seed? number Finite scalar seed; default 0.
---@return number value Stable scalar noise in [0,1).
function math.hash(seed) end
---@param value? number Default 0.
---@return number value Fractional part in [0,1), including negative inputs.
function math.fract(value) end
---@param seconds? number Default 0.
---@param beat_duration? number Positive seconds per beat; default 1.
---@param downbeat? number Seconds; default 0.
---@return number beats
function math.beat(seconds, beat_duration, downbeat) end
---@param beats? number Default 0.
---@param beat_duration? number Positive seconds per beat; default 1.
---@param downbeat? number Seconds; default 0.
---@param fps? number Positive; default 60.
---@return number frame Rounded to the nearest frame with floor(x+0.5).
function math.frame(beats, beat_duration, downbeat, fps) end
