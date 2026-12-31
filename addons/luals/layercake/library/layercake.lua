---@meta

---@class Layercake.Children
---@field [integer] Layercake.Node<Layercake.Children>

---@class Layercake.Parts
---@field [string] any

---@class Layercake.AttachmentOptions
---@field ref? string Name in the parent's children table; scoped to that parent.
---@field children? (Layercake.Node<Layercake.Children>|Layercake.Component<Layercake.Children, Layercake.Parts>)[] Ordered static definitions; each attaches once.

---@class Layercake.NodePlacement: Layercake.AttachmentOptions
---@field name? string Preview layer name; independent of ref.
---@field layer_id? string Stable native layer identifier.
---@field x? Layercake.NumberValue
---@field y? Layercake.NumberValue
---@field width? Layercake.NumberValue
---@field height? Layercake.NumberValue
---@field opacity? Layercake.NumberValue
---@field anchor_x? Layercake.NumberValue
---@field anchor_y? Layercake.NumberValue
---@field scale_x? Layercake.NumberValue
---@field scale_y? Layercake.NumberValue
---@field skew_x? Layercake.NumberValue
---@field skew_y? Layercake.NumberValue
---@field z_index? Layercake.NumberValue
---@field visible? Layercake.BooleanValue
---@field blend_mode? Layercake.BlendMode|Layercake.Value<string>
---@field track_matte? Layercake.StringValue
---@field matte_mode? 'alpha'|'alpha-invert'|'luma'|'luma-invert'
---@field matte_visible? Layercake.BooleanValue
---@field motion_blur? boolean
---@field effects? Layercake.EffectDescriptor[]

---@class Layercake.FlatNodeOptions: Layercake.NodePlacement
---@field rotation? Layercake.NumberValue
---@field scale? Layercake.NumberValue

---@class Layercake.NodeOptions: Layercake.NodePlacement
---@field text? Layercake.StringValue
---@field fill? Layercake.Paint
---@field label_background_color? Layercake.StringValue Connector-label background color; transparent by default.
---@field label_background_radius? Layercake.NumberValue Connector-label background radius in pixels; defaults to 0 and must be nonnegative.
---@field position? Layercake.Vector3|Layercake.Value<Layercake.Vector3>
---@field rotation? number|Layercake.Vector3|Layercake.Value
---@field scale? number|Layercake.Vector3|Layercake.Value
---@field geometry? Layercake.MeshShape
---@field look_at? Layercake.Vector3|Layercake.Value<Layercake.Vector3>

---@class Layercake.ContentSlots
---@field slots? table<string, (Layercake.Node<Layercake.Children>|Layercake.Component<Layercake.Children, Layercake.Parts>)[]> Named component content areas.

---@class Layercake.ComponentOptions: Layercake.FlatNodeOptions

---@class Layercake.ComponentProps: Layercake.ComponentOptions, Layercake.ContentSlots

---@class Layercake.ComponentSpec<P, R>
---@field defaults? P Defaults are copied for each instance.
---@field build fun(props: P): R Returns a fresh deferred layout definition at attachment time.

---@alias Layercake.CustomComponent<P, R> fun(props?: P): R

---@class Layercake.SpeechBalloonOptions: Layercake.NodeOptions
---@field text? string|Layercake.Value<string> Native balloon text.
---@field tail_side? 'top'|'right'|'bottom'|'left'|Layercake.Value<string> Dynamic; defaults to bottom.
---@field tail_position? number|Layercake.Value<number> Position along the selected side, from 0 to 1.
---@field auto_font_size? boolean|Layercake.Value<boolean> Defaults to false; true uses the largest readable font that fits the complete text.
---@field tail_length? number Fixed ratio from 0.06 to 0.25; defaults to 0.16.
---@field tail_width? number Fixed ratio from 0.06 to 0.35; defaults to 0.18.
---@field radius? number Fixed corner ratio from 0 to 0.25; defaults to 0.12.
---@field content? fun(group: Layercake.Group, width: number, height: number) Fixed native content callback; its initial logical canvas fits uniformly when the tail side changes.

---@class Layercake.YoutubeControlOptions: Layercake.NodeOptions
---@field width? number Fixed overlay canvas width.
---@field height? number Fixed overlay canvas height.
---@field font_size? integer Fixed label font size.
---@field font_family? string Fixed font family.
---@field font_weight? integer Fixed font weight.
---@field click_at? number Fixed click time in local seconds; defaults to 1.2.
---@field duration? number Fixed positive gesture duration in seconds; defaults to 1.
---@field click_sound? boolean Fixed; defaults to false. Enable the bundled click at click_at.
---@field click_volume? number Fixed sound gain from 0 to 16; defaults to 1.
---@field show_cursor? boolean|Layercake.Value<boolean> Show the animated hand cursor; defaults to true.
---@field label? string|Layercake.Value<string> Label before the click.
---@field completed_label? string|Layercake.Value<string> Label after the click.
---@field idle_color? string|Layercake.Value<string> Button color before the click.
---@field active_color? string|Layercake.Value<string> Button color after the click.
---@field text_color? string|Layercake.Value<string> Text color before the click.
---@field active_text_color? string|Layercake.Value<string> Text color after the click.
---@field cursor_color? string|Layercake.Value<string> Hand fill color.
---@field cursor_outline? string|Layercake.Value<string> Hand outline color.

---@alias Layercake.YoutubeActionTarget 'like'|'dislike'|'subscribe'|'notifications'

---@class Layercake.YoutubeActionClick
---@field at number Finite, nonnegative local seconds; events must be strictly increasing.
---@field target Layercake.YoutubeActionTarget Target must be visible; a click toggles its state.

---@class Layercake.YoutubeActionBarState: Layercake.NodeOptions
---@field show_cursor? boolean|Layercake.Value<boolean> Show the single animated hand cursor; defaults to true.
---@field subscribe_label? string|Layercake.Value<string> Inactive Subscribe label; defaults to Subscribe.
---@field completed_subscribe_label? string|Layercake.Value<string> Active Subscribe label; defaults to Subscribed.
---@field notifications_label? string|Layercake.Value<string> Inactive Notifications label; defaults to Notifications.
---@field completed_notifications_label? string|Layercake.Value<string> Active Notifications label; defaults to All notifications.
---@field idle_color? string|Layercake.Value<string> Inactive Like, Dislike, and Notifications background; defaults to #272727.
---@field subscribe_color? string|Layercake.Value<string> Inactive Subscribe background; defaults to #FF0033.
---@field active_color? string|Layercake.Value<string> Active button background; defaults to #E5E5E5.
---@field text_color? string|Layercake.Value<string> Inactive label and icon color; defaults to #FFFFFF.
---@field active_text_color? string|Layercake.Value<string> Active label and icon color; defaults to #0F0F0F.
---@field cursor_color? string|Layercake.Value<string> Hand fill color; defaults to #FFFFFF.
---@field cursor_outline? string|Layercake.Value<string> Hand outline color; defaults to #171717.

