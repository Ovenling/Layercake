---@meta

---@class Layercake.EmitterPointOptions
---@field x? Layercake.NumberValue
---@field y? Layercake.NumberValue

---@class Layercake.EmitterLineOptions: Layercake.EmitterPointOptions
---@field x2? Layercake.NumberValue
---@field y2? Layercake.NumberValue

---@class Layercake.EmitterBoxOptions: Layercake.EmitterPointOptions
---@field width? Layercake.NumberValue
---@field height? Layercake.NumberValue

---@class Layercake.EmitterCircleOptions: Layercake.EmitterPointOptions
---@field radius? Layercake.NumberValue
---@field edge? boolean

---@class Layercake.EmitterPathOptions: Layercake.EmitterPointOptions
---@field path Layercake.PathGeometry

---@class Layercake.EmitterSource
---@field __layercake_type 'particle-emitter'
---@field type 'point'|'line'|'box'|'circle'|'path'
---@field params Layercake.EmitterPointOptions|Layercake.EmitterLineOptions|Layercake.EmitterBoxOptions|Layercake.EmitterCircleOptions|Layercake.EmitterPathOptions

---@class Layercake.Emitter
---@field point fun(options?: Layercake.EmitterPointOptions): Layercake.EmitterSource
---@field line fun(options?: Layercake.EmitterLineOptions): Layercake.EmitterSource
---@field box fun(options?: Layercake.EmitterBoxOptions): Layercake.EmitterSource
---@field circle fun(options?: Layercake.EmitterCircleOptions): Layercake.EmitterSource
---@field path fun(options: Layercake.EmitterPathOptions): Layercake.EmitterSource

---@class Layercake.ParticleEmitterOptions
---@field seed? string
---@field start? number
---@field duration? number
---@field rate? number
---@field lifetime? number
---@field capacity? integer
---@field x? number
---@field y? number
---@field spread_x? number
---@field spread_y? number
---@field direction? number
---@field spread? number
---@field gravity_x? number
---@field gravity_y? number
---@field speed? number|number[]
---@field rotation? number|number[]
---@field spin? number|number[]
---@field scale? number|number[]
---@field end_scale? number
---@field opacity? number|number[]
---@field fade_in? number
---@field fade_out? number
---@field size? number
---@field colors? string[]

---@class Layercake.ParticleSample: Layercake.Point
---@field id integer
---@field active boolean
---@field rotation number
---@field scale number
---@field opacity number
---@field fill string

---@class Layercake.ParticleEmitter
---@field capacity fun(self: Layercake.ParticleEmitter): integer
---@field size fun(self: Layercake.ParticleEmitter): number
---@field sample fun(self: Layercake.ParticleEmitter, time: number): Layercake.ParticleSample[]
---@field update fun(self: Layercake.ParticleEmitter, time: number, pool: Layercake.Node<Layercake.Children>[]): self

---@class Layercake.ParticleStyleOptions
---@field count? integer
---@field seed? number|string
---@field size? Layercake.NumberValue
---@field lifetime? Layercake.NumberValue
---@field colors? string[]

---@class Layercake.ParticleSpeedOptions: Layercake.ParticleStyleOptions
---@field speed? Layercake.NumberValue

---@class Layercake.ParticleSpreadOptions: Layercake.ParticleSpeedOptions
---@field spread? Layercake.NumberValue

---@class Layercake.ParticleGravityOptions: Layercake.ParticleSpreadOptions
---@field gravity? Layercake.NumberValue

---@class Layercake.ParticleTrailsOptions: Layercake.ParticleStyleOptions
---@field path? Layercake.PathGeometry

---@class Layercake.ParticleSmokeOptions: Layercake.ParticleSpreadOptions
---@field turbulence? Layercake.NumberValue
---@field density? Layercake.NumberValue

---@class Layercake.ParticleImage
---@field src string
---@field probability? number

---@class Layercake.CustomParticleSample: Layercake.Point
---@field id integer
---@field index integer
---@field cycle integer
---@field count integer
---@field age number
---@field progress number
---@field lifetime number
---@field birth number
---@field elapsed number
---@field duration number
---@field width number
---@field height number
---@field origin_x number
---@field origin_y number
---@field velocity_x number
---@field velocity_y number
---@field size number
---@field rotation number
---@field scale number
---@field scale_x number
---@field scale_y number
---@field opacity number
---@field fill string
---@field image_index? integer
---@field image? string
---@field random fun(key: string|number, minimum?: number, maximum?: number): number

---@class Layercake.CustomParticlePose
---@field x? Layercake.NumberValue
---@field y? Layercake.NumberValue
---@field rotation? Layercake.NumberValue
---@field scale? Layercake.NumberValue
---@field scale_x? Layercake.NumberValue
---@field scale_y? Layercake.NumberValue
---@field opacity? Layercake.NumberValue
---@field fill? Layercake.StringValue
---@field image_index? Layercake.NumberValue

---@class Layercake.CustomParticleOptions: Layercake.ParticleStyleOptions
---@field emitter? Layercake.EmitterSource
---@field emission? 'continuous'|'burst'
---@field rate? number
---@field images? (string|Layercake.ParticleImage)[]
---@field create? fun(slot: Layercake.Group<Layercake.Children>, index: integer)
---@field sample? fun(particle: Layercake.CustomParticleSample): Layercake.CustomParticlePose
---@field speed? Layercake.NumberValue|Layercake.NumberValue[]
---@field direction? Layercake.NumberValue
---@field spread? Layercake.NumberValue
---@field gravity_x? Layercake.NumberValue
---@field gravity_y? Layercake.NumberValue
---@field rotation? Layercake.NumberValue|Layercake.NumberValue[]
---@field spin? Layercake.NumberValue|Layercake.NumberValue[]
---@field scale? Layercake.NumberValue|Layercake.NumberValue[]
---@field end_scale? Layercake.NumberValue
---@field opacity? Layercake.NumberValue|Layercake.NumberValue[]
---@field fade_in? Layercake.NumberValue
---@field fade_out? Layercake.NumberValue

---@class Layercake.Particles
---@field styles ('confetti'|'sparks'|'dust'|'snow'|'trails'|'burst'|'smoke'|'custom')[]
---@field particle_emitter fun(options: Layercake.ParticleEmitterOptions): Layercake.ParticleEmitter
---@field confetti fun(options?: Layercake.ParticleGravityOptions): Layercake.MotionStyle<'particles'>
---@field sparks fun(options?: Layercake.ParticleGravityOptions): Layercake.MotionStyle<'particles'>
---@field dust fun(options?: Layercake.ParticleSpeedOptions): Layercake.MotionStyle<'particles'>
---@field snow fun(options?: Layercake.ParticleSpreadOptions): Layercake.MotionStyle<'particles'>
---@field trails fun(options?: Layercake.ParticleTrailsOptions): Layercake.MotionStyle<'particles'>
---@field burst fun(options?: Layercake.ParticleSpeedOptions): Layercake.MotionStyle<'particles'>
---@field smoke fun(options?: Layercake.ParticleSmokeOptions): Layercake.MotionStyle<'particles'>
---@field custom fun(options?: Layercake.CustomParticleOptions): Layercake.MotionStyle<'particles'>
