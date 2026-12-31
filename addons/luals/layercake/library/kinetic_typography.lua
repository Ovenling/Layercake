---@meta

---@alias Layercake.TextEntranceName 'quiet_rise'|'elastic_pop'|'ribbon_reveal'|'focus_bloom'|'flip_cascade'|'echo_slide'|'outline_fill'|'word_relay'|'slice_assemble'|'line_led_reveal'|'sweep_relay'|'hinge_duet'|'cursor_conversation'|'arc_assembly'|'stretch_snap'|'type_rush'|'tracking_snap'|'center_fold'|'glyph_swirl'|'word_fan'|'outline_resolve'

---@class Layercake.TextEntranceStyle
---@field name Layercake.TextEntranceName

---@class (exact) Layercake.TextEntranceEmptyControls

---@class Layercake.RibbonRevealOptions
---@field padding? number

---@class Layercake.EchoSlideOptions
---@field echo_color_1? string
---@field echo_color_2? string

---@class Layercake.OutlineFillOptions
---@field stroke_width? number

---@class Layercake.SliceAssembleOptions
---@field slices? integer

---@class Layercake.LineLedRevealOptions
---@field mark_width? number
---@field line_thickness? number
---@field gap? number

---@class Layercake.SweepRelayOptions
---@field subtext_delay? number
---@field subtext_duration? number

---@class Layercake.PairedTextEntranceOptions: Layercake.SweepRelayOptions
---@field header_duration? number

---@class Layercake.ArcAssemblyOptions: Layercake.PairedTextEntranceOptions
---@field subtext_stagger? number
---@field arc_x? number
---@field arc_y? number
---@field arc_angle? number

---@class Layercake.StretchSnapOptions
---@field stretch? number Initial vertical stretch, 1-6; defaults to 2.8.
---@field overshoot? number Spring overshoot, 0-0.5; defaults to 0.1.

---@class Layercake.TypeRushOptions
---@field depth? number Apparent approach depth, 1-12; defaults to 4.
---@field blur? number Initial blur in pixels, 0-64; defaults to 18.
---@field overshoot? number Scale overshoot, 0-0.5; defaults to 0.08.

---@class Layercake.TrackingSnapOptions
---@field tracking? number Initial extra spacing in em units, 0-4; defaults to 0.65.

---@class Layercake.CenterFoldOptions
---@field fold_angle? number Initial hinge angle, 1-85 degrees; defaults to 75.
---@field perspective? number Perspective distance as a multiple of ink width, 1-8; defaults to 2. Minimum distance 1024 pixels.

---@class Layercake.GlyphSwirlOptions
---@field radius? number Initial spiral radius, 0-2048 pixels; defaults to 160.
---@field turns? number Spiral revolutions, 0-3; defaults to 0.75.
---@field tilt? number Initial glyph rotation, 0-180 degrees; defaults to 45.

---@class Layercake.WordFanOptions
---@field spread? number Maximum fan angle, 0-85 degrees; defaults to 50.
---@field radius? number Fan displacement radius, 0-2048 pixels; defaults to 180.

---@class Layercake.OutlineResolveOptions
---@field stretch_x? number Maximum initial advance-width factor, 1-8; defaults to 4.
---@field stretch_y? number Maximum initial height factor, 1-12; defaults to 6.
---@field travel? number Horizontal travel in layout widths, 0-3; defaults to 1.
---@field stroke_width? number Constant outline width, 0.25-12 canvas pixels; defaults to 1.2.
---@field settle_at? number Geometry completion fraction, 0.2-1; defaults to 0.9. Includes stagger.
---@field fill_start? number Fill-start fraction, 0-0.99; defaults to 0.82.
---@field outline_color? string Defaults to each line's color, preserving alpha.