---@class Layercake.YoutubeActionBarOptions: Layercake.YoutubeActionBarState
---@field width? number Fixed canvas width from 320 to 4096; defaults to 640.
---@field height? number Fixed canvas height from 96 to 4096; defaults to 160.
---@field font_size? integer Fixed label font size from 8 to 128; defaults to 16.
---@field font_family? string Fixed font family; defaults to the theme family.
---@field font_weight? integer Fixed font weight from 1 to 1000; defaults to 600.
---@field clicks? Layercake.YoutubeActionClick[] Fixed dense array of 0 to 128 events. Omit for Like at 1.2, Subscribe at 2.6, Notifications at 4.0; hidden default targets are skipped. An empty array disables clicks.
---@field duration? number Fixed positive gesture duration in seconds; defaults to 1. Scales each press, pop, and ring without changing click times.
---@field click_sound? boolean Fixed; defaults to false. Enable one bundled click per event.
---@field click_volume? number Fixed sound gain from 0 to 16; defaults to 1.
---@field show_like? boolean Fixed; defaults to true. Hiding a control compacts and centers the row.
---@field show_dislike? boolean Fixed; defaults to true.
---@field show_subscribe? boolean Fixed; defaults to true.
---@field show_notifications? boolean Fixed; defaults to true.

---@class Layercake.YoutubeActionButtonLayout
---@field x number Button position within the action bar canvas.
---@field y number Button position within the action bar canvas.
---@field width number
---@field height number
---@field click_x number Fingertip click point within the action bar canvas.
---@field click_y number Fingertip click point within the action bar canvas.

---@class Layercake.YoutubeActionBarLayout
---@field width number
---@field height number
---@field buttons table<Layercake.YoutubeActionTarget, Layercake.YoutubeActionButtonLayout> Contains visible targets only.
---@field cursor_scale number

---Shared placement and local-clock controls for retained motion props.
---Canvas, font settings, schedules, callbacks and documented structural fields are setup-only.
---@class Layercake.MotionPropState
---@field x? number|Layercake.Value<number>
---@field y? number|Layercake.Value<number>
---@field opacity? number|Layercake.Value<number> From 0 to 1; defaults to 1.
---@field name? string|Layercake.Value<string> Preview layer name.
---@field at? number|Layercake.Value<number> Local start in seconds, 0 to 86400; defaults to 0.5.
---@field duration? number|Layercake.Value<number> Positive animation seconds, 0.001 to 86400; defaults depend on the component.
---@field progress? number|Layercake.Value<number> Optional 0 to 1 override; completed motion holds its final pose.

---@class Layercake.MotionPropPoint
---@field [1] number X coordinate; the component determines the coordinate range.
---@field [2] number Y coordinate.

---@alias Layercake.MotionPropContent fun(slot: Layercake.Node<Layercake.Children>, width: number, height: number)

---@class Layercake.InteractionPropState: Layercake.MotionPropState
---@field title? string|Layercake.Value<string>
---@field color? string|Layercake.Value<string> Theme foreground by default.
---@field muted_color? string|Layercake.Value<string> Theme muted color by default.
---@field accent? string|Layercake.Value<string> Theme accent by default.
---@field surface_color? string|Layercake.Value<string> Theme surface by default.
---@field secondary_color? string|Layercake.Value<string> Theme surface_alt by default.
---@field border_color? string|Layercake.Value<string> Theme border by default.

---@alias Layercake.GestureKind 'swipe'|'pinch'|'rotate'|'two_finger_drag'

---@class Layercake.GestureEvent
---@field kind? Layercake.GestureKind Defaults to swipe.
---@field at? number Relative seconds within the component duration; defaults to 0.
---@field duration? number Positive event seconds; defaults to the component duration.
---@field from? Layercake.MotionPropPoint Normalized swipe/drag start; defaults to {0.22, 0.52}.
---@field to? Layercake.MotionPropPoint Normalized swipe/drag end; defaults to {0.78, 0.52}.
---@field center? Layercake.MotionPropPoint Normalized pinch/rotation center; defaults to {0.5, 0.5}.
---@field distance? number Starting finger separation, 0.02 to 1; defaults to 0.5.
---@field to_distance? number Ending pinch separation, 0.02 to 1; defaults to 0.18.
---@field start_angle? number Degrees from -360 to 360; defaults to -60.
---@field angle? number Rotation sweep from -360 to 360 degrees; defaults to 120.

---@class Layercake.GestureDemonstratorState: Layercake.InteractionPropState
---@field contact_radius? number|Layercake.Value<number> From 2 to 48 pixels; default is 3.5% of the smaller canvas dimension, capped at 48.
---@field show_trails? boolean|Layercake.Value<boolean> Defaults to true.
---@field show_grid? boolean|Layercake.Value<boolean> Defaults to true.

---@class Layercake.GestureDemonstratorOptions: Layercake.GestureDemonstratorState
---@field width? number Fixed canvas width; at most 4096 pixels. See the component's documented minimum/default.
---@field height? number Fixed canvas height; at most 4096 pixels. See the component's documented minimum/default.
---@field font_size? integer Fixed base text size from 8 to 128; defaults to 16.
---@field font_family? string Fixed font family; defaults to the theme family.
---@field font_weight? integer Fixed font weight from 1 to 1000.
---@field kind? Layercake.GestureKind Fixed single gesture. Omit kind and gestures for the four-gesture demonstration.
---@field gestures? Layercake.GestureEvent[] Fixed dense array of 0 to 64 ordered, nonoverlapping events; mutually exclusive with kind.
---@field from? Layercake.MotionPropPoint Fixed normalized start for a single gesture.
---@field to? Layercake.MotionPropPoint Fixed normalized end for a single gesture.
---@field center? Layercake.MotionPropPoint Fixed normalized center for a single gesture.
---@field distance? number Fixed starting separation, 0.02 to 1.
---@field to_distance? number Fixed ending separation, 0.02 to 1.
---@field start_angle? number Fixed initial angle, -360 to 360 degrees.
---@field angle? number Fixed rotation sweep, -360 to 360 degrees.

---@alias Layercake.KeyboardKey 'Escape'|'F1'|'F2'|'F3'|'F4'|'F5'|'F6'|'F7'|'F8'|'F9'|'F10'|'F11'|'F12'|'PrintScreen'|'ScrollLock'|'Pause'|'backtick'|'0'|'1'|'2'|'3'|'4'|'5'|'6'|'7'|'8'|'9'|'minus'|'equals'|'plus'|'Backspace'|'Tab'|'A'|'B'|'C'|'D'|'E'|'F'|'G'|'H'|'I'|'J'|'K'|'L'|'M'|'N'|'O'|'P'|'Q'|'R'|'S'|'T'|'U'|'V'|'W'|'X'|'Y'|'Z'|'left_bracket'|'right_bracket'|'backslash'|'CapsLock'|'semicolon'|'apostrophe'|'Enter'|'Shift'|'RightShift'|'comma'|'period'|'slash'|'Control'|'RightControl'|'Meta'|'RightMeta'|'Alt'|'RightAlt'|'Space'|'Menu'|'Insert'|'Home'|'PageUp'|'Delete'|'End'|'PageDown'|'Up'|'Left'|'Down'|'Right'|'NumLock'|'NumpadDivide'|'NumpadMultiply'|'NumpadMinus'|'NumpadPlus'|'NumpadEnter'|'NumpadDecimal'|'Numpad0'|'Numpad1'|'Numpad2'|'Numpad3'|'Numpad4'|'Numpad5'|'Numpad6'|'Numpad7'|'Numpad8'|'Numpad9'

