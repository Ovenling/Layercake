---@meta

---@alias Layercake.BlendMode 'normal'|'multiply'|'screen'|'overlay'|'darken'|'lighten'|'color-dodge'|'color-burn'|'hard-light'|'soft-light'|'difference'|'exclusion'|'add'|'plus'|'subtract'
---@alias Layercake.Paint Layercake.StringValue
---@alias Layercake.ShaderUniform number|string|boolean|number[]|Layercake.Value<number>|Layercake.Value<string>|Layercake.Value<boolean>|Layercake.Value<number[]>
---@alias Layercake.ShaderParams table<string, Layercake.ShaderUniform>
---@alias Layercake.MeshShape 'box'|'sphere'|'cylinder'|'cone'|'plane'

---@class Layercake.NodeTree
---@field type string Native primitive name.
---@field props? table<string, unknown>
---@field children? Layercake.NodeTree[]

---@class Layercake.GroupOptions: Layercake.FlatNodeOptions

---@class Layercake.ShapeOptions: Layercake.FlatNodeOptions
---@field fill? Layercake.Paint
---@field stroke? Layercake.Paint
---@field stroke_width? Layercake.NumberValue
---@field stroke_cap? 'flat'|'square'|'round'|'butt'
---@field stroke_join? 'miter'|'bevel'|'round'
---@field trim_start? Layercake.NumberValue
---@field trim_end? Layercake.NumberValue
---@field trim_offset? Layercake.NumberValue
---@field gradient? Layercake.StringValue
---@field gradient_start_x? Layercake.NumberValue
---@field gradient_start_y? Layercake.NumberValue
---@field gradient_end_x? Layercake.NumberValue
---@field gradient_end_y? Layercake.NumberValue
---@field gradient_center_x? Layercake.NumberValue
---@field gradient_center_y? Layercake.NumberValue
---@field gradient_radius? Layercake.NumberValue
---@field shadow_color? Layercake.Paint
---@field shadow_blur? Layercake.NumberValue
---@field shadow_offset_x? Layercake.NumberValue
---@field shadow_offset_y? Layercake.NumberValue
---@field stroke_dash_array? string|number[]
---@field stroke_dash_offset? Layercake.NumberValue

---@class Layercake.RectangleOptions: Layercake.ShapeOptions
---@field radius? Layercake.NumberValue
---@field border_color? Layercake.Paint
---@field border_width? Layercake.NumberValue

---@class Layercake.EllipseOptions: Layercake.ShapeOptions

---@class Layercake.LineOptions: Layercake.ShapeOptions
---@field x1 number Start x coordinate.
---@field y1 number Start y coordinate.
---@field x2 number End x coordinate.
---@field y2 number End y coordinate.

---@class Layercake.PathOptions: Layercake.ShapeOptions
---@field data? string|Layercake.PathGeometry|Layercake.Value<string>|Layercake.Value<Layercake.PathGeometry>
---@field fill_rule? 'nonzero'|'evenodd'|'winding'|'odd-even'
---@field stroke_miter_limit? Layercake.NumberValue

---@class Layercake.PolygonOptions: Layercake.ShapeOptions
---@field points? Layercake.NumberValue Number of vertices.
---@field radius? Layercake.NumberValue Distance from the center to a vertex, in pixels.
---@field roundness? Layercake.NumberValue Corner rounding.
---@field shape_rotation? Layercake.NumberValue The polygon's orientation in degrees.

---@class Layercake.StarOptions: Layercake.ShapeOptions
---@field points? Layercake.NumberValue
---@field inner_radius? Layercake.NumberValue
---@field outer_radius? Layercake.NumberValue
---@field inner_roundness? Layercake.NumberValue
---@field outer_roundness? Layercake.NumberValue

---@class Layercake.TextOptions: Layercake.FlatNodeOptions
---@field text? Layercake.StringValue
---@field color? Layercake.StringValue
---@field font_family? Layercake.StringValue
---@field font_size? Layercake.NumberValue
---@field font_weight? Layercake.NumberValue
---@field font_style? 'normal'|'italic'|'oblique'|Layercake.Value<string>
---@field font_stretch? Layercake.NumberValue
---@field font_ligatures? Layercake.BooleanValue
---@field letter_spacing? Layercake.NumberValue
---@field line_height? Layercake.NumberValue
---@field max_lines? Layercake.NumberValue
---@field text_align? 'left'|'center'|'right'|'justify'|Layercake.Value<string>
---@field vertical_align? 'top'|'center'|'bottom'|Layercake.Value<string>
---@field wrap? 'none'|'word'|'anywhere'|'word_or_anywhere'|'word-or-anywhere'|Layercake.Value<string>
---@field selector? Layercake.TextSelector
---@field selector_unit? 'character'|'word'|'line'
---@field selector_start? Layercake.NumberValue
---@field selector_end? Layercake.NumberValue
---@field selector_offset? Layercake.NumberValue
---@field selector_smoothness? Layercake.NumberValue
---@field selector_background_transition? 'fade'|'move'
---@field selector_background_duration? Layercake.NumberValue
---@field animate_x? Layercake.NumberValue
---@field animate_y? Layercake.NumberValue
---@field animate_rotation? Layercake.NumberValue
---@field animate_scale? Layercake.NumberValue
---@field animate_opacity? Layercake.NumberValue
---@field animate_tracking? Layercake.NumberValue
---@field animate_color? Layercake.StringValue
---@field animate_background_color? Layercake.StringValue
---@field animate_background_padding_x? Layercake.NumberValue
---@field animate_background_padding_y? Layercake.NumberValue
---@field animate_background_radius? Layercake.NumberValue
---@field outline_color? Layercake.StringValue
---@field outline_width? Layercake.NumberValue
---@field background_color? Layercake.StringValue
---@field background_padding_x? Layercake.NumberValue
---@field background_padding_y? Layercake.NumberValue
---@field background_radius? Layercake.NumberValue