---@class Layercake.TextEntranceStyles
---@field styles Layercake.TextEntranceName[]
---@field quiet_rise fun(options?: Layercake.TextEntranceEmptyControls): Layercake.TextEntranceStyle
---@field elastic_pop fun(options?: Layercake.TextEntranceEmptyControls): Layercake.TextEntranceStyle
---@field ribbon_reveal fun(options?: Layercake.RibbonRevealOptions): Layercake.TextEntranceStyle
---@field focus_bloom fun(options?: Layercake.TextEntranceEmptyControls): Layercake.TextEntranceStyle
---@field flip_cascade fun(options?: Layercake.TextEntranceEmptyControls): Layercake.TextEntranceStyle
---@field echo_slide fun(options?: Layercake.EchoSlideOptions): Layercake.TextEntranceStyle
---@field outline_fill fun(options?: Layercake.OutlineFillOptions): Layercake.TextEntranceStyle
---@field word_relay fun(options?: Layercake.TextEntranceEmptyControls): Layercake.TextEntranceStyle
---@field slice_assemble fun(options?: Layercake.SliceAssembleOptions): Layercake.TextEntranceStyle
---@field line_led_reveal fun(options?: Layercake.LineLedRevealOptions): Layercake.TextEntranceStyle
---@field sweep_relay fun(options?: Layercake.SweepRelayOptions): Layercake.TextEntranceStyle
---@field hinge_duet fun(options?: Layercake.PairedTextEntranceOptions): Layercake.TextEntranceStyle
---@field cursor_conversation fun(options?: Layercake.PairedTextEntranceOptions): Layercake.TextEntranceStyle
---@field arc_assembly fun(options?: Layercake.ArcAssemblyOptions): Layercake.TextEntranceStyle
---@field stretch_snap fun(options?: Layercake.StretchSnapOptions): Layercake.TextEntranceStyle
---@field type_rush fun(options?: Layercake.TypeRushOptions): Layercake.TextEntranceStyle
---@field tracking_snap fun(options?: Layercake.TrackingSnapOptions): Layercake.TextEntranceStyle
---@field center_fold fun(options?: Layercake.CenterFoldOptions): Layercake.TextEntranceStyle
---@field glyph_swirl fun(options?: Layercake.GlyphSwirlOptions): Layercake.TextEntranceStyle
---@field word_fan fun(options?: Layercake.WordFanOptions): Layercake.TextEntranceStyle
---@field outline_resolve fun(options?: Layercake.OutlineResolveOptions): Layercake.TextEntranceStyle

---@class Layercake.TextEntranceFields
---@field text string Explicit newlines; text is shaped once during setup.
---@field subtext? string Supported by the paired headline/subheader styles.
---@field x? number
---@field y? number
---@field width? number
---@field layer_id? string
---@field font_size? integer
---@field font_family? string
---@field font_weight? integer
---@field font_style? 'normal'|'italic'|'oblique'
---@field font_stretch? number
---@field letter_spacing? number
---@field text_align? 'left'|'center'|'right'
---@field color? string
---@field accent? string
---@field line_colors? string[]
---@field line_height? number
---@field fit? boolean
---@field start? number Scene-local seconds.
---@field duration? number Total entrance duration, including stagger.
---@field stagger? number Seconds per animated unit.
---@field exit_at? number Scene-local exit start, at or after entrance completion.
---@field exit_duration? number Defaults to entrance duration.
---@field exit_mode? 'opposite'|'reverse'
---@field subtext_align? 'left'|'center'|'right'
---@field subtext_gap? number
---@field subtext_font_family? string
---@field subtext_font_size? integer
---@field subtext_font_weight? integer
---@field subtext_font_stretch? number
---@field subtext_color? string

---@class Layercake.TextEntranceOptions: Layercake.TextEntranceFields, Layercake.AttachmentOptions
---@field style? Layercake.TextEntranceStyle Defaults to quiet_rise.

---@class Layercake.TextEntranceTiming
---@field duration number
---@field exit_at? number
---@field exit_duration? number
---@field exit_mode 'opposite'|'reverse'
---@field font_size integer
---@field width number Fitted ink width.
---@field height number
---@field style Layercake.TextEntranceName

