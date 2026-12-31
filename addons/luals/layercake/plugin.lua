-- LuaLS plugin entry point. OnSetText diffs preserve original source locations.
local infer = require 'layercake_refs'
local parser = require 'parser'
local guide = parser.guide

local function name(source)
    if source.field then return source.field[1] end
    if source.method then return source.method[1] end
    if source.index and source.index.type == 'string' then return source.index[1] end
end

-- LuaLS completes string enums in explicit table indices, but not positional
-- entries of classes with typed integer fields. Add indices only to recognized
-- keyboard press literals in the server's virtual text, never the user's file.
local function keyboardPresses(text, diffs)
    if not text:find('keyboard_visualizer', 1, true)
        and not text:find('Layercake.Keyboard', 1, true) then return end
    local state = parser.compile(text, 'Lua', 'Lua 5.4')
    if not state or not state.ast then return end
    parser.luadoc(state)
    local scenes, marked = {}, {}
    local function stable(source)
        for _, ref in ipairs(source.ref or {}) do
            if ref.type == 'setlocal' then return false end
        end
        return true
    end
    local function value(source, seen)
        if not source then return end
        seen = seen or {}
        if seen[source] then return end
        seen[source] = true
        if source.type == 'paren' then return value(source.exp, seen) end
        if source.type == 'select' and (source.sindex or 1) == 1 then return value(source.vararg, seen) end
        if source.type == 'getlocal' and stable(source.node) then return value(source.node.value, seen) end
        return source
    end
    local function field(source, key)
        source = value(source)
        if not source or source.type ~= 'table' then return end
        for _, entry in ipairs(source) do
            if name(entry) == key then return entry.value end
        end
    end
    local function press(source)
        source = value(source)
        if not source or source.type ~= 'table' or marked[source] then return end
        marked[source] = true
        -- Indexing only some positional entries would change Lua's implicit
        -- numbering for later expressions. Skip the whole press if any positional
        -- value is not a string literal, preserving variables and tail call/
        -- vararg expansion. These presses retain normal typing/diagnostics,
        -- without the positional enum-completion workaround.
        for _, entry in ipairs(source) do
            if entry.type == 'tableexp' and (not entry.value or entry.value.type ~= 'string') then return end
        end
        for _, entry in ipairs(source) do
            if entry.type == 'tableexp' and entry.value and entry.value.type == 'string' then
                local at = guide.positionToOffset(state, entry.value.start) + 1
                diffs[#diffs + 1] = {start = at, finish = at - 1,
                    text = '[' .. entry.tindex .. ']='}
            end
        end
    end
    local function presses(source)
        source = value(source)
        if not source or source.type ~= 'table' then return end
        for _, entry in ipairs(source) do
            if entry.type == 'tableexp' or entry.type == 'tableindex' then press(entry.value) end
        end
    end
    local resolve
    resolve = function(source, seen)
        if not source then return end
        seen = seen or {}
        if seen[source] then return end
        seen[source] = true
        if scenes[source] then return 'scene' end
        if source.type == 'paren' then return resolve(source.exp, seen) end
        if source.type == 'select' and (source.sindex or 1) == 1 then return resolve(source.vararg, seen) end
        if source.type == 'getlocal' and stable(source.node) then
            if scenes[source.node] then return 'scene' end
            return resolve(source.node.value, seen)
        end
        if source.type == 'getglobal' and source[1] == 'Layercake' then return 'module' end
        if source.type == 'getfield' or source.type == 'getmethod' or source.type == 'getindex' then
            local receiver, key = resolve(source.node, seen), name(source)
            if receiver == 'module' and key == 'composition' then return 'composition' end
            if (receiver == 'module' or receiver == 'scene' or receiver == 'node') and key == 'add' then return 'factory' end
            if receiver == 'module' and key == 'components' then return 'components' end
            if receiver == 'components' then
                if key == 'keyboard_visualizer' then return 'component_keyboard' end
                if key == 'with_theme' then return 'component_theme' end
            end
            if receiver == 'factory' then
                if key == 'keyboard_visualizer' then return 'keyboard' end
                if key == 'sequence' then return 'sequence' end
                if key == 'with_theme' then return 'theme' end
            end
        end
        if source.type == 'call' then
            local callee = resolve(source.node, seen)
            if callee == 'theme' then return 'factory' end
            if callee == 'component_theme' then return 'components' end
            if callee == 'keyboard' or callee == 'component_keyboard' then return 'node' end
        end
    end
    local calls = {}
    guide.eachSourceType(state.ast, 'call', function(call) calls[#calls + 1] = call end)
    table.sort(calls, function(a, b) return a.start < b.start end)
    for _, call in ipairs(calls) do
        local kind = resolve(call.node)
        local options = call.args and call.args[kind == 'composition' and 1 or 2]
        if kind == 'composition' or kind == 'sequence' then
            local setup = value(field(options, 'setup'))
            if setup and setup.type == 'function' and setup.args and setup.args[1] then
                scenes[setup.args[1]] = true
            end
        elseif kind == 'keyboard' or kind == 'component_keyboard' then
            presses(field(options, 'presses'))
            if kind == 'component_keyboard' then
                -- The broad components table has no contextual option
                -- type. Cast only this callee, retaining its original expression
                -- (including themed-library arguments) and source locations.
                local start = guide.positionToOffset(state, call.node.start) + 1
                local finish = guide.positionToOffset(state, call.node.finish)
                diffs[#diffs + 1] = {start = start, finish = start - 1, text = '('}
                diffs[#diffs + 1] = {start = finish + 1, finish = finish,
                    text = ' --[[@as fun(parent: Layercake.Node|Layercake.Component, options?: Layercake.KeyboardVisualizerOptions): Layercake.KeyboardVisualizer]])'}
            end
        end
    end
    guide.eachSourceType(state.ast, 'doc.type', function(doc)
        guide.eachSourceType(doc, 'doc.type.name', function(typeName)
            local source = doc.bindSource
            if not source then return end
            source = source.value or source
            if typeName[1] == 'Layercake.KeyboardPress' then
                if typeName.parent.type == 'doc.type.array' then presses(source) else press(source) end
            elseif typeName[1] == 'Layercake.KeyboardVisualizerOptions' then
                presses(field(source, 'presses'))
            end
        end)
    end)
end

function OnSetText(uri, text)
    local diffs = infer(uri, text) or {}
    keyboardPresses(text, diffs)
    return #diffs > 0 and diffs or nil
end