---@alias Layercake.SelectorTimestamp number|Layercake.Seconds
---@alias Layercake.TextSelector Layercake.NumberValue|table<integer, Layercake.SelectorTimestamp|Layercake.SelectorTimestamp[]>

---@class Layercake.RichTextOptions: Layercake.TextOptions

---@class Layercake.ImageOptions: Layercake.FlatNodeOptions
---@field src? Layercake.StringValue
---@field image_width? Layercake.NumberValue
---@field image_height? Layercake.NumberValue
---@field source_time? Layercake.NumberValue

---@class Layercake.MaskOptions: Layercake.FlatNodeOptions
---@field mode? 'intersect'|'add'|'subtract'|'exclude'
---@field shape? 'Rectangle'|'Ellipse'|'Path'
---@field data? string|Layercake.PathGeometry
---@field radius? Layercake.NumberValue
---@field mask_opacity? Layercake.NumberValue
---@field feather? Layercake.NumberValue
---@field expansion? Layercake.NumberValue

---@class Layercake.BooleanOptions: Layercake.ShapeOptions
---@field operation? 'union'|'subtract'|'intersect'|'xor'

---@class Layercake.ClipOptions: Layercake.GroupOptions
---@field shape? 'Rectangle'|'Ellipse'|'Path'
---@field data? string|Layercake.PathGeometry
---@field radius? Layercake.NumberValue

---@class Layercake.ShaderOptions: Layercake.FlatNodeOptions
---@field source? Layercake.ShaderBackground|Layercake.GeneratedGraphic|string
---@field uniforms? Layercake.ShaderParams
---@field src? Layercake.StringValue

---@class Layercake.ShaderToyOptions: Layercake.FlatNodeOptions
---@field code? string GLSL Image shader; supply code or code_file.
---@field code_file? string
---@field common? string GLSL Common pass source.
---@field common_file? string
---@field channels? table<integer, string> Up to four image paths.
---@field uniforms? Layercake.ShaderParams
---@field mouse? number[]
---@field date? number[]

---@class Layercake.CodeOptions: Layercake.FlatNodeOptions
---@field width? number
---@field height? number
---@field code? string
---@field language? string
---@field theme? string
---@field tab_size? integer
---@field font_family? string
---@field font_size? number
---@field font_weight? number
---@field line_height? number
---@field padding_x? number
---@field padding_y? number
---@field background_opacity? number
---@field radius? number

---@class Layercake.PlaybackOptions
---@field from? number
---@field duration? number
---@field trim_before? number
---@field trim_after? number
---@field playback_rate? number
---@field loop? boolean

---@class Layercake.VideoPlaybackOptions: Layercake.PlaybackOptions
---@field volume? number|fun(ctx: Layercake.Context): number
---@field muted? boolean
---@field fade_in? number
---@field fade_out? number

---@class Layercake.VideoOptions: Layercake.ImageOptions, Layercake.VideoPlaybackOptions
---@field src string

---@class Layercake.AnimatedAssetOptions: Layercake.ImageOptions, Layercake.PlaybackOptions
---@field src string

---@class Layercake.MediaOptions: Layercake.ClipOptions
---@field width number
---@field height number
---@field src string
---@field kind? 'image'|'video'
---@field fit? 'cover'|'contain'|'width'|'height'
---@field playback? Layercake.VideoPlaybackOptions Video timing only.

---@class Layercake.VectorOptions: Layercake.GroupOptions
---@field width number
---@field height number
---@field src string
---@field capacity? integer Maximum number of retained SVG layers.

---@class Layercake.AnnotationOptions: Layercake.FlatNodeOptions
---@field kind? 'arrow'|'circle'|'ellipse'|'highlight'|'callout'
---@field color? string
---@field stroke_width? number
---@field hand_drawn? boolean
---@field roughness? number
---@field seed? string|number
---@field text? string
---@field font_size? number
---@field font_family? string
---@field text_color? string
---@field label_width? number
---@field label_height? number
---@field label_fill? string
---@field head_size? number
---@field fill_opacity? number
---@field radius? number
---@field reveal_content_after_draw? boolean
---@field animate? boolean