---@class Layercake.TextEntranceParts
---@field lines (Layercake.Group|Layercake.Path)[]
---@field clips Layercake.Clip[]
---@field glyphs (Layercake.Group|Layercake.Path)[]
---@field ribbons Layercake.Rectangle[]
---@field echoes Layercake.Path[]
---@field slices Layercake.Path[]
---@field outlines Layercake.Path[]
---@field settled Layercake.Path[]
---@field words Layercake.Group[]
---@field carets Layercake.Rectangle[]
---@field folds Layercake.Path[]
---@field fills Layercake.Path[]
---@field line? Layercake.Rectangle
---@field underline? Layercake.Rectangle
---@field subtext? Layercake.Group|Layercake.Path

---@class Layercake.RadarTextWord
---@field text string An atomic detection; may contain multiple words.
---@field x number Visible text center in local canvas pixels.
---@field y number Visible text center in local canvas pixels.
---@field font_size? integer
---@field font_weight? integer
---@field color? string
---@field rotation? number Degrees around the word center.

---@class Layercake.RadarTextOptions: Layercake.NodeOptions
---@field words Layercake.RadarTextWord[] Dense array of 1-128 detections.
---@field width? number Fixed canvas width; defaults to 960.
---@field height? number Fixed canvas height; defaults to 540.
---@field font_size? integer Defaults to 48.
---@field font_family? string
---@field font_weight? integer Defaults to 600.
---@field color? string
---@field start? number First scan start in scene-local seconds; defaults to 0.
---@field period? number Positive seconds per revolution; defaults to 3.
---@field fade_duration? number Positive seconds until invisible, at most period; defaults to 0.75*period.
---@field max_blur? number Blur at disappearance, 0-64 pixels; defaults to 14.
---@field center_x? number Normalized scan origin, 0-1; defaults to 0.5.
---@field center_y? number Normalized scan origin, 0-1; defaults to 0.5.
---@field start_angle? number Degrees; defaults to -90 (up).
---@field clockwise? boolean Defaults to true.
---@field show_scan? boolean Show beam and trail; defaults to true.
---@field sweep_color? string
---@field rings? integer Faint ring count, 0-8; defaults to 3.
---@field extend_scan? boolean Reach all canvas corners and detect words outside the outer ring; defaults to false.

---@class Layercake.OrbitRingsOptions: Layercake.NodeOptions
---@field text string One-line phrase repeated around each ring.
---@field width? number Defaults to 640.
---@field height? number Defaults to 640.
---@field rings? integer 1-8; defaults to 3.
---@field radius? number Outer baseline radius; defaults to 0.44*min(width,height).
---@field inner_radius? number Inner baseline radius; defaults to 0.4*radius.
---@field font_size? integer Outer ring size, 1-512; defaults to 40. Inner rings scale proportionally.
---@field font_family? string Theme font family.
---@field font_weight? integer Defaults to 500.
---@field color? string Theme foreground.
---@field ring_colors? string[] Optional colors in inner-to-outer order.
---@field period? number Seconds per revolution; defaults to 12.
---@field start? number Scene-local start; defaults to 0.
---@field start_angle? number Degrees; defaults to -90.
---@field clockwise? boolean Defaults to true.
---@field alternate? boolean Alternate spin direction between rings; defaults to true.
---@field entrance_duration? number Seconds to fade and scale into place; 0 disables entrance, defaults to 0.8.

