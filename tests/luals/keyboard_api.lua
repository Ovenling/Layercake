local M = Layercake

---@type Layercake.KeyboardPress
local default_press = {at = .5, 'Control', 'C'}
---@type Layercake.KeyboardPress
local held_modifier = {at = .1, duration = .8, 'Control'}
---@type Layercake.KeyboardPress
local word_press = {at = .5, 'backtick', 'minus', 'equals', 'left_bracket', 'right_bracket', 'backslash', 'semicolon', 'apostrophe', 'comma', 'period', 'slash', 'NumpadPlus', 'NumpadMinus', 'NumpadMultiply', 'NumpadDivide', 'NumpadDecimal'}
---@type Layercake.KeyboardPress
local plus_press = {at = .5, 'plus', 'NumpadPlus'}
---@type Layercake.KeyboardPress
local completion_fields = {}
---@type Layercake.KeyboardPress
local completion_keys = {at = .5, ''}
---@type Layercake.KeyboardPress
local completion_explicit_key = {at = .5, [1] = ''}
---@type Layercake.KeyboardPress
local completion_second_key = {at = .5, 'Control', ''}
---@type Layercake.KeyboardPress
local completion_const_key <const> = {at = .5, ''}
---@type Layercake.KeyboardPress[]
local completion_const_list <const> = {{at = .5, ''}}
---@type Layercake.KeyboardVisualizerOptions
local completion_options <const> = {presses = {{at = .5, ''}}}

---@type Layercake.KeyboardKey
local key_value = 'C'
---@return Layercake.KeyboardKey, Layercake.KeyboardKey
local function remaining_keys() return 'C', 'V' end
---@type Layercake.KeyboardPress
local mixed_expression = {at = .5, 'Control', key_value}
---@type Layercake.KeyboardPress
local expression_first = {at = .5, key_value, 'Control'}
---@type Layercake.KeyboardPress
local mixed_tail_call = {at = .5, 'Control', remaining_keys()}
---@type Layercake.KeyboardPress
local mixed_parenthesized_call = {at = .5, 'Control', (remaining_keys())}
---@param ... Layercake.KeyboardKey
local function make_vararg_press(...)
    ---@type Layercake.KeyboardPress
    local mixed_varargs = {at = .5, 'Control', ...}
    return mixed_varargs
end
---@type Layercake.KeyboardPress
local unsupported_expression_keys = {at = .5, '', key_value}
---@type Layercake.KeyboardPress
local unsupported_tailcall_keys = {at = .5, '', remaining_keys()}

---@class UnrelatedKeyTable
---@field at number
---@field [integer] Layercake.KeyboardKey
---@type UnrelatedKeyTable
local unrelated_completion_keys = {at = .5, ''}

local unrelated = {}
---@param options Layercake.KeyboardVisualizerOptions
function unrelated:keyboard_visualizer(options) return options end
local unrelated_constructor_keys = unrelated:keyboard_visualizer {presses = {{at = .5, ''}}}

local factory = M.add
local make_keyboard = factory.keyboard_visualizer
local static_completion_keys = make_keyboard(factory, {presses = {{at = .5, ''}}})

---@type Layercake.KeyboardPress
local bad_at = {at = 'soon', 'C'}
---@type Layercake.KeyboardPress
local bad_duration = {at = .5, duration = 'long', 'C'}
---@type Layercake.KeyboardPress
local bad_key = {at = .5, 'NotAKey'}
---@type Layercake.KeyboardPress
local bad_value = {at = .5, 42}
---@type Layercake.KeyboardPress
local bad_component_key = {at = .5, 'KeyC'}
---@type Layercake.KeyboardPress
local bad_punctuation_key = {at = .5, '/'}
---@type Layercake.KeyboardPress
local bad_numpad_symbol = {at = .5, 'Numpad+'}
---@type Layercake.KeyboardPress
local missing_at = {'C'}

local inferred_at = default_press.at
local inferred_duration = held_modifier.duration
local inferred_key = default_press[1]

return M.composition {width = 1280, height = 720, duration_in_frames = 90,
    setup = function(scene)
        local keyboard = scene.add:keyboard_visualizer {duration = 3,
            presses = {{at = .5, 'Control', 'C'},
                {at = 1, duration = .8, 'Control'}, {at = 1.2, 'V'}},
            labels = {Control = 'Ctrl', C = 'Copy', semicolon = ';', plus = '+'},
            key_colors = {C = '#ff0000', NumpadPlus = '#00ff00'},
        }
        local keyboard_explicit = scene.add:keyboard_visualizer {duration = 3,
            presses = {{at = .5, duration = .2, 'RightControl', 'RightShift', '1',
                'Left', 'backtick', 'minus', 'equals', 'left_bracket', 'right_bracket', 'backslash', 'semicolon', 'apostrophe', 'comma', 'period', 'slash'}},
        }
        local constructor_bad_at = scene.add:keyboard_visualizer {presses = {{at = 'soon', 'C'}}}
        local constructor_bad_duration = scene.add:keyboard_visualizer {presses = {{at = .5, duration = 'long', 'C'}}}
        local constructor_bad_key = scene.add:keyboard_visualizer {presses = {{at = .5, 'NotAKey'}}}
        local constructor_bad_value = scene.add:keyboard_visualizer {presses = {{at = .5, false}}}
        local constructor_missing_at = scene.add:keyboard_visualizer {presses = {{'C'}}}
        local constructor_completion_fields = scene.add:keyboard_visualizer {presses = {{}}}
        local constructor_completion_keys = scene.add:keyboard_visualizer {presses = {{at = .5, ''}}}
        local component_completion_keys = M.components.keyboard_visualizer(scene, {presses = {{at = .5, ''}}})
        local global_component_completion_keys = Layercake.components.keyboard_visualizer(scene, {presses = {{at = .5, ''}}})
        local component_completion_fields = M.components.keyboard_visualizer(scene, {presses = {{}}})
        local component_valid = M.components.keyboard_visualizer(scene, {presses = {{at = .5, 'Control', 'C'}}})
        local component_themed_completion_keys = M.components.with_theme({}).keyboard_visualizer(scene, {presses = {{at = .5, ''}}})
        local returned_component_keys = keyboard.add:keyboard_visualizer {presses = {{at = .5, ''}}}
        local component_parent = M.components.keyboard_visualizer(scene, {})
        local component_returned_keys = component_parent.add:keyboard_visualizer {presses = {{at = .5, ''}}}
        local component_bad_key = M.components.keyboard_visualizer(scene, {presses = {{at = .5, 'NotAKey'}}})
        local component_bad_duration = M.components.with_theme({}).keyboard_visualizer(scene, {presses = {{at = .5, duration = 'long', 'C'}}})
        local component_missing_at = Layercake.components.keyboard_visualizer(scene, {presses = {{'C'}}})
        local unsupported_dot_keys = scene.add.keyboard_visualizer {presses = {{at = .5, ''}}}
        local themed = scene.add:with_theme {}
        local themed_completion_keys = themed:keyboard_visualizer {presses = {{at = .5, ''}}}
        scene.add:sequence {duration = 2, setup = function(stage)
            local sequence_completion_keys = stage.add:keyboard_visualizer {presses = {{at = .5, ''}}}
        end}
    end,
}
