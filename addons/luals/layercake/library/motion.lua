---@meta

---@alias Layercake.MotionFamily 'entrance'|'exit'|'emphasis'|'loop'|'layout'|'media'|'annotation'|'morph'|'assembly'|'particles'

---@class Layercake.MotionStyle<F>
---@field __layercake_type 'motion-style'
---@field family F
---@field name string
---@field params table<string, unknown>

---@class Layercake.MotionTrack
---@field style Layercake.MotionStyle<Layercake.MotionFamily>
---@field name? string
---@field at? Layercake.ReactiveTime
---@field cue? Layercake.Cue
---@field duration? Layercake.ReactiveTime
---@field period? Layercake.ReactiveTime For loop styles.
---@field easing? Layercake.Easing
---@field from? table<string, number> Available for entrance and exit fades.
---@field to? table<string, number> Available for entrance and exit fades.

---@class Layercake.MotionOffset
---@field x? Layercake.NumberValue
---@field y? Layercake.NumberValue

---@class Layercake.MotionScale
---@field scale? Layercake.NumberValue

---@class Layercake.MotionFlip
---@field axis? 'x'|'y'
---@field angle? Layercake.NumberValue

---@class Layercake.MotionReveal
---@field direction? 'left'|'right'|'top'|'bottom'
---@field feather? Layercake.NumberValue

---@class Layercake.MotionCollapse
---@field axis? 'x'|'y'|'both'

---@class Layercake.MotionEdgeStyles<F>
---@field styles ('fade'|'slide'|'scale'|'flip'|'reveal'|'collapse')[]
---@field fade fun(options?: {}): Layercake.MotionStyle<F>
---@field slide fun(options?: Layercake.MotionOffset): Layercake.MotionStyle<F>
---@field scale fun(options?: Layercake.MotionScale): Layercake.MotionStyle<F>
---@field flip fun(options?: Layercake.MotionFlip): Layercake.MotionStyle<F>
---@field reveal fun(options?: Layercake.MotionReveal): Layercake.MotionStyle<F>
---@field collapse fun(options?: Layercake.MotionCollapse): Layercake.MotionStyle<F>

---@class Layercake.MotionPulse
---@field amount? Layercake.NumberValue
---@field cycles? Layercake.NumberValue

---@class Layercake.MotionShake: Layercake.MotionOffset
---@field cycles? Layercake.NumberValue

---@class Layercake.MotionBounce
---@field height? Layercake.NumberValue
---@field bounces? Layercake.NumberValue

---@class Layercake.MotionFlash
---@field opacity? Layercake.NumberValue
---@field cycles? Layercake.NumberValue

---@class Layercake.MotionSpotlight
---@field radius? Layercake.NumberValue
---@field strength? Layercake.NumberValue
---@field color? Layercake.StringValue

---@class Layercake.MotionEmphasis
---@field styles ('pulse'|'shake'|'bounce'|'flash'|'spotlight')[]
---@field pulse fun(options?: Layercake.MotionPulse): Layercake.MotionStyle<'emphasis'>
---@field shake fun(options?: Layercake.MotionShake): Layercake.MotionStyle<'emphasis'>
---@field bounce fun(options?: Layercake.MotionBounce): Layercake.MotionStyle<'emphasis'>
---@field flash fun(options?: Layercake.MotionFlash): Layercake.MotionStyle<'emphasis'>
---@field spotlight fun(options?: Layercake.MotionSpotlight): Layercake.MotionStyle<'emphasis'>

---@class Layercake.MotionPhase
---@field phase? Layercake.NumberValue

---@class Layercake.MotionFloat: Layercake.MotionPhase, Layercake.MotionOffset

---@class Layercake.MotionBreathe: Layercake.MotionPhase
---@field amount? Layercake.NumberValue

---@class Layercake.MotionOrbit: Layercake.MotionPhase
---@field radius_x? Layercake.NumberValue
---@field radius_y? Layercake.NumberValue

---@class Layercake.MotionSway: Layercake.MotionPhase
---@field angle? Layercake.NumberValue

---@class Layercake.MotionLoop
---@field styles ('float'|'breathe'|'orbit'|'sway'|'scroll')[]
---@field float fun(options?: Layercake.MotionFloat): Layercake.MotionStyle<'loop'>
---@field breathe fun(options?: Layercake.MotionBreathe): Layercake.MotionStyle<'loop'>
---@field orbit fun(options?: Layercake.MotionOrbit): Layercake.MotionStyle<'loop'>
---@field sway fun(options?: Layercake.MotionSway): Layercake.MotionStyle<'loop'>
---@field scroll fun(options?: Layercake.MotionFloat): Layercake.MotionStyle<'loop'>