---@class Layercake.KeyboardPress
---@field at number Nonnegative seconds relative to component at; events must be ordered by at.
---@field duration? number Positive hold seconds; defaults to 0.3. Modifier/key holds may overlap other events.
---@field [integer] Layercake.KeyboardKey From 1 to 16 distinct keys, e.g. {at = 0.5, 'Control', 'C'}. The interval includes its start and excludes its end.

---@class Layercake.KeyboardVisualizerState: Layercake.InteractionPropState
---@field labels? table<Layercake.KeyboardKey, string>|Layercake.Value<table<Layercake.KeyboardKey, string>> Per-key display labels.
---@field key_colors? table<Layercake.KeyboardKey, string>|Layercake.Value<table<Layercake.KeyboardKey, string>> Per-key idle colors.
---@field idle_color? string|Layercake.Value<string> Overrides secondary_color; otherwise defaults to theme surface_alt.
---@field active_color? string|Layercake.Value<string> Defaults to theme accent.
---@field active_text_color? string|Layercake.Value<string> Defaults to theme background.
---@field show_status? boolean|Layercake.Value<boolean> Show the chord caption; defaults to true.

---@class Layercake.KeyboardVisualizerOptions: Layercake.KeyboardVisualizerState
---@field width? number Fixed canvas width; at most 4096 pixels. See the component's documented minimum/default.
---@field height? number Fixed canvas height; at most 4096 pixels. See the component's documented minimum/default.
---@field font_size? integer Fixed base text size from 8 to 128; defaults to 16.
---@field font_family? string Fixed font family; defaults to the theme family.
---@field font_weight? integer Fixed font weight from 1 to 1000; overrides title, badge, status, and idle/active key-label weights.
---@field layout? 'tkl'|'full'|'iso_tkl'|'iso'|'compact'|'split' Fixed keyboard geometry; defaults to tkl.
---@field presses? Layercake.KeyboardPress[] Fixed dense array of 0 to 128 events; defaults to Ctrl+C followed by Ctrl+V. Every interval must fit duration.

---@class Layercake.VoiceNoteAnalysisFrame
---@field time number Strictly increasing source seconds from 0 to 86400.
---@field rms? number Envelope amplitude from 0 to 1; defaults to 0.
---@field peak? number Peak amplitude from 0 to 1; defaults to rms.

---@class Layercake.VoiceNoteAnalysis
---@field duration? number Positive source seconds; defaults to the final frame time.
---@field frames Layercake.VoiceNoteAnalysisFrame[] Dense array of 1 to 65536 frames, as produced by layercake-analyze-audio.

---@class Layercake.VoiceNoteState: Layercake.InteractionPropState
---@field samples? number[]|Layercake.Value<number[]> Dense array of 0 to 65536 signed amplitudes in [-1, 1]; empty input is silence. Cannot be combined with analysis.
---@field channel? 'rms'|'peak'|Layercake.Value<string> Analysis envelope channel; defaults to rms.
---@field total_seconds? number|Layercake.Value<number> Displayed source seconds from 0 to 86400; defaults to analysis duration or 24.
---@field speaker? string|Layercake.Value<string> Defaults to Alex Morgan.
---@field initials? string|Layercake.Value<string> Defaults to the speaker's first character.
---@field transcript? string|Layercake.Value<string>
---@field show_transcript? boolean|Layercake.Value<boolean> Defaults to false for compact/minimal, true otherwise.
---@field played_color? string|Layercake.Value<string> Defaults to theme accent.
---@field unplayed_color? string|Layercake.Value<string> Defaults to theme border.
---@field show_playhead? boolean|Layercake.Value<boolean> Defaults to true.

---Visual only: audio is not attached or played. Add a composition audio track separately.
---@class Layercake.VoiceNoteOptions: Layercake.VoiceNoteState
---@field width? number Fixed canvas width; at most 4096 pixels. See the component's documented minimum/default.
---@field height? number Fixed canvas height; at most 4096 pixels. See the component's documented minimum/default.
---@field font_size? integer Fixed base text size from 8 to 128; defaults to 16.
---@field font_family? string Fixed font family; defaults to the theme family.
---@field font_weight? integer Fixed font weight from 1 to 1000.
---@field layout? 'card'|'compact'|'vertical'|'minimal' Fixed presentation; defaults to card.
---@field count? integer Fixed waveform bar count from 8 to 256; defaults to 72.
---@field analysis? string|Layercake.VoiceNoteAnalysis Fixed local JSON path or native analysis table. Cannot be combined with samples.

---@class Layercake.RevealPropState: Layercake.MotionPropState
---@field paper_color? string|Layercake.Value<string> Defaults to #f8edd7.
---@field color? string|Layercake.Value<string> Artwork text color; defaults to #24364a.
---@field accent? string|Layercake.Value<string> Default artwork motif; defaults to theme accent.
---@field edge_color? string|Layercake.Value<string> Defaults to #536478.
---@field surface_color? string|Layercake.Value<string> Defaults to theme surface.
---@field title? string|Layercake.Value<string> Default artwork title; custom content replaces default artwork.
---@field subtitle? string|Layercake.Value<string> Default artwork subtitle.

---@class Layercake.PaperShredderState: Layercake.RevealPropState
---@field slot_color? string|Layercake.Value<string> Defaults to #111923.

---@class Layercake.PaperShredderOptions: Layercake.PaperShredderState
---@field width? number Fixed canvas width; at most 4096 pixels. See the component's documented minimum/default.
---@field height? number Fixed canvas height; at most 4096 pixels. See the component's documented minimum/default.
---@field font_size? integer Fixed base text size from 8 to 128; defaults to 16.
---@field font_family? string Fixed font family; defaults to the theme family.
---@field font_weight? integer Fixed font weight from 1 to 1000.
---@field strips? integer Fixed strip count from 2 to 32; defaults to 16.
---@field seed? integer Fixed seed from 0 to 2147483646; defaults to 27.
---@field content? Layercake.MotionPropContent Fixed callback, invoked once for the sheet and once per strip, with identical full-sheet dimensions.

---@alias Layercake.PlayingCardSuit 'hearts'|'diamonds'|'clubs'|'spades'
---@alias Layercake.PlayingCardRank 'A'|'2'|'3'|'4'|'5'|'6'|'7'|'8'|'9'|'10'|'J'|'Q'|'K'