---@class Layercake.GlintTextOptions: Layercake.NodeOptions
---@field text string Nonempty one-line headline with visible outlines.
---@field width? number Layout width; defaults to 960.
---@field font_size? integer 1-512; defaults to 96.
---@field font_family? string Theme font family.
---@field font_weight? integer 1-1000; defaults to 500.
---@field color? string Theme foreground; alpha is preserved through the sweep.
---@field shine_color? string Highlight and starburst color; defaults to white.
---@field strength? number Highlight strength, 0-1; defaults to 0.8.
---@field period? number Seconds per pass, at least 0.001; defaults to 3.
---@field start? number Scene-local sweep start; defaults to 0. Text is visible before the sweep.
---@field band_width? number Positive highlight width in pixels; defaults to 0.4*fitted_font_size.
---@field angle? number Sweep normal angle in degrees, -60 to 60; defaults to -20.
---@field sparkles? integer 0-16 four-point starbursts; defaults to 4.
---@field sparkle_size? number Positive starburst radius; defaults to 0.12*fitted_font_size.
---@field fit? boolean Fit visible ink within width; defaults to true.
---@field text_align? 'left'|'center'|'right' Defaults to left.

---@class Layercake.MirrorTitleOptions: Layercake.NodeOptions
---@field text string Nonempty one-line headline with visible outlines.
---@field width? number Layout width, 1-100000 pixels; defaults to 960.
---@field font_size? integer 1-512; defaults to 96.
---@field font_family? string Theme font family.
---@field font_weight? integer 1-1000; defaults to 500.
---@field color? string Theme foreground, preserving alpha.
---@field gap? number Gap below visible title ink, 0-100000 pixels; defaults to 8.
---@field reflection_opacity? number Reflection opacity, 0-1; defaults to 0.35.
---@field reflection_scale? number Vertical reflection compression, 0.1-1; defaults to 0.75.
---@field drift? number Horizontal reflection drift, 0-64 pixels; defaults to 2. Can extend beyond the layout width.
---@field period? number Drift cycle in seconds, at least 0.001; defaults to 4.
---@field start? number Scene-local drift start; defaults to 0. Title and reflection are visible beforehand.
---@field fit? boolean Fit visible ink within width; defaults to true.
---@field text_align? 'left'|'center'|'right' Defaults to left.

---@class Layercake.OutlineTunnelOptions: Layercake.NodeOptions
---@field text string Nonempty one-line headline with visible outlines.
---@field width? number Layout width, 1-100000 pixels; defaults to 960.
---@field font_size? integer 1-512; defaults to 96.
---@field font_family? string Theme font family.
---@field font_weight? integer 1-1000; defaults to 500.
---@field color? string Theme foreground; original text alpha is preserved.
---@field outline_color? string Defaults to the text color.
---@field echoes? integer Expanding outline copies, 1-8; defaults to 4.
---@field spread? number Additional scale at the end of a pass, 0-4; defaults to 1.6. Copies may overhang the layout.
---@field strength? number Echo opacity multiplier, 0-1; defaults to 0.45.
---@field stroke_width? number Constant screen-space outline width, 0.1-20 pixels; defaults to 1.5.
---@field period? number Seconds per expansion cycle, at least 0.001; defaults to 4.
---@field start? number Scene-local echo start, at least zero; defaults to 0. Main title is visible beforehand.
---@field fit? boolean Fit visible ink within width; defaults to true.
---@field text_align? 'left'|'center'|'right' Defaults to left.

---@class Layercake.CounterpointTypeOptions: Layercake.NodeOptions
---@field text string A single line with 1 to 64 words with visible outlines.
---@field width? number Layout width from 1 to 100000 pixels, default 960.
---@field font_size? integer Primary size from 1 to 512 pixels, default 96.
---@field font_family? string Theme font family by default.
---@field font_weight? integer Primary weight from 1 to 1000, default 700.
---@field color? string Theme foreground by default.
---@field alternate_font_family? string Defaults to the system Serif family.
---@field alternate_font_weight? integer Alternate weight from 1 to 1000, default 500.
---@field alternate_scale? number Alternate size multiplier from 0.5 to 2, default 1.25.
---@field alternate_color? string Defaults to the primary color.
---@field gap? number Word gap in pixels before fitting, default 24.
---@field blur? number Maximum blur in pixels from 0 to 64, default 14.
---@field lift? number Vertical travel in pixels from 0 to 300, default 28.
---@field start? number Scene-local start in seconds, default 0.
---@field duration? number Total arrival in seconds including stagger, default 0.72.
---@field stagger? number Word delay in seconds, default 0.06.
---@field exit_at? number Scene-local exit start at or after arrival.
---@field exit_duration? number Exit in seconds, defaults to duration.
---@field exit_mode? 'opposite'|'reverse' Defaults to opposite.
---@field fit? boolean Fit visible ink within width, default true.
---@field text_align? 'left'|'center'|'right' Defaults to center.