---@class Layercake.MotionLayoutOptions
---@field x? Layercake.NumberValue
---@field y? Layercake.NumberValue
---@field width? Layercake.NumberValue
---@field height? Layercake.NumberValue
---@field padding? Layercake.NumberValue
---@field gap? Layercake.NumberValue
---@field gap_x? Layercake.NumberValue
---@field gap_y? Layercake.NumberValue
---@field columns? integer
---@field direction? 'row'|'column'
---@field align? Layercake.LayoutAlignment
---@field align_x? Layercake.LayoutAlignment
---@field align_y? Layercake.LayoutAlignment
---@field justify? Layercake.LayoutJustification
---@field order? (string|integer)[]

---@class Layercake.MotionReflow: Layercake.MotionLayoutOptions
---@field kind? Layercake.LayoutKind

---@class Layercake.MotionExpand
---@field width? Layercake.NumberValue
---@field height? Layercake.NumberValue
---@field anchor? 'top_left'|'center'

---@class Layercake.MotionMove: Layercake.MotionOffset
---@field width? Layercake.NumberValue
---@field height? Layercake.NumberValue

---@class Layercake.MotionLayout
---@field styles ('grid'|'reorder'|'reflow'|'expand'|'move')[]
---@field grid fun(options?: Layercake.MotionLayoutOptions): Layercake.MotionStyle<'layout'>
---@field reorder fun(options?: Layercake.MotionLayoutOptions): Layercake.MotionStyle<'layout'>
---@field reflow fun(options?: Layercake.MotionReflow): Layercake.MotionStyle<'layout'>
---@field expand fun(options?: Layercake.MotionExpand): Layercake.MotionStyle<'layout'>
---@field move fun(options?: Layercake.MotionMove): Layercake.MotionStyle<'layout'>

---@class Layercake.MotionPanZoom: Layercake.MotionOffset, Layercake.MotionScale

---@class Layercake.MotionMediaFrame: Layercake.MotionMove
---@field fit? 'cover'|'contain'

---@class Layercake.MotionParallax: Layercake.MotionOffset
---@field depths? number[]

---@class Layercake.MotionMediaSequence
---@field sources string[]
---@field fps? Layercake.NumberValue
---@field loop? boolean

---@class Layercake.MotionMedia
---@field styles ('pan_zoom'|'scroll'|'frame'|'parallax'|'sequence')[]
---@field pan_zoom fun(options?: Layercake.MotionPanZoom): Layercake.MotionStyle<'media'>
---@field scroll fun(options?: Layercake.MotionOffset): Layercake.MotionStyle<'media'>
---@field frame fun(options?: Layercake.MotionMediaFrame): Layercake.MotionStyle<'media'>
---@field parallax fun(options?: Layercake.MotionParallax): Layercake.MotionStyle<'media'>
---@field sequence fun(options: Layercake.MotionMediaSequence): Layercake.MotionStyle<'media'>

---@class Layercake.MotionAnnotation
---@field styles ('draw'|'erase')[]
---@field draw fun(options?: {}): Layercake.MotionStyle<'annotation'>
---@field erase fun(options?: {}): Layercake.MotionStyle<'annotation'>

---@class Layercake.PathMorphOptions
---@field to Layercake.PathGeometry
---@field samples? integer

---@class Layercake.SvgMorphOptions
---@field to string
---@field samples? integer

---@class Layercake.MotionMorph
---@field styles ('path'|'svg')[]
---@field path fun(options: Layercake.PathMorphOptions): Layercake.MotionStyle<'morph'>
---@field svg fun(options: Layercake.SvgMorphOptions): Layercake.MotionStyle<'morph'>

---@class Layercake.AssemblyTiming
---@field stagger? Layercake.NumberValue

---@class Layercake.AssemblyDiagram: Layercake.AssemblyTiming
---@field scale? Layercake.NumberValue

---@class Layercake.AssemblyScatter: Layercake.AssemblyDiagram
---@field distance? Layercake.NumberValue
---@field rotation? Layercake.NumberValue
---@field seed? string|number

---@class Layercake.AssemblyCascade: Layercake.AssemblyDiagram
---@field direction? 'left'|'right'|'top'|'bottom'
---@field distance? Layercake.NumberValue

---@class Layercake.MotionAssembly
---@field styles ('scatter'|'cascade'|'connect'|'diagram')[]
---@field scatter fun(options?: Layercake.AssemblyScatter): Layercake.MotionStyle<'assembly'>
---@field cascade fun(options?: Layercake.AssemblyCascade): Layercake.MotionStyle<'assembly'>
---@field connect fun(options?: Layercake.AssemblyTiming): Layercake.MotionStyle<'assembly'>
---@field diagram fun(options?: Layercake.AssemblyDiagram): Layercake.MotionStyle<'assembly'>

---@class Layercake.Motion
---@field entrance Layercake.MotionEdgeStyles<'entrance'>
---@field exit Layercake.MotionEdgeStyles<'exit'>
---@field emphasis Layercake.MotionEmphasis
---@field loop Layercake.MotionLoop
---@field layout Layercake.MotionLayout
---@field media Layercake.MotionMedia
---@field annotation Layercake.MotionAnnotation
---@field morph Layercake.MotionMorph
---@field assembly Layercake.MotionAssembly