---@class Layercake.ParticleFieldOptions: Layercake.AttachmentOptions
---@field x? Layercake.NumberValue
---@field y? Layercake.NumberValue
---@field width number
---@field height number
---@field name? string
---@field opacity? Layercake.NumberValue
---@field effects? Layercake.EffectDescriptor[]
---@field rotation? Layercake.NumberValue
---@field scale? Layercake.NumberValue
---@field scale_x? Layercake.NumberValue
---@field scale_y? Layercake.NumberValue
---@field anchor_x? Layercake.NumberValue
---@field anchor_y? Layercake.NumberValue
---@field capacity? integer
---@field style? Layercake.MotionStyle<'particles'>
---@field at? Layercake.ReactiveTime
---@field cue? Layercake.Cue
---@field duration? Layercake.ReactiveTime

---@class Layercake.Vector3XYZ
---@field x Layercake.NumberValue
---@field y Layercake.NumberValue
---@field z Layercake.NumberValue

---@class Layercake.Vector3Tuple
---@field [1] Layercake.NumberValue
---@field [2] Layercake.NumberValue
---@field [3] Layercake.NumberValue

---@alias Layercake.Vector3 Layercake.Vector3XYZ|Layercake.Vector3Tuple
---@alias Layercake.Vector3Value Layercake.Vector3|Layercake.Value<Layercake.Vector3>

---@class Layercake.Scene3DOptions: Layercake.FlatNodeOptions
---@field background? Layercake.StringValue
---@field transparent? Layercake.BooleanValue
---@field supersampling? Layercake.NumberValue
---@field light_probe? Layercake.StringValue
---@field probe_exposure? Layercake.NumberValue
---@field specular_aa? Layercake.BooleanValue
---@field antialiasing? 'msaa'|'ssaa'|Layercake.Value<string>

---@class Layercake.Group3DOptions: Layercake.AttachmentOptions
---@field name? string
---@field position? Layercake.Vector3Value
---@field rotation? Layercake.Vector3Value
---@field scale? number|Layercake.Vector3Value|Layercake.Value<number>
---@field opacity? Layercake.NumberValue
---@field visible? Layercake.BooleanValue

---@class Layercake.Sequence3DOptions: Layercake.Group3DOptions
---@field start? number
---@field duration number
---@field setup? fun(stage: Layercake.Sequence3D<Layercake.Children>): Layercake.FrameCallback?
---@field time_origin? number
---@field hold_start? number
---@field hold_end? number

---@class Layercake.CameraOptions: Layercake.Group3DOptions
---@field projection? 'perspective'|'orthographic'|Layercake.Value<string>
---@field look_at? Layercake.Vector3Value
---@field fov? Layercake.NumberValue
---@field near? Layercake.NumberValue
---@field far? Layercake.NumberValue
---@field zoom? Layercake.NumberValue
---@field active? Layercake.BooleanValue

---@class Layercake.MeshMaterial
---@field color? Layercake.StringValue
---@field metalness? Layercake.NumberValue
---@field roughness? Layercake.NumberValue
---@field opacity? Layercake.NumberValue
---@field emissive? Layercake.Vector3Value
---@field unlit? Layercake.BooleanValue
---@field double_sided? Layercake.BooleanValue
---@field texture? Layercake.StringValue
---@field normal_map? Layercake.StringValue
---@field roughness_map? Layercake.StringValue
---@field metalness_map? Layercake.StringValue

---@class Layercake.MeshOptions: Layercake.Group3DOptions
---@field geometry? Layercake.MeshShape|Layercake.Value<string>
---@field material? Layercake.MeshMaterial|Layercake.Value<Layercake.MeshMaterial>
---@field cast_shadow? Layercake.BooleanValue
---@field receive_shadow? Layercake.BooleanValue

---@class Layercake.ModelAnimation
---@field clip? string|integer
---@field time? Layercake.NumberValue
---@field loop? Layercake.BooleanValue

---@class Layercake.ModelPatch: Layercake.Group3DOptions
---@field cast_shadow? Layercake.BooleanValue
---@field receive_shadow? Layercake.BooleanValue
---@field src? string
---@field animation? Layercake.ModelAnimation|false

---@class Layercake.ModelOptions: Layercake.ModelPatch
---@field src string

---@class Layercake.LightOptions: Layercake.Group3DOptions
---@field kind? 'directional'|'point'|'spot'|Layercake.Value<string>
---@field color? Layercake.StringValue
---@field ambient? Layercake.StringValue
---@field intensity? Layercake.NumberValue
---@field shadows? Layercake.BooleanValue
---@field shadow_strength? Layercake.NumberValue
---@field angle? Layercake.NumberValue
---@field inner_angle? Layercake.NumberValue
