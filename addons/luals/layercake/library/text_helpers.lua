---@meta

---@alias Layercake.TextRevealMode 'character'|'word'

---@class Layercake.TypewriterOptions
---@field mode? Layercake.TextRevealMode
---@field start? number
---@field duration? number
---@field stagger? number
---@field cursor? boolean|string
---@field cursor_period? number
---@field cursor_duty? number

---@class Layercake.TextFontOptions
---@field font_family? string
---@field font_size? integer
---@field font_weight? integer
---@field font_style? 'normal'|'italic'|'oblique'
---@field font_ligatures? boolean
---@field letter_spacing? number

---@class Layercake.TextShapeOptions: Layercake.TextFontOptions
---@field font_stretch? integer

---@class Layercake.TextMeasureOptions: Layercake.TextFontOptions
---@field width number
---@field height? number
---@field wrap? 'word'|'none'
---@field line_height? number
---@field max_lines? integer

---@class Layercake.TextFitOptions: Layercake.TextMeasureOptions
---@field height number
---@field min_font_size? integer
---@field max_font_size? integer
---@field ellipsis? boolean

---@class Layercake.RichTextMeasureOptions
---@field width number
---@field height? number
---@field font_size? integer
---@field font_family? string
---@field line_height? number
---@field text_align? 'left'|'center'|'right'

---@class Layercake.RichTextMetrics: Layercake.Size
---@field font_size integer
---@field line_height number
---@field fits boolean

---@class Layercake.TextMetrics: Layercake.RichTextMetrics
---@field truncated boolean
---@field lines string[]

---@class Layercake.FittedText: Layercake.TextOptions
---@field text string
---@field font_size integer
---@field font_family string
---@field font_weight integer
---@field font_style 'normal'|'italic'|'oblique'
---@field font_ligatures boolean
---@field letter_spacing number
---@field line_height number
---@field width number
---@field height number
---@field wrap 'none'

---@class Layercake.TextShapeUnit
---@field x number
---@field width number
---@field cursor_start number
---@field cursor_end number
---@field text string
---@field path Layercake.PathGeometry

---@class Layercake.TextShapes: Layercake.Size
---@field ascent number
---@field line_ascent number
---@field ink_bounds Layercake.PathBounds
---@field font_family string
---@field path Layercake.PathGeometry
---@field glyphs Layercake.TextShapeUnit[]
---@field words Layercake.TextShapeUnit[]

---@class Layercake.NumberFormatOptions
---@field decimals? integer
---@field grouping? boolean
---@field percent? boolean
---@field decimal_separator? string
---@field group_separator? string
---@field prefix? string
---@field suffix? string

---@alias Layercake.NumberFormat Layercake.NumberFormatOptions

---@class Layercake.CounterOptions: Layercake.NumberFormatOptions, Layercake.FadeOptions

---@class Layercake.CodeHighlightOptions
---@field language? string
---@field theme? string
---@field tab_size? integer

---@class Layercake.CodeHighlightToken
---@field text string
---@field offset integer
---@field type string
---@field length integer
---@field color string
---@field bold boolean
---@field italic boolean
---@field underline boolean
---@field strike boolean

---@class Layercake.CodeHighlightLine
---@field text string
---@field html string
---@field tokens Layercake.CodeHighlightToken[]

---@class Layercake.CodeHighlighting
---@field language string
---@field theme string
---@field foreground string
---@field background string
---@field lines Layercake.CodeHighlightLine[]

---@class Layercake.FormulaOptions
---@field font_size? number
---@field display? boolean
---@field separate_terms? boolean
---@field textcolors? table<string, string|false>

---@class Layercake.FormulaPath
---@field path Layercake.PathGeometry
---@field color? string

---@class Layercake.FormulaSegment
---@field id string
---@field bounds Layercake.PathBounds
---@field paths Layercake.FormulaPath[]

---@class Layercake.FormulaGeometry: Layercake.Size
---@field baseline number
---@field paths Layercake.FormulaPath[]
---@field by_id table<string, Layercake.PathBounds>
---@field segments? Layercake.FormulaSegment[]

---@class Layercake.TextHelpers
---@field text_reveal fun(text: string, progress: number, mode?: Layercake.TextRevealMode): string
---@field typewriter fun(text: string, time: number, options?: Layercake.TypewriterOptions): string
---@field cursor_blink fun(time: number, period?: number, duty?: number): boolean
---@field fit_text fun(text: string, options: Layercake.TextFitOptions): Layercake.FittedText, Layercake.TextMetrics
---@field measure_text fun(text: string, options: Layercake.TextMeasureOptions): Layercake.TextMetrics
---@field measure_rich_text fun(text: string, options: Layercake.RichTextMeasureOptions): Layercake.RichTextMetrics
---@field shapes fun(text: string, options?: Layercake.TextShapeOptions): Layercake.TextShapes
---@field format_number fun(value: number, options?: Layercake.NumberFormatOptions): string
---@field counter fun(time: number, options?: Layercake.CounterOptions): string
---@field highlight_code fun(code: string, options?: Layercake.CodeHighlightOptions): Layercake.CodeHighlighting
---@field code_languages fun(): string[]
---@field code_themes fun(): string[]
---@field latex fun(source: string, options?: Layercake.FormulaOptions): Layercake.FormulaGeometry