---@class Layercake.SpiralTextOptions: Layercake.NodeOptions
---@field text string A single line with visible outlines.
---@field width? number Layout width from 1 to 100000 pixels, default 960.
---@field height? number Layout height from 1 to 100000 pixels, default 720.
---@field font_size? integer Maximum size from 1 to 512 pixels, default 36.
---@field font_family? string Theme font family by default.
---@field font_weight? integer Weight from 1 to 1000, default 700.
---@field color? string Theme foreground by default.
---@field radius? number Outer radius up to half the shorter side, default 42% of that side.
---@field inner_radius? number Nonnegative inner radius smaller than radius, default 23% of radius.
---@field turns? number Spiral turns from 0.5 to 4, default 2.25.
---@field direction? 'inward'|'outward' Defaults to inward.
---@field clockwise? boolean Winding direction of travel, default true.
---@field start_angle? number Entry angle in degrees from the right, default -90.
---@field copies? integer Equally spaced copies from 1 to 8, default 3.
---@field period? number Seconds to travel the full spiral, default 6.
---@field start? number Scene-local motion start in seconds, default 0.
---@field show_path? boolean Show the spiral guide, default false.
---@field path_color? string Guide stroke color, defaults to the theme border.

---@class Layercake.StudyTitleOptions: Layercake.AttachmentOptions
---@field x? number Left position in pixels.
---@field y? number Top position in pixels.
---@field width? number Layout width in pixels.
---@field height? number Layout height in pixels.
---@field opacity? number Root opacity from 0 to 1.
---@field name? string Layer name.
---@field layer_id? string Explicit layer ID.
---@field font_size? integer Maximum font size in pixels before fitting.
---@field font_family? string Primary font family.
---@field font_weight? integer Primary weight from 1 to 1000.
---@field color? string Defaults to the theme foreground.

---@class Layercake.TypeMosaicBlock
---@field text string Single line with visible glyph outlines.
---@field x number Local left coordinate in pixels.
---@field y number Local top coordinate in pixels.
---@field width number Block width in pixels.
---@field height number Block height in pixels.
---@field font_family? string Overrides the mosaic font family.
---@field font_size? integer Overrides the mosaic font size.
---@field font_weight? integer Overrides the mosaic font weight.
---@field color? string Overrides the mosaic color.

---@class Layercake.TypeMosaicOptions: Layercake.StudyTitleOptions
---@field blocks Layercake.TypeMosaicBlock[] Between 1 and 32 blocks within the layout.
---@field start? number Scene-local start in seconds, default 0.
---@field duration? number Total entry time in seconds including stagger, default 0.9.

---@class Layercake.RhythmTitleOptions: Layercake.StudyTitleOptions
---@field font_style? 'normal'|'italic'|'oblique'
---@field font_stretch? integer Font stretch from 50 to 200 percent, default 100.
---@field letter_spacing? number Letter spacing in pixels from -5 to 50, default 0.

---@class Layercake.BeatReplaceCue
---@field at number Scene-local cue time in seconds.
---@field text string Single line with visible glyph outlines.
---@field color? string Overrides the component color for this cue.

---@class Layercake.BeatReplaceOptions: Layercake.RhythmTitleOptions
---@field beats Layercake.BeatReplaceCue[] Between 1 and 64 cues in strictly increasing time order.
---@field period? number Loop length in seconds, greater than the final cue time.
---@field punch? number Extra scale from 0 to 1 at a cue, default 0.16.
---@field punch_duration? number Seconds to settle after a cue, default 0.2.