---@class Layercake.PlayingCardSpec
---@field id string Unique nonempty ID of at most 128 bytes, without control characters.
---@field rank? Layercake.PlayingCardRank Defaults to A.
---@field suit? Layercake.PlayingCardSuit Defaults to spades.
---@field dealt? boolean Initial visibility; defaults to false.
---@field face_up? boolean Initial orientation; defaults to false.
---@field face_color? string Override the shared face color.
---@field back_color? string Override the shared back color.
---@field color? string Override rank and suit ink.
---@field face_content? Layercake.MotionPropContent Fixed callback for the clipped central front artwork; hides standard center pips.

---@class Layercake.PlayingCardActionTiming
---@field at? number Nonnegative seconds within the component duration; defaults to 0.
---@field duration? number Positive seconds; defaults to 0.3. Actions must be chronological and nonoverlapping.

---@class Layercake.PlayingCardDealAction: Layercake.PlayingCardActionTiming
---@field kind 'deal'
---@field id string An undealt declared card ID; appends it to the hand.

---@class Layercake.PlayingCardRemoveAction: Layercake.PlayingCardActionTiming
---@field kind 'remove'
---@field id string A currently dealt card ID.

---@class Layercake.PlayingCardFlipAction: Layercake.PlayingCardActionTiming
---@field kind 'flip'
---@field id string A currently dealt card ID.
---@field face_up? boolean Omit to toggle the current face.

---@class Layercake.PlayingCardFanAction: Layercake.PlayingCardActionTiming
---@field kind 'fan'
---@field spread? number Fan span, from 0 to 80% of canvas width; defaults to 48%.
---@field arc? number Total circular fan angle from -70 to 70 degrees; defaults to 60.

---@class Layercake.PlayingCardReorderAction: Layercake.PlayingCardActionTiming
---@field kind 'reorder'
---@field order string[] Exact permutation of the currently dealt IDs, from left/back to right/front.

---@alias Layercake.PlayingCardAction Layercake.PlayingCardDealAction|Layercake.PlayingCardRemoveAction|Layercake.PlayingCardFlipAction|Layercake.PlayingCardFanAction|Layercake.PlayingCardReorderAction

---@class Layercake.PlayingCardHandState: Layercake.MotionPropState
---@field title? string|Layercake.Value<string> Defaults to A hand in motion.
---@field caption? string|Layercake.Value<string> Empty string hides the caption.
---@field spread? number|Layercake.Value<number> Initial fan span, from 0 to 80% of canvas width; defaults to 6%.
---@field arc? number|Layercake.Value<number> Initial fan angle from -70 to 70 degrees; defaults to 0.
---@field deck_x? number|Layercake.Value<number> Deal origin's top-left X.
---@field deck_y? number|Layercake.Value<number> Deal origin's top-left Y.
---@field remove_x? number|Layercake.Value<number> Leaving card's destination X.
---@field remove_y? number|Layercake.Value<number> Leaving card's destination Y.
---@field thickness? number|Layercake.Value<number> Projected paper edge, 0.25 to 8 pixels; defaults to 2.
---@field face_color? string|Layercake.Value<string> Defaults to #fffaf0.
---@field back_color? string|Layercake.Value<string> Defaults to #354987.
---@field red_color? string|Layercake.Value<string> Defaults to #be354d.
---@field black_color? string|Layercake.Value<string> Defaults to #17283c.
---@field edge_color? string|Layercake.Value<string> Defaults to #c9c5bb.
---@field shadow_color? string|Layercake.Value<string> Defaults to #0c1526.
---@field back_pattern_color? string|Layercake.Value<string> Defaults to #c8d7f2.

---@class Layercake.PlayingCardHandOptions: Layercake.PlayingCardHandState
---@field width? number Fixed canvas width; at most 4096 pixels. See the component's documented minimum/default.
---@field height? number Fixed canvas height; at most 4096 pixels. See the component's documented minimum/default.
---@field font_size? integer Fixed base text size from 8 to 128; defaults to 16.
---@field font_family? string Fixed font family; defaults to the theme family.
---@field font_weight? integer Fixed font weight from 1 to 1000.
---@field cards? Layercake.PlayingCardSpec[] Fixed dense array of 0 to 12 cards with stable IDs.
---@field actions? Layercake.PlayingCardAction[] Fixed dense array of 0 to 128 actions; defaults to deal, fan, flip, reorder and removal.
---@field card_width? number Fixed width from 30 pixels to 60% of canvas width; fitted by default.
---@field card_height? number Fixed height from 45 pixels to 80% of canvas height; defaults to card_width times 1.44.

---@alias Layercake.DieResult 1|2|3|4|5|6

---@class Layercake.DiceRollState: Layercake.MotionPropState
---@field camera_angle? number|Layercake.Value<number> Tabletop camera elevation in degrees, 50 to 80; defaults to 66.
---@field throw_strength? number|Layercake.Value<number> Launch height multiplier, 0.25 to 1.5; defaults to 1.
---@field results? Layercake.DieResult[]|Layercake.Value<Layercake.DieResult[]> Dense array of 1 to 6 results; values are reactive but its length is fixed. Defaults to {2, 5, 3}.
---@field seed? integer|Layercake.Value<integer> Seed from 0 to 2147483646; defaults to 17.
---@field die_size? number|Layercake.Value<number> Cube edge from 8 pixels to the fitted maximum; fitted by default.
---@field die_color? string|Layercake.Value<string> Defaults to #f3e7cf.
---@field colors? string[]|Layercake.Value<string[]> Exactly one color per die when supplied; overrides die_color.
---@field pip_color? string|Layercake.Value<string> Defaults to #172234.
---@field edge_color? string|Layercake.Value<string> Defaults to #b7aa91.
---@field shadow_color? string|Layercake.Value<string> Defaults to theme shadow.
---@field background_color? string|Layercake.Value<string> Table surface; defaults to theme surface.
---@field border_color? string|Layercake.Value<string> Defaults to theme border.
---@field text_color? string|Layercake.Value<string> Defaults to theme foreground.
---@field show_results? boolean|Layercake.Value<boolean> Opt in to settled values and roll/total readout; defaults to false.

---@class Layercake.DiceRollOptions: Layercake.DiceRollState
---@field width? number Fixed canvas width; at most 4096 pixels. See the component's documented minimum/default.
---@field height? number Fixed canvas height; at most 4096 pixels. See the component's documented minimum/default.
---@field font_size? integer Fixed base text size from 8 to 128; defaults to 16.
---@field font_family? string Fixed font family; defaults to the theme family.
---@field font_weight? integer Fixed font weight from 1 to 1000.

