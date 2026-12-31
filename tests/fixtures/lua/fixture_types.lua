---@meta

-- Native test hooks. Keep these types out of the installed editor addon.

---@class Layercake.FixtureNode: Layercake.Node
---@field _layercake_hidden? boolean
---@field _property_value fun(self: Layercake.FixtureNode, key: string): unknown

---@class Layercake.FixtureScene: Layercake.Scene<Layercake.Children>
---@field _layercake_ack fun(revision: integer)

---@class Layercake.FixtureQrMatrix
---@field size integer
---@field version integer
---@field error_correction Layercake.QrErrorCorrection
---@field cells string[]
---@field functions string[]

---@class Layercake.FixtureQrPathOptions
---@field error_correction? Layercake.QrErrorCorrection
---@field version? integer
---@field cell_shape? string
---@field cell_gap? number
---@field cell_rounding? number
---@field rounding_mode? 'cell'|'continuous'
---@field cell_path? string
---@field view_x? number
---@field view_y? number
---@field view_width? number
---@field view_height? number
---@field clear_x? integer
---@field clear_y? integer
---@field clear_width? integer
---@field clear_height? integer
---@field protect_x? number
---@field protect_y? number
---@field protect_width? number
---@field protect_height? number
---@field outline_width? number

---@class Layercake.FixtureGeometry: Layercake.Geometry
---@field _path_rect_gaps fun(path: string|Layercake.PathGeometry, bounds: Layercake.PathBounds[], progress?: number): Layercake.PathGeometry
---@field _hand_drawn fun(kind: string, width: number, height: number, roughness: number, seed: string, head_size: number, radius: number, label_height: number): string

---@class Layercake.FixtureMath: Layercake.Math
---@field _gaussian_kde fun(values: number[], low: number, high: number, bandwidth: number, steps: integer): number[], number

---@class Layercake.FixtureText: Layercake.TextHelpers
---@field _math_color fun(color: string): string

---@class Layercake.FixtureMotionSample
---@field offset table<string, number>
---@field factor table<string, number>
---@field absolute table<string, number>
---@field clip? {x: number, y: number, width: number, height: number, feather: number}

---@alias Layercake.FixtureEase fun(progress: number): number
---@alias Layercake.FixtureResolve fun(value: unknown): unknown

---@class Layercake.FixtureAnimation: Layercake.Animation
---@field _sample_motion fun(family: string, name: string, params: table, elapsed: number, duration?: number, period?: number, easing?: Layercake.FixtureEase, custom?: table, width?: number, height?: number, resolve?: Layercake.FixtureResolve): Layercake.FixtureMotionSample

---@class Layercake.FixtureParticlePose: Layercake.Point
---@field rotation number
---@field scale number
---@field scale_x number
---@field scale_y number
---@field opacity number
---@field data string
---@field fill string
---@field gradient string
---@field body_opacity number
---@field image_opacity number
---@field custom_opacity number
---@field src string
---@field image_width number
---@field image_height number

---@class Layercake.FixtureParticles: Layercake.Particles
---@field _smoke_gradient fun(color: string): string
---@field _sample_preset fun(name: string, params: table, elapsed: number, duration: number, width: number, height: number, capacity: integer, defaults: {count: integer, size: number, lifetime: number}, circle: string, colors: string[], gradients?: string[]): Layercake.FixtureParticlePose[]

---@class Layercake.FixtureApi: Layercake.Module
---@field geometry Layercake.FixtureGeometry
---@field math Layercake.FixtureMath
---@field text Layercake.FixtureText
---@field animation Layercake.FixtureAnimation
---@field particles Layercake.FixtureParticles
---@field _path_from_svg fun(svg: string): Layercake.PathGeometry
---@field _lucide_path fun(name: string): Layercake.PathGeometry, Layercake.PathGeometry?
---@field _qr_matrix fun(value: string, error_correction?: Layercake.QrErrorCorrection, minimum_version?: integer): Layercake.FixtureQrMatrix
---@field _qr_path fun(value: string, width: number, quiet_zone: number, options?: Layercake.FixtureQrPathOptions): Layercake.PathGeometry