---@class Layercake.PixelCrashOptions: Layercake.RhythmTitleOptions
---@field text string Single line with visible glyph outlines.
---@field start? number Scene-local glitch start in seconds, default 0.
---@field duration? number Seconds until the intact title returns, default 0.64.
---@field strength? number Fragment displacement strength from 0 to 1.
---@field seed? integer Seed from 0 to 2147483647.
---@field accent? string Debris color.
---@field debris? boolean Add small flying pixels, default true.

---@class Layercake.ZipperTitleOptions: Layercake.RhythmTitleOptions
---@field text string Single line with visible glyph outlines.
---@field start? number Scene-local start in seconds, default 0.
---@field duration? number Seconds to open the zipper, default 1.2.
---@field angle? number Zipper angle in degrees, default -18.
---@field tooth_size? number Tooth size in pixels.
---@field tooth_color? string Metal tooth color.
---@field tape_color? string Backing tape color.
---@field slider_color? string Pull and slider color.

---@class Layercake.TraceTitleOptions: Layercake.StudyTitleOptions
---@field text string One line with visible glyph outlines.
---@field color? string Lit outline color, default theme accent.
---@field start? number Scene-local start in seconds, default 0.
---@field duration? number Seconds to trace the outlines, default 1.4.
---@field stroke_width? number Outline width in pixels from 0.1 to 128, default 2.5.
---@field guide_opacity? number Opacity of the untraced guide from 0 to 1, default 0.24.

---@class Layercake.TypeShuttleOptions: Layercake.RhythmTitleOptions
---@field lines string[] Between 2 and 32 lines with visible glyph outlines.
---@field period? number Seconds for the full loop, default 3.6.
---@field visible_rows? integer Row spacing count from 1 to the lesser of 12 and the number of lines. Defaults to 3 or the number of lines, whichever is smaller.
---@field edge_blur? number Blur radius away from the focus lane from 0 to 24 pixels, default 3.
---@field lane_color? string Color of the fixed lane markers, default theme border.

---@class Layercake.SplitHeadlineOptions: Layercake.StudyTitleOptions
---@field text? string Single line with visible glyph outlines.
---@field start? number Scene-local start in seconds, default 0.
---@field duration? number Motion duration in seconds, default 1.55.
---@field second_text? string Headline that enters below the divider.
---@field bridge_text? string Text between the two headlines.
---@field accent? string Divider and bridge text color.

---@class Layercake.SplitCaptionOptions: Layercake.StudyTitleOptions
---@field text? string Single headline to bisect.
---@field start? number Scene-local start in seconds, default 0.
---@field duration? number Motion duration in seconds, default 1.25.
---@field caption? string Single line revealed inside the gap.
---@field caption_color? string Defaults to the theme accent.
---@field gap? number Final separation in pixels, from 2% to 60% of height.

---@class Layercake.OutlineOffsetOptions: Layercake.RhythmTitleOptions
---@field text? string Headline to register.
---@field start? number Scene-local start in seconds.
---@field duration? number Seconds until the outlines align again.
---@field offset? number Maximum displacement in pixels.
---@field stroke_width? number Outline width in pixels.
---@field accent? string First outline color.
---@field second_color? string Second outline color.

---@class Layercake.RadarTextLayout: Layercake.ComponentDimensions
---@field center_x number
---@field center_y number
---@field radius number Outer ring radius.
---@field scan_radius number May extend beyond the rings.
---@field word_count integer

---@class Layercake.RadarTextParts
---@field words Layercake.Group[]
---@field rings Layercake.Ellipse[]
---@field trail Layercake.Path[]
---@field scan Layercake.Group
---@field beam Layercake.Path

---@class Layercake.OrbitRingsLayout: Layercake.ComponentDimensions
---@field radius number
---@field inner_radius number
---@field rings integer

---@class Layercake.OrbitRingsParts
---@field rings Layercake.Group[]
---@field text Layercake.TextOnPath<Layercake.Children, Layercake.TextOnPathParts>[]