---@class Layercake.GaltonBoardState: Layercake.MotionPropState
---@field seed? integer|Layercake.Value<integer> Seed from 0 to 2147483646; defaults to 17.
---@field bias? number|Layercake.Value<number> Right-turn probability from 0 to 1; defaults to 0.5.
---@field drop_interval? number|Layercake.Value<number> Seconds between releases; defaults to fitting releases into 60% of duration. Must leave travel time for the final ball.
---@field ball_color? string|Layercake.Value<string> Defaults to theme accent.
---@field palette? string[]|Layercake.Value<string[]> Dense array of 1 to 16 colors, cycled by ball index; defaults to ball_color.
---@field peg_color? string|Layercake.Value<string> Defaults to theme muted.
---@field bin_color? string|Layercake.Value<string> Defaults to theme accent.
---@field background_color? string|Layercake.Value<string> Defaults to theme background.
---@field border_color? string|Layercake.Value<string> Defaults to theme border.
---@field text_color? string|Layercake.Value<string> Defaults to theme foreground.
---@field show_counts? boolean|Layercake.Value<boolean> Show settled bin counts and collected-ball status; defaults to true.
---@field title? string|Layercake.Value<string> Defaults to GALTON BOARD.

---@class Layercake.GaltonBoardOptions: Layercake.GaltonBoardState
---@field width? number Fixed canvas width; at most 4096 pixels. See the component's documented minimum/default.
---@field height? number Fixed canvas height; at most 4096 pixels. See the component's documented minimum/default.
---@field font_size? integer Fixed base text size from 8 to 128; defaults to 16.
---@field font_family? string Fixed font family; defaults to the theme family.
---@field font_weight? integer Fixed font weight from 1 to 1000.
---@field rows? integer Fixed peg row count from 2 to 12; defaults to 7. There are rows + 1 bins.
---@field balls? integer Fixed ball count from 1 to 96; defaults to 36.

---@alias Layercake.CoinSide 'heads'|'tails'

---@class Layercake.CoinFlipState: Layercake.MotionPropState
---@field heads_icon? string|Layercake.Value<string> Bundled Lucide icon name; defaults to user-round. Hidden by nonempty heads_symbol or custom heads content.
---@field tails_icon? string|Layercake.Value<string> Bundled Lucide icon name; defaults to bird. Hidden by nonempty tails_symbol or custom tails content.
---@field heads_symbol? string|Layercake.Value<string> Optional center lettering overriding the icon. Empty or omitted uses heads_icon; custom content replaces both.
---@field tails_symbol? string|Layercake.Value<string> Optional center lettering overriding the icon. Empty or omitted uses tails_icon; custom content replaces both.
---@field result? Layercake.CoinSide|Layercake.Value<Layercake.CoinSide> Settled visible face; defaults to heads.
---@field turns? integer|Layercake.Value<integer> Full turns, 0 to 20; defaults to 5. Tails adds the required half turn.
---@field arc_height? number|Layercake.Value<number> Toss height; defaults to height * 0.24, bounded by the canvas and coin size.
---@field heads_label? string|Layercake.Value<string> Defaults to HEADS; shrinks to fit, then ellipsizes if necessary.
---@field tails_label? string|Layercake.Value<string> Defaults to TAILS; shrinks to fit, then ellipsizes if necessary.
---@field coin_color? string|Layercake.Value<string> Defaults to #e8bd58.
---@field edge_color? string|Layercake.Value<string> Defaults to #8d6228.
---@field ink_color? string|Layercake.Value<string> Defaults to #6e4820.
---@field shadow_color? string|Layercake.Value<string> Defaults to theme shadow.

---@class Layercake.CoinFlipOptions: Layercake.CoinFlipState
---@field width? number Fixed canvas width, 240 to 4096; defaults to 640.
---@field height? number Fixed canvas height, 200 to 4096; defaults to 400.
---@field font_size? integer Fixed text size, 8 to 128; fitted by default.
---@field font_family? string Fixed font family; defaults to the theme.
---@field font_weight? integer Fixed font weight, 1 to 1000; defaults to 600.
---@field coin_size? number Fixed diameter, at least 24 and at most min(width * 0.72, height * 0.6); fitted by default.
---@field thickness? number Fixed edge thickness, 0.25 to coin_size * 0.16; defaults to coin_size * 0.055.
---@field heads_content? Layercake.MotionPropContent Fixed callback, once in a circular mask of diameter coin_size * 0.68; replaces the heads emblem and label.
---@field tails_content? Layercake.MotionPropContent Fixed callback, once in a circular mask of diameter coin_size * 0.68; replaces the tails emblem and label.

---@class Layercake.PrizeWheelSegment
---@field id string Unique nonempty ID; count, identities and order remain fixed.
---@field label? string Defaults to id; fitted to the bounded segment label area.
---@field color? string Defaults to a cycled palette color.

---@class Layercake.PrizeWheelState: Layercake.MotionPropState
---@field segments? Layercake.PrizeWheelSegment[]|Layercake.Value<Layercake.PrizeWheelSegment[]> Dense array of 2 to 24 segments; only labels/colors may change. Defaults to eight labeled colors.
---@field result? integer|Layercake.Value<integer> One-based winning segment index; defaults to min(3, segment count). Its center stops beneath the pointer.
---@field turns? integer|Layercake.Value<integer> Full turns, 0 to 20; defaults to 5. Zero permits a partial reverse turn.
---@field pointer_color? string|Layercake.Value<string> Defaults to #f6e4bc.
---@field rim_color? string|Layercake.Value<string> Defaults to theme border.
---@field hub_color? string|Layercake.Value<string> Defaults to #f6e4bc.
---@field text_color? string|Layercake.Value<string> Defaults to #192738.

---@class Layercake.PrizeWheelOptions: Layercake.PrizeWheelState
---@field width? number Fixed canvas width, 240 to 4096; defaults to 520.
---@field height? number Fixed canvas height, 240 to 4096; defaults to 480.
---@field font_size? integer Fixed text size, 8 to 128; fitted by default.
---@field font_family? string Fixed font family; defaults to the theme.
---@field font_weight? integer Fixed font weight, 1 to 1000; defaults to 600.

---@alias Layercake.PuzzleTileContent fun(slot: Layercake.Node<Layercake.Children>, width: number, height: number, tile_id: integer)

---@class Layercake.SignalObjectState: Layercake.MotionPropState
---@field title? string|Layercake.Value<string> Fitted component heading.
---@field background_color? string|Layercake.Value<string> Defaults to theme surface.
---@field border_color? string|Layercake.Value<string> Defaults to theme border.
---@field text_color? string|Layercake.Value<string> Defaults to theme foreground.
---@field muted_color? string|Layercake.Value<string> Defaults to theme muted.

---@class Layercake.RadarTarget
---@field id string Unique nonempty identity; count and order remain fixed.
---@field x number Normalized horizontal coordinate, -1 to 1; x*x + y*y must not exceed 1.
---@field y number Normalized vertical coordinate, -1 to 1; positive is down.
---@field label? string Defaults to id.
---@field strength? number Echo amplitude, 0 to 1; defaults to 1.

