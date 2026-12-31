---@meta

---@class Layercake.AssetDeclaration
---@field type 'font'|'image'|'video'|'file'|'audio'
---@field src string

---@class Layercake.Assets
---@field path fun(source: string): string Resolves a source declared in composition assets.

---@class Layercake.InputLabelOptions
---@field title? string
---@field description? string

---@class Layercake.InputOptions<T>: Layercake.InputLabelOptions
---@field default? T
---@field optional? boolean

---@class Layercake.InputDescriptor: Layercake.InputOptions<unknown>
---@field __layercake_input string
---@field min? number
---@field max? number
---@field min_length? integer
---@field max_length? integer
---@field fields? table<string, Layercake.InputDescriptor>
---@field items? Layercake.InputDescriptor|table<string, Layercake.InputDescriptor>
---@field choices? (string|number|boolean)[]

---@class Layercake.StringInputOptions: Layercake.InputOptions<string>
---@field min_length? integer
---@field max_length? integer

---@class Layercake.NumberInputOptions: Layercake.InputOptions<number>
---@field min? number
---@field max? number

---@class Layercake.SliderInputOptions: Layercake.NumberInputOptions
---@field min number
---@field max number

---@class Layercake.RangeSliderInputOptions: Layercake.InputOptions<number[]>
---@field min number
---@field max number

---@class Layercake.EnumInputOptions: Layercake.InputOptions<string|number|boolean>
---@field choices (string|number|boolean)[]

---@class Layercake.ObjectInputOptions: Layercake.InputOptions<table<string, unknown>>
---@field fields table<string, Layercake.InputDescriptor>

---@class Layercake.GroupInputOptions: Layercake.InputOptions<table<string, unknown>>
---@field items table<string, Layercake.InputDescriptor>

---@class Layercake.ArrayInputOptions: Layercake.InputOptions<unknown[]>
---@field items Layercake.InputDescriptor
---@field min_length? integer
---@field max_length? integer

---@class Layercake.FileInputOptions: Layercake.StringInputOptions
---@field kind? 'image'|'video'|'audio'|'font'|'file'

---@class Layercake.Inputs
---@field string fun(options?: Layercake.StringInputOptions): Layercake.InputDescriptor
---@field number fun(options?: Layercake.NumberInputOptions): Layercake.InputDescriptor
---@field integer fun(options?: Layercake.NumberInputOptions): Layercake.InputDescriptor
---@field boolean fun(options?: Layercake.InputOptions<boolean>): Layercake.InputDescriptor
---@field enum fun(options: Layercake.EnumInputOptions): Layercake.InputDescriptor
---@field color fun(options?: Layercake.StringInputOptions): Layercake.InputDescriptor
---@field image fun(options?: Layercake.FileInputOptions): Layercake.InputDescriptor
---@field video fun(options?: Layercake.FileInputOptions): Layercake.InputDescriptor
---@field audio fun(options?: Layercake.FileInputOptions): Layercake.InputDescriptor
---@field font fun(options?: Layercake.FileInputOptions): Layercake.InputDescriptor
---@field file fun(options?: Layercake.FileInputOptions): Layercake.InputDescriptor
---@field object fun(options: Layercake.ObjectInputOptions): Layercake.InputDescriptor
---@field array fun(options: Layercake.ArrayInputOptions): Layercake.InputDescriptor
---@field group fun(options: Layercake.GroupInputOptions): Layercake.InputDescriptor
---@field separator fun(options?: Layercake.InputLabelOptions): Layercake.InputDescriptor
---@field integer_slider fun(options: Layercake.SliderInputOptions): Layercake.InputDescriptor
---@field number_slider fun(options: Layercake.SliderInputOptions): Layercake.InputDescriptor
---@field integer_range_slider fun(options: Layercake.RangeSliderInputOptions): Layercake.InputDescriptor
---@field number_range_slider fun(options: Layercake.RangeSliderInputOptions): Layercake.InputDescriptor

---@class Layercake.HttpOptions
---@field url? string
---@field method? string
---@field headers? table<string, string>
---@field query? table<string, string|number|boolean>
---@field body? string
---@field timeout_ms? integer
---@field max_bytes? integer
---@field follow_redirects? boolean

---@class Layercake.HttpRequestOptions: Layercake.HttpOptions
---@field url string

---@class Layercake.HttpHeader
---@field name string
---@field value string

---@class Layercake.HttpResponse
---@field status integer
---@field reason string
---@field url string
---@field ok boolean
---@field body string
---@field headers table<string, string>
---@field raw_headers Layercake.HttpHeader[]

---@class Layercake.HttpRequest
---@overload fun(options: Layercake.HttpRequestOptions): Layercake.HttpResponse
---@overload fun(url: string, options?: Layercake.HttpOptions): Layercake.HttpResponse
---@overload fun(url: string, body: string, options?: Layercake.HttpOptions): Layercake.HttpResponse

---@class Layercake.Http
---@field request Layercake.HttpRequest
---@field get Layercake.HttpRequest
---@field post Layercake.HttpRequest
---@field put Layercake.HttpRequest
---@field patch Layercake.HttpRequest
---@field delete Layercake.HttpRequest
---@field head Layercake.HttpRequest

---@class Layercake.DataNull Opaque sentinel for null values in parsed data.

---@alias Layercake.DataValue string|number|boolean|Layercake.DataNull|Layercake.DataObject|Layercake.DataArray

---@class Layercake.DataObject
---@field [string] Layercake.DataValue

---@class Layercake.DataArray
---@field [integer] Layercake.DataValue

---@class Layercake.CsvOptions
---@field columns? table<string, integer>
---@field skip_first_row? boolean

---@alias Layercake.DataFormat 'text'|'txt'|'json'|'yaml'|'yml'|'toml'|'csv'

---@class Layercake.DataLoadOptions: Layercake.CsvOptions
---@field src? string
---@field type? Layercake.DataFormat
---@field format? Layercake.DataFormat
---@field max_bytes? integer
---@field timeout_ms? integer
---@field headers? table<string, string>

---@class Layercake.DataLoadRequest: Layercake.DataLoadOptions
---@field src string

---@class Layercake.DataLoader
---@overload fun(options: Layercake.DataLoadRequest): Layercake.DataValue
---@overload fun(source: string, format?: Layercake.DataFormat|Layercake.DataLoadOptions): Layercake.DataValue

---@class Layercake.Data
---@field null Layercake.DataNull
---@field array fun(): Layercake.DataArray
---@field load Layercake.DataLoader
---@field from_json fun(source: string): Layercake.DataValue
---@field from_yaml fun(source: string): Layercake.DataValue
---@field from_toml fun(source: string): Layercake.DataValue
---@field from_csv fun(source: string, options?: Layercake.CsvOptions): Layercake.DataArray
---@field to_json fun(data: Layercake.DataValue): string
---@field to_yaml fun(data: Layercake.DataValue): string
---@field to_toml fun(data: Layercake.DataValue): string
---@field to_csv fun(data: Layercake.DataValue): string

---@class Layercake.Utilities
---@field truthy fun(value: unknown): boolean
---@field slice fun<T>(array: T[], first: integer, last?: integer|false): T[]

---@class Layercake.AnimationInfo
---@field width integer
---@field height integer
---@field duration number
---@field fps number

---@class Layercake.Media
---@field animation_info fun(source: string, kind?: 'lottie'|'image'): Layercake.AnimationInfo