---@class Layercake.FittedTitleLayout: Layercake.InkComponentLayout
---@field font_size number Effective size after fitting.

---@class Layercake.GlintTextParts
---@field sparkles Layercake.Path[]
---@field ink Layercake.Path

---@class Layercake.MirrorTitleLayout: Layercake.FittedTitleLayout
---@field gap number
---@field reflection_height number

---@class Layercake.MirrorTitleParts
---@field title Layercake.Path
---@field reflection Layercake.Path

---@class Layercake.OutlineTunnelParts
---@field echoes Layercake.Group[]
---@field outlines Layercake.Path[]
---@field title Layercake.Path

---@class Layercake.CounterpointTypeLayout: Layercake.InkComponentLayout
---@field baseline number

---@class Layercake.CounterpointTypeParts
---@field words Layercake.Group[]
---@field ink Layercake.Path[]

---@class Layercake.SpiralTextLayout: Layercake.ComponentDimensions
---@field path_length number
---@field radius number
---@field inner_radius number
---@field font_size number

---@class Layercake.SpiralGlyphParts
---@field root Layercake.Group
---@field ink Layercake.Path
---@field text string

---@class Layercake.SpiralTextParts
---@field path? Layercake.Path Present when show_path is enabled.
---@field glyphs Layercake.SpiralGlyphParts[]

---@class Layercake.KineticInkLayout: Layercake.InkComponentLayout
---@field ink_height number

---@class Layercake.TypeMosaicBlockLayout: Layercake.KineticInkLayout
---@field x number
---@field y number

---@class Layercake.TypeMosaicLayout: Layercake.ComponentDimensions
---@field blocks Layercake.TypeMosaicBlockLayout[]

---@class Layercake.TypeMosaicBlockParts
---@field clip Layercake.Clip
---@field root Layercake.Group
---@field ink Layercake.Path

---@class Layercake.TypeMosaicParts
---@field blocks Layercake.TypeMosaicBlockParts[]

---@class Layercake.BeatReplaceLayout: Layercake.ComponentDimensions
---@field beat_count integer

---@class Layercake.BeatReplaceParts
---@field beats Layercake.Path[]

---@class Layercake.PixelCrashLayout: Layercake.KineticInkLayout
---@field fragment_count integer
---@field debris_count integer

---@class Layercake.PixelCrashParts
---@field title Layercake.Path
---@field fragment_layer Layercake.Group
---@field fragments Layercake.Path[]
---@field debris Layercake.Rectangle[]

---@class Layercake.ZipperTitleLayout: Layercake.KineticInkLayout
---@field angle number
---@field tooth_size number
---@field teeth_per_row integer

---@class Layercake.ZipperTitleParts
---@field title Layercake.Path
---@field reveal Layercake.Path
---@field hardware Layercake.Group
---@field tapes Layercake.Path[]
---@field teeth Layercake.Path[][]
---@field slider Layercake.Group
---@field slider_body Layercake.Path
---@field pull Layercake.Path

---@class Layercake.TraceTitleParts
---@field guide Layercake.Path
---@field glow Layercake.Path
---@field trace Layercake.Path

---@class Layercake.TypeShuttleLayout: Layercake.ComponentDimensions
---@field pitch number
---@field focus_y number

---@class Layercake.TypeShuttleParts
---@field clip Layercake.Clip
---@field lane Layercake.Path
---@field rows Layercake.Group[]
---@field ink Layercake.Path[]

---@class Layercake.SplitHeadlineParts
---@field first Layercake.Group
---@field second Layercake.Group
---@field bridge Layercake.Group

---@class Layercake.SplitCaptionLayout: Layercake.ComponentDimensions
---@field gap number

---@class Layercake.SplitCaptionParts
---@field whole Layercake.Path
---@field upper Layercake.Clip
---@field lower Layercake.Clip
---@field caption Layercake.Path

---@class Layercake.OutlineOffsetParts
---@field outlines Layercake.Path[]
---@field title Layercake.Path