---@class Layercake.RadarScopeState: Layercake.SignalObjectState
---@field targets? Layercake.RadarTarget[]|Layercake.Value<Layercake.RadarTarget[]> Dense array of 0 to 24 targets; IDs/count/order fixed, positions/labels/strengths mutable. Defaults to four targets.
---@field sweeps? number|Layercake.Value<number> Revolutions during duration, 0.1 to 12; defaults to 2.
---@field start_angle? number|Layercake.Value<number> Degrees, -3600 to 3600; defaults to -90. Zero points right and positive turns clockwise.
---@field echo_decay? number|Layercake.Value<number> Seconds for exponential decay by a factor of e, 0.01 to 30; defaults to 1.8.
---@field scan_width? number|Layercake.Value<number> Trailing beam angle, 5 to 90 degrees; defaults to 38.
---@field target_size? number|Layercake.Value<number> Blip radius, 1 to 12 pixels; defaults to 4.
---@field show_labels? boolean|Layercake.Value<boolean> Defaults to true.
---@field scope_color? string|Layercake.Value<string> Defaults to #091e21.
---@field grid_color? string|Layercake.Value<string> Defaults to #2d665d.
---@field sweep_color? string|Layercake.Value<string> Defaults to #7fefbd.
---@field target_color? string|Layercake.Value<string> Defaults to #baffd5.

---@class Layercake.RadarScopeOptions: Layercake.RadarScopeState
---@field width? number Fixed canvas width, 280 to 4096; defaults to 600.
---@field height? number Fixed canvas height, 240 to 4096; defaults to 440.
---@field font_size? integer Fixed base font size, 8 to 128; defaults to 16.
---@field font_family? string Fixed font family; defaults to the theme.
---@field font_weight? integer Fixed font weight, 1 to 1000; defaults to 600.
---@field rings? integer Fixed ring count, 2 to 8; defaults to 4. Default duration is 6 seconds.

---@alias Layercake.ScopeWave 'sine'|'square'|'triangle'|'saw'

---@class Layercake.GitLane
---@field id string Unique nonempty identity; count and order remain fixed.
---@field label? string Defaults to id; mutable.
---@field color? string Defaults to lane_color; mutable.

---@class Layercake.GitCommit
---@field id string Unique nonempty identity; commit count and order remain fixed.
---@field lane string Existing lane ID; fixed.
---@field parents? string[] Fixed dense array of 0 to 4 distinct earlier commit IDs; no self references or cycles. Defaults to empty.
---@field label? string Defaults to id; mutable.
---@field color? string Defaults to its lane color; mutable.

---@class Layercake.GitGraphState: Layercake.SignalObjectState
---@field lanes? Layercake.GitLane[]|Layercake.Value<Layercake.GitLane[]> Dense array of 1 to 5 lanes; only labels/colors may change. Defaults to main, feature, release.
---@field commits? Layercake.GitCommit[]|Layercake.Value<Layercake.GitCommit[]> Dense array of 0 to 16 authored commits; only labels/colors may change. Defaults to a six-commit merge graph.
---@field node_radius? number|Layercake.Value<number> From 3 to 10 pixels; defaults to 6.
---@field line_width? number|Layercake.Value<number> From 1 to 6 pixels; defaults to 2.4.
---@field show_ids? boolean|Layercake.Value<boolean> Defaults to true; compact rows omit IDs to preserve label readability.
---@field lane_color? string|Layercake.Value<string> Fallback lane color; defaults to theme accent.

---Authored graph only; does not inspect or change repositories. Default duration is 5.8 seconds.
---@class Layercake.GitGraphOptions: Layercake.GitGraphState
---@field lane_spacing? number Fixed horizontal spacing in pixels, 24 to 96; defaults to 24. Oldest commits are at the bottom.
---@field width? number Fixed canvas width, 360 to 4096; defaults to 720.
---@field height? number Fixed canvas height, 260 to 4096; defaults to 460. Dense graphs also need at least 18 pixels per commit row.
---@field font_size? integer Fixed base font size, 8 to 128; defaults to 16.
---@field font_family? string Fixed font family; defaults to the theme.
---@field font_weight? integer Fixed font weight, 1 to 1000; defaults to 600.

---@class Layercake.MechanicalOdometerState: Layercake.MotionPropState
---@field from? number|Layercake.Value<number> Initial reading, 0..capacity; default min(98,capacity).
---@field to? number|Layercake.Value<number> Final reading, 0..capacity; default min(105,capacity).
---@field leading_zeros? boolean|Layercake.Value<boolean> Default true.
---@field color? string|Layercake.Value<string> Glyph/readout color, default theme foreground.
---@field background_color? string|Layercake.Value<string> Canvas color, default theme background.
---@field surface_color? string|Layercake.Value<string> Drum color, default theme surface.
---@field accent_color? string|Layercake.Value<string> Housing color, default theme accent.
---@field muted_color? string|Layercake.Value<string> Secondary text, default theme muted.
---@field label? string|Layercake.Value<string> Default DISTANCE.
---@class Layercake.MechanicalOdometerOptions: Layercake.MechanicalOdometerState
---@field width? number Fixed canvas width, through 4096; see component minimum/default.
---@field height? number Fixed canvas height, through 4096; see component minimum/default.
---@field font_size? integer Fixed text size, 8..128; responsive default capped at 512px.
---@field font_family? string Fixed nonblank font family; defaults to theme.
---@field font_weight? integer Fixed text weight, 1..1000.
---@field digits? integer Fixed 1..8, default 6; includes fractional positions.
---@field fractional_digits? integer Fixed 0..min(3,digits-1), default 0.

---@class Layercake.TallyMarksOptions: Layercake.TallyMarksState
---@field width? number Fixed canvas width, through 4096; see component minimum/default.
---@field height? number Fixed canvas height, through 4096; see component minimum/default.
---@field font_size? integer Fixed text size, 8..128; fitted by default.
---@field font_family? string Fixed nonblank font family; defaults to theme.
---@field font_weight? integer Fixed text weight, 1..1000.
---@field capacity? integer Fixed1..100, default40.
---@field columns? integer Fixed1..10; capacity must fit canvas.
---@class Layercake.TallyMarksState: Layercake.MotionPropState
---@field count? integer|Layercake.Value<integer> 0..capacity.
---@field stroke_width? number|Layercake.Value<number>
---@field mark_color? string|Layercake.Value<string>
---@field background_color? string|Layercake.Value<string>
---@field show_label? boolean|Layercake.Value<boolean>
---@field label? string|Layercake.Value<string>

