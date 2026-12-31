---@meta

---@class Layercake.Point
---@field x number
---@field y number

---@class Layercake.Size
---@field width number
---@field height number

---@class Layercake.Box: Layercake.Size
---@field x? number
---@field y? number

---@class Layercake.ConnectorAnchor: Layercake.Point
---@field width? number
---@field height? number
---@field anchor_x? number
---@field anchor_y? number

---@class Layercake.ConnectorOptions
---@field kind? 'straight'|'elbow'|'curve'
---@field axis? 'horizontal'|'vertical'
---@field bend? number
---@field progress? number
---@field arrowheads? 'none'|'start'|'end'|'both'
---@field head_length? number
---@field head_width? number
---@field animation? 'none'|'dashes'|'circle'|'rectangle'|'rhombus'
---@field direction? 'forward'|'reverse'|'center-out'|'center-in'
---@field time? number
---@field period? number
---@field size? number
---@field spacing? number
---@field dash_length? number

---@alias Layercake.DiagramShape 'rounded_rectangle'|'capsule'|'diamond'|'parallelogram'|'trapezoid'|'hexagon'|'cylinder'|'document'|'cloud'|'callout'|'arrow'|'chevron'

---@class Layercake.DiagramShapeOptions
---@field width? number
---@field height? number
---@field radius? number
---@field inset? number
---@field depth? number
---@field shaft? number
---@field tail? number

---@class Layercake.GeometryMorphOptions
---@field width? number
---@field height? number
---@field samples? integer

---@class Layercake.MorphLayer
---@field data Layercake.PathGeometry
---@field fill string

---@class Layercake.GeometryMorph
---@field sample fun(self: Layercake.GeometryMorph, progress: number): Layercake.MorphLayer[]

---@alias Layercake.MorphSource Layercake.PathGeometry|string|Layercake.MorphLayer[]

---@class Layercake.Geometry
---@field polyline fun(points: number[], closed?: boolean): Layercake.PathGeometry
---@field connector fun(from: Layercake.ConnectorAnchor, to: Layercake.ConnectorAnchor, options?: Layercake.ConnectorOptions): Layercake.PathGeometry, Layercake.PathGeometry, Layercake.PathGeometry
---@field diagram_shape fun(kind: Layercake.DiagramShape, options?: Layercake.DiagramShapeOptions): Layercake.PathGeometry, Layercake.PathGeometry
---@field morph fun(from: Layercake.MorphSource, to: Layercake.MorphSource, options?: Layercake.GeometryMorphOptions): Layercake.GeometryMorph

---@class Layercake.PathSampleOptions
---@field constant_speed? boolean
---@field rotate? boolean
---@field rotation_offset? number

---@class Layercake.PathSample: Layercake.Point
---@field rotation? number

---@alias Layercake.LayoutKind 'grid'|'stack'|'align'|'distribute'
---@alias Layercake.LayoutAlignment 'start'|'center'|'end'|'stretch'
---@alias Layercake.LayoutJustification 'start'|'center'|'end'|'space_between'|'space_around'|'space_evenly'

---@class Layercake.LayoutOptions
---@field auto? boolean
---@field x? number
---@field y? number
---@field width? number
---@field height? number
---@field padding? number
---@field gap? number
---@field gap_x? number
---@field gap_y? number
---@field columns? integer
---@field direction? 'row'|'column'
---@field align? Layercake.LayoutAlignment
---@field align_x? Layercake.LayoutAlignment
---@field align_y? Layercake.LayoutAlignment
---@field justify? Layercake.LayoutJustification

---@class Layercake.LayoutItem
---@field width? number
---@field height? number

---@class Layercake.LayoutBounds: Layercake.Size, Layercake.Point

---@class Layercake.FitOptions
---@field mode? 'contain'|'cover'
---@field align_x? number
---@field align_y? number

---@class Layercake.FitPlacement: Layercake.LayoutBounds
---@field scale number
---@field anchor_x number
---@field anchor_y number

---@class Layercake.AnchorOptions
---@field align_x? number
---@field align_y? number
---@field offset_x? number
---@field offset_y? number

---@class Layercake.Layout
---@field grid fun(items: Layercake.LayoutItem[], options?: Layercake.LayoutOptions): Layercake.LayoutBounds[], Layercake.LayoutBounds
---@field stack fun(items: Layercake.LayoutItem[], options?: Layercake.LayoutOptions): Layercake.LayoutBounds[], Layercake.LayoutBounds
---@field align fun(items: Layercake.LayoutItem[], options?: Layercake.LayoutOptions): Layercake.LayoutBounds[], Layercake.LayoutBounds
---@field distribute fun(items: Layercake.LayoutItem[], options?: Layercake.LayoutOptions): Layercake.LayoutBounds[], Layercake.LayoutBounds
---@field fit fun(source: Layercake.Size, target: Layercake.Box, options?: Layercake.FitOptions): Layercake.FitPlacement, Layercake.LayoutBounds
---@field anchor fun(source: Layercake.Size, target: Layercake.Box, options?: Layercake.AnchorOptions): Layercake.LayoutBounds
