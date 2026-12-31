---@meta

---@alias Layercake.CaptionWordAnimation 'none'|'rise'

---@class Layercake.CaptionWord
---@field start number Inclusive start in seconds.
---@field ["end"] number Exclusive finish in seconds.
---@field text string Literal UTF-8 text, including its spaces.

---@class Layercake.CaptionCue: Layercake.CaptionWord
---@field words? Layercake.CaptionWord[] Timed strings must concatenate to the cue text.

---@class Layercake.CaptionComponentWord
---@field start number Inclusive start in seconds.
---@field ["end"]? number Exclusive finish; use this, finish, or duration.
---@field finish? number Exclusive finish in seconds.
---@field duration? number Positive duration in seconds.
---@field text string Literal UTF-8 text, including its spaces.

---@class Layercake.CaptionComponentCue: Layercake.CaptionComponentWord
---@field words? Layercake.CaptionComponentWord[] Timed strings must concatenate to the cue text.
---@field speaker? string Optional speaker label.

---@class Layercake.CaptionStyle
---@field highlight_color? string Active word color; defaults to #ffd166.
---@field active_word_scale? number Positive active word font-size multiplier; defaults to 1.
---@field font_size? number Positive base text size in logical pixels.
---@field word_animation? Layercake.CaptionWordAnimation Defaults to none; rise lifts each word when it starts.
---@field rise_distance? number Nonnegative initial offset below the baseline; defaults to 16 logical pixels.
---@field rise_duration? number Nonnegative rise duration in seconds; defaults to 0.18, capped to the word's duration. Zero snaps.
---@field unspoken_opacity? number Opacity of future words from 0 to 1; defaults to 0.6.

---@class Layercake.CaptionOptions: Layercake.NodeOptions
---@field highlight_color? string Active word color; defaults to #ffd166.
---@field active_word_scale? number Positive active word size multiplier; defaults to 1.
---@field font_size? number Positive base text size in logical pixels.
---@field word_animation? Layercake.CaptionWordAnimation Defaults to none.
---@field rise_distance? number Defaults to 16 logical pixels.
---@field rise_duration? number Defaults to 0.18 seconds, capped to the word's duration.
---@field unspoken_opacity? number Defaults to 0.6; must be from 0 to 1.
---@field color? string|Layercake.Value<string> Base text color.
---@field font_family? string|Layercake.Value<string>
---@field font_weight? integer|Layercake.Value<integer>
---@field line_height? number|Layercake.Value<number>
---@field text_align? 'left'|'center'|'right'|Layercake.Value<string>
---@field vertical_align? 'top'|'center'|'bottom'|Layercake.Value<string>

---@class Layercake.CaptionTrackState
---@field cues? Layercake.CaptionComponentCue[]|Layercake.Value<Layercake.CaptionComponentCue[]>
---@field word_animation? Layercake.CaptionWordAnimation|Layercake.Value<Layercake.CaptionWordAnimation>
---@field rise_distance? Layercake.NumberValue Defaults to 16 logical pixels.
---@field rise_duration? Layercake.NumberValue Defaults to 0.18 seconds, capped to each word's duration.
---@field unspoken_opacity? Layercake.NumberValue Defaults to 0.6.
---@field highlight_color? Layercake.StringValue
---@field active_word_scale? Layercake.NumberValue
---@field highlight_words? Layercake.BooleanValue Disable active word color and scaling; word motion is independent.
---@field font_size? integer|Layercake.Value<integer>
---@field font_family? Layercake.StringValue
---@field font_weight? integer|Layercake.Value<integer>
---@field color? Layercake.StringValue
---@field text_align? 'left'|'center'|'right'|Layercake.Value<string>
---@field line_height? Layercake.NumberValue
---@field time? Layercake.NumberValue
---@field time_offset? Layercake.NumberValue
---@field show_speaker? Layercake.BooleanValue
---@field speaker_height? Layercake.NumberValue
---@field speaker_gap? Layercake.NumberValue
---@field speaker_font_size? integer|Layercake.Value<integer>
---@field speaker_color? Layercake.StringValue
---@field padding_x? Layercake.NumberValue
---@field padding_y? Layercake.NumberValue
---@field fill? Layercake.StringValue
---@field radius? Layercake.NumberValue
---@field background_opacity? Layercake.NumberValue

---@class Layercake.CaptionTrackOptions: Layercake.CaptionTrackState, Layercake.AttachmentOptions
---@field x? Layercake.NumberValue
---@field y? Layercake.NumberValue
---@field width? number
---@field height? number
---@field opacity? Layercake.NumberValue
---@field name? string

---@class Layercake.CaptionTrackParts
---@field content Layercake.Clip
---@field background Layercake.Rectangle
---@field speaker Layercake.Text
---@field text Layercake.RichText

---@class Layercake.CaptionWordSpan
---@field start integer Zero-based UTF-16 offset into the rendered RichText's plain text.
---@field length integer UTF-16 length.
---@field offset_y number Current offset below the baseline in logical pixels.
---@field opacity number Current word opacity from 0 to 1.

---@class Layercake.CaptionSample
---@field text string Active plain text; overlapping cues are joined with newlines.
---@field rich_text string Escaped markup for a RichText node.
---@field active boolean
---@field word_index integer Active index within the last active cue; zero during gaps.
---@field word_spans Layercake.CaptionWordSpan[] Empty when word_animation is none.

---@class Layercake.CaptionPlayback
---@field at fun(self: Layercake.CaptionPlayback, time: number): Layercake.CaptionSample

---@class Layercake.CaptionHelpers
---@field track fun(cues: Layercake.CaptionCue[], options?: Layercake.CaptionStyle): Layercake.CaptionPlayback
---@field load_srt fun(path: string): Layercake.CaptionCue[]
---@field parse_srt fun(text: string): Layercake.CaptionCue[]
---@field to_srt fun(cues: Layercake.CaptionCue[]): string
---@field save_srt fun(cues: Layercake.CaptionCue[], path: string)
---@field group fun(cues: Layercake.CaptionCue[], options?: {max_words?: integer, max_duration?: number, max_gap?: number}): Layercake.CaptionCue[]
---@field transcribe fun(path: string, options: {model: string, language?: string, program?: string}): Layercake.CaptionCue[]