---@class Layercake.BurningFuseState: Layercake.MotionPropState
---@field thickness? number|Layercake.Value<number> 1..40; default min(40,max(4,min(width,height)*.018)).
---@field seed? integer|Layercake.Value<integer> 0..2147483646, default 17.
---@field intensity? number|Layercake.Value<number> 0..3; default 1. Zero hides the flame and sparks.
---@field burn_duration? number|Layercake.Value<number> .001..duration; default .78*duration seconds.
---@field burst_duration? number|Layercake.Value<number> 0..duration; default remaining duration. Zero disables burst.
---@field burst_size? number|Layercake.Value<number> 0..min(width,height)*.45; default min(width,height)*.22.
---@field rope_color? string|Layercake.Value<string>
---@field char_color? string|Layercake.Value<string>
---@field flame_color? string|Layercake.Value<string>
---@field core_color? string|Layercake.Value<string>
---@field spark_color? string|Layercake.Value<string>
---@field text_color? string|Layercake.Value<string>
---@field title? string|Layercake.Value<string> Default BURNING FUSE.
---@field show_label? boolean|Layercake.Value<boolean> Default true.
---@class Layercake.BurningFuseOptions: Layercake.BurningFuseState
---@field width? number Fixed canvas width, through 4096; see component minimum/default.
---@field height? number Fixed canvas height, through 4096; see component minimum/default.
---@field font_size? integer Fixed text size, 8..128; fitted by default.
---@field font_family? string Fixed nonblank font family; defaults to theme.
---@field font_weight? integer Fixed text weight, 1..1000.
---@field path? string|Layercake.PathGeometry Fixed continuous SVG data or native path in canvas coordinates; copied.
---@field spark_count? integer Fixed 0..96, default 24.


---@class Layercake.SequenceOptions: Layercake.NodeOptions
---@field start? number
---@field duration number Seconds relative to the enclosing sequence.
---@field setup? fun(stage: Layercake.Sequence<Layercake.Children>): fun(ctx: Layercake.Context)?
---@field time_origin? number
---@field hold_start? number
---@field hold_end? number

---@class Layercake.Context
---@field time number
---@field frame number
---@field fps number
---@field duration? number
---@field global_time number
---@field global_frame number
---@field width number
---@field height number
---@field props table<string, unknown>
---@field inputs? table<string, unknown>

---@class Layercake.Node<C>: Layercake.NodeConstructors
---@field type string
---@field props table<string, any>
---@field children C
---@field add Layercake.Add
---@field set fun(self: Layercake.Node, properties: Layercake.NodeOptions|Layercake.Point): self
---@field set_effect_params fun(self: Layercake.Node, index: integer, params: table<string, Layercake.ShaderParameter|Layercake.BurstShape|false>): self
---@field show fun(self: Layercake.Node, visible: boolean): self
---@field unset fun(self: Layercake.Node, ...: string): self
---@field layout fun(self: Layercake.Node, kind: Layercake.LayoutKind, options?: Layercake.LayoutOptions): self, Layercake.LayoutBounds?
---@field import fun(self: Layercake.Node, tree: Layercake.NodeTree): Layercake.Node<Layercake.Children>
---@field motion fun(self: Layercake.Node, animations: Layercake.MotionTrack|Layercake.MotionTrack[]): self
---@field cue (fun(self: Layercake.Node, options: Layercake.CueOptions): Layercake.Cue)|(fun(self: Layercake.Node, name: string): Layercake.Cue)
---@field setup fun(self: Layercake.Node, callback: fun(stage: Layercake.Sequence)): self
---@field on_frame fun(self: Layercake.Node, callback: fun(ctx: Layercake.Context)): self
---@field animate fun<T>(self: Layercake.Node, target: T, tracks: table<string, Layercake.PropertyTrack>): T
---@field enter fun<T>(self: Layercake.Node, target: T, options: Layercake.EnterOptions): T
---@field entrance fun(self: Layercake.Node, time: number, options?: Layercake.FrameTransitionOptions): self
---@field exit (fun<T>(self: Layercake.Node, target: T, options: Layercake.ExitOptions): T)|(fun(self: Layercake.Node, time: number, options?: Layercake.FrameTransitionOptions): self)
---@field chain fun(self: Layercake.Node, steps: Layercake.ChainStep[], options?: Layercake.ChainOptions): Layercake.AnimationTimeline

---@class Layercake.SpatialNode<C>: Layercake.Node<C>
---@field add Layercake.SpatialAdd

---@class Layercake.Scene<C>: Layercake.Node<C>
---@field sfx Layercake.SceneSfx Built-in SFX declared during setup, using scene-local seconds.

---@class Layercake.Component<C, P>
---@field root Layercake.Group<Layercake.Children>
---@field parts P
---@field children C
---@field add Layercake.Add

---@class Layercake.CompositionOptions: Layercake.CompositionSettings
---@field duration_in_frames? integer
---@field setup fun(scene: Layercake.Scene<Layercake.Children>, inputs: table<string, unknown>, composition: Layercake.RenderSettings): Layercake.FrameCallback?
---@field calculate_metadata? fun(inputs: table<string, unknown>): Layercake.CompositionMetadata

---@class Layercake.CueMarker
---@field name string
---@field frame integer

---@class Layercake.Composition
---@field render fun(frame: number, props: table<string, unknown>, composition: Layercake.RenderSettings): Layercake.Scene<Layercake.Children>
---@field resolve_metadata fun(props: table<string, unknown>): Layercake.CompositionMetadata
---@field cue_markers fun(fps: number): Layercake.CueMarker[]
---@field prepare_audio fun(composition: Layercake.RenderSettings, props: table<string, unknown>)

---@class Layercake.SfxCue
---@field [integer] number Dense list of scene-local times in seconds.
---@field volume? number Volume multiplier, default 1; range 0 to 16.
---@field pan? number Stereo pan -1 (left) to 1 (right), default 0.

---@alias Layercake.KeyPressVariant 'clicky'|'linear'|'light'

---@class Layercake.KeyPressCue: Layercake.SfxCue
---@field variant? Layercake.KeyPressVariant Keyboard: clicky (A, default), linear (B), light (C).

---@alias Layercake.ErrorVariant 'tone'|'buzz'

---@class Layercake.ErrorCue: Layercake.SfxCue
---@field variant? Layercake.ErrorVariant Error: tone (A, default), buzz (B).

---@alias Layercake.WarningVariant 'chime'|'beep'

---@class Layercake.WarningCue: Layercake.SfxCue
---@field variant? Layercake.WarningVariant Warning: chime (B, default, first half), beep (C, first third).

---@alias Layercake.UnlockVariant 'tumbler'|'padlock'

---@class Layercake.UnlockCue: Layercake.SfxCue
---@field variant? Layercake.UnlockVariant Lock opening: tumbler (A, default), padlock (B).

---@alias Layercake.SuccessVariant 'confirmation'|'blip'|'piano'

---@class Layercake.SuccessCue: Layercake.SfxCue
---@field variant? Layercake.SuccessVariant Success: confirmation (B, default), blip (C), piano (E).

---@alias Layercake.SuspenseVariant 'cymbal'|'cinematic'|'harp'

---@class Layercake.SuspenseCue: Layercake.SfxCue
---@field variant? Layercake.SuspenseVariant Suspense: cymbal (round 6 E, default), cinematic (round 3 C), harp (round 7 A).

---@class Layercake.SceneSfx
---@field whoosh fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self Bundled airy transition sweep (B), 0.154 seconds.
---@field click fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self A single recorded Raspberry mouse click. 0.189 seconds.
---@field key_press fun(self: Layercake.SceneSfx, cue: Layercake.KeyPressCue): self Key recording: clicky 0.156s (A, default), linear 0.180s (B), light 0.174s (C).
---@field pop fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self Rounded confirmation pop, 0.12 seconds.
---@field impact fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self Low transition thump, 0.3 seconds.
---@field notification fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self A quiet, rounded message ping. 0.382 seconds.
---@field success fun(self: Layercake.SceneSfx, cue: Layercake.SuccessCue): self Approved Success recordings: confirmation 0.561s, blip 2.443s, piano 0.380s.
---@field error fun(self: Layercake.SceneSfx, cue: Layercake.ErrorCue): self Error recording: tone 0.848s (A, default), buzz 0.302s (B).
---@field warning fun(self: Layercake.SceneSfx, cue: Layercake.WarningCue): self Warning recording: chime 0.522s (B, default), beep 0.361s (C).
---@field toggle fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self A miniature toggle switch flick. 0.108 seconds.
---@field snap fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self A close, unpitched human finger snap. 0.097 seconds.
---@field tick fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self A short recorded wooden button tick (approved C). 0.085 seconds.
---@field typewriter fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self A compact typewriter press and release. 0.275 seconds.
---@field shutter fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self A recorded camera shutter and its mechanical release. 0.355 seconds.
---@field page_turn fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self The rustle of a real paper page. 0.589 seconds.
---@field stamp fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self One plastic stamp pressed down and released. 0.761 seconds.
---@field lock fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self A short recorded locking mechanism engaging. 0.398 seconds.
---@field unlock fun(self: Layercake.SceneSfx, cue: Layercake.UnlockCue): self Real lock opening: tumbler 0.587s (A, default), padlock 0.280s (B).
---@field coin fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self A single small coin landing on a surface. 0.352 seconds.
---@field sparkle fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self A delicate shimmer of recorded chimes. 1.900 seconds.
---@field suspense fun(self: Layercake.SceneSfx, cue: Layercake.SuspenseCue): self Suspense: cymbal 2.903s (default), cinematic 4.713s, harp 2.617s.
---@field rewind fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self A quick vinyl backspin. 1.302 seconds.
---@field modem fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self A recorded 56k dial-up connection on an iBook G4. 17.297 seconds.
---@field tape_stop fun(self: Layercake.SceneSfx, cue: Layercake.SfxCue): self A short tonal cue slowing down to a stop. 2.000 seconds.

---@class Layercake.AudioTrack
---@field src string Audio file path.
---@field from? number Timeline start in frames.
---@field duration? number Timeline length in frames.
---@field trim_before? number Source frames discarded.
---@field trim_after? number Exclusive source end in frames.
---@field playback_rate? number Positive pitch-preserving speed.
---@field loop? boolean
---@field volume? number|fun(ctx: Layercake.Context): number
---@field fade_in? number Timeline frames.
---@field fade_out? number Timeline frames; requires duration.
---@field muted? boolean

---@class Layercake.PathBounds
---@field x number
---@field y number
---@field width number
---@field height number

---@class Layercake.PathTransform
---@field x? number
---@field y? number
---@field scale_x? number
---@field scale_y? number
---@field rotation? number Degrees around the anchor.
---@field anchor_x? number Anchor in local pixels.
---@field anchor_y? number Anchor in local pixels.

---@class Layercake.PathGeometry
---@field clear fun(self: Layercake.PathGeometry): Layercake.PathGeometry
---@field move_to fun(self: Layercake.PathGeometry, x: number, y: number): Layercake.PathGeometry
---@field line_to fun(self: Layercake.PathGeometry, x: number, y: number): Layercake.PathGeometry
---@field quad_to fun(self: Layercake.PathGeometry, cx: number, cy: number, x: number, y: number): Layercake.PathGeometry
---@field cubic_to fun(self: Layercake.PathGeometry, c1x: number, c1y: number, c2x: number, c2y: number, x: number, y: number): Layercake.PathGeometry
---@field close fun(self: Layercake.PathGeometry): Layercake.PathGeometry
---@field length fun(self: Layercake.PathGeometry): number
---@field clone fun(self: Layercake.PathGeometry): Layercake.PathGeometry
---@field bounds fun(self: Layercake.PathGeometry): Layercake.PathBounds
---@field contains_rect fun(self: Layercake.PathGeometry, x: number, y: number, width: number, height: number): boolean Tests the entire filled rectangle, including holes.
---@field united fun(self: Layercake.PathGeometry, other: Layercake.PathGeometry): Layercake.PathGeometry New path; sources unchanged.
---@field subtracted fun(self: Layercake.PathGeometry, other: Layercake.PathGeometry): Layercake.PathGeometry New path; sources unchanged.
---@field clip_rect fun(self: Layercake.PathGeometry, x: number, y: number, width: number, height: number): Layercake.PathGeometry New path containing the rectangular intersection.
---@field transformed fun(self: Layercake.PathGeometry, transform: Layercake.PathTransform): Layercake.PathGeometry New path with the scene transform applied.
---@field rotate_x fun(self: Layercake.PathGeometry, angle: number, cx: number, cy: number, perspective?: number, plane_depth?: number, hinge_depth?: number): Layercake.PathGeometry Project a face around its horizontal hinge; returns new geometry.
---@field sample fun(self: Layercake.PathGeometry, progress: number, options?: Layercake.PathSampleOptions): Layercake.PathSample

---@class Layercake.Module
---@field add Layercake.Definitions Static constructors return definitions; methods become usable after attachment.
---@field state Layercake.State
---@field component fun<P, R>(definition: Layercake.ComponentSpec<P, R>): Layercake.CustomComponent<P, R>
---@field composition fun(options: Layercake.CompositionOptions): Layercake.Composition
---@field edit fun(options: Layercake.EditOptions): Layercake.Edit
---@field seconds fun(seconds: number): Layercake.Seconds
---@field style fun<T>(base: T, ...: table): T
---@field animation Layercake.Animation
---@field math Layercake.Math
---@field bg Layercake.Backgrounds
---@field fx Layercake.Effects
---@field graphics Layercake.Graphics
---@field color_ramp fun(stops: Layercake.ColorStop[]): Layercake.ColorRamp
---@field transitions Layercake.Transitions
---@field text_entrance Layercake.TextEntranceStyles
---@field text Layercake.TextHelpers
---@field layout Layercake.Layout
---@field geometry Layercake.Geometry
---@field path fun(): Layercake.PathGeometry
---@field inputs Layercake.Inputs
---@field assets Layercake.Assets
---@field data Layercake.Data
---@field http Layercake.Http
---@field components Layercake.Components
---@field captions Layercake.CaptionHelpers
---@field particles Layercake.Particles
---@field emitter Layercake.Emitter
---@field motion Layercake.Motion
---@field media Layercake.Media
---@field utils Layercake.Utilities

---@type Layercake.Module
---@diagnostic disable-next-line: missing-fields
Layercake = {}
