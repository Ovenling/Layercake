
local M = {}
local incremental = require("layercake.incremental")
local reactive = require("layercake.state")
M.state = reactive.api
M.seconds = reactive.seconds
local Node = {}
local sceneSfx = setmetatable({}, {__mode = "k"})
Node.__index = function(self, key)
    if key == "sfx" then return sceneSfx[self] end
    return Node[key]
end
local owners = setmetatable({}, {__mode = "k"})
local scopes = setmetatable({}, {__mode = "k"})
-- Private component setup hook: ordinary groups inherit their sequence scope.
-- Audio is validated atomically before the component allocates retained nodes.
function M._component_click_cues(parent,times,volume)
    if parent.root then parent=parent.root end
    local owner=assert(owners[parent], "component click requires a composition scene")
    assert(owner.videoSetup, "declare component click sounds during setup, not frame callbacks")
    assert(type(volume)=="number" and volume==volume and volume>=0 and volume<=16,
           "component click volume must be finite from 0 to 16")
    local origin,scope=0,scopes[parent]
    while scope do origin=origin+scope.time_origin;scope=scope.parent end
    local cues=owner.sfxCues
    assert(#cues+#times<=100000,"too many sound cues (maximum 100000)")
    local batch={}
    for _,at in ipairs(times) do
        assert(type(at)=="number" and at==at and at>=0 and at<math.huge,
               "component click time must be finite non-negative seconds")
        local globalAt=origin+at
        assert(globalAt==globalAt and globalAt>=0 and globalAt<math.huge,
               "component click global time must be finite non-negative seconds")
        batch[#batch+1]={sound="click",at=globalAt,volume=volume}
    end
    -- Validate the complete schedule before adding any cue to the composition.
    local source=M._sfx._source{cues=batch}
    for _,cue in ipairs(source.cues) do cues[#cues+1]=cue end
end
function M._component_click_cue(parent,at,volume)
    return M._component_click_cues(parent,{at},volume)
end
local shadertoyUniformTypes = setmetatable({}, {__mode = "k"})
local builtinShaderSpecs
local builtinShaderEnumOptions = {
    chains_animation = {'appear','disappear','static'},
    chains_disappear_direction = {'backwards','forwards'},
}
local builtinFilterNames = {
    frayed_fabric=true,

    shoreline=true,
    arc_weld=true,
    chase_lights=true,
    chain_drive=true,
    chains=true,
    contour_sonar=true,
    sand_erosion=true,
    water_stream=true,
    money_flow=true,
    lava_stream=true,
    sketched_border=true,
    marker_outline=true,
    dashed_outline=true,
    god_rays=true,
    speed_lines=true,
    glitch_border=true,
    police_tape=true,
    neon_tube=true,
    growing_vines=true,
    burning_fire=true,
    smoke=true,
    lightning=true,
    candy_stripes=true,
    braided_stream=true,
    voxel_relief=true,
    speed_boost=true,
    respawn_dither=true,
    neural_paths=true,
    tensor_planes=true,
    op_checker=true,
    chromatic_rings=true,
    microchip=true,
    fiber_optics=true,
    logic_gates=true,
    spell_circle=true,
    dragon_embers=true,
    steam_veil=true,
    knife_cuts=true,
    luggage_tags=true,
    heartbeat=true,
    sonogram=true,
    handheld=true,
    damage_flash=true,
    binary_stream=true,
    syntax_highlight=true,
    byte_blocks=true,
    data_packets=true,
    flag_wave=true,
    page_curl=true,
    cushion=true,
    triangular_facets=true,
    hex_relief=true,
    wood_rings=true,
    crosshatch=true,
    scratchboard=true,
    plotter_paths=true,
    constellation=true,
    pinwheel_tiles=true,
    flip_discs=true,
    aperture_tiles=true,
    lcd_cells=true,
    zipper_rows=true,
    focus_reveal=true, holographic_foil=true, frosted_glass=true, woven_fabric=true, risograph_ink=true, fluted_glass=true, foil_glide=true,
    jelly=true, bevel_light=true, edge_current=true, rain_lens=true, heat_haze=true,
    engraving=true, sequin_flip=true, cracked_glaze=true,
    liquid_chrome=true, oil_slick=true, caustic_light=true, ripple_lens=true, glass_tiles=true,
    led_matrix=true, embroidered_stitch=true, vinyl_groove=true,
    cmyk_press=true,
    pin_art=true, sliding_tiles=true, wave_ribbons=true, vhs_tracking=true,
    lacquer=true, circuit_trace=true, cut_crystal=true,
    anamorphic_flare=true, diffraction_spikes=true, glitter_coat=true,
    lenticular_tilt=true, parallax_relief=true, radial_slats=true,
    polar_wrap=true, recursive_zoom=true, spectral_echo=true,
    halation=true, crt_display=true, laser_raster=true, pencil_wobble=true,
    ascii_mosaic=true,
    liquid_warp=true, dot_orbit=true,
    chromatic_breath=true, focus_orbit=true, spherical_wrap=true, cylindrical_wrap=true,
    glass_orb=true, xray_scan=true,
    blueprint_scan=true, cyanotype=true,
    echo_zoom=true, echo_rotate=true, radar_sweep=true, signal_blocks=true,
    seven_segment=true, glyph_rain=true,
    shape_mosaic=true,
    polar_twist=true, brushed_steel=true, mosaic_grout=true, chain_mail=true,
    carbon_fiber=true, herringbone=true, stipple=true,
    line_wave=true, rosette_tiles=true, ascii_mono=true,
    terrazzo=true, cross_stitch=true, basket_weave=true, linocut=true, newsprint=true, stained_glass=true,
    kaleidoscope=true, accordion=true, magnifying_glass=true, slit_stretch=true, broken_mirror=true, paper_shred=true,
    fireworks=true,
    explosion=true,
    glass_break=true,
    shockwave=true,
    confetti_burst=true,
    glitter_burst=true,
    lens_flash=true,
    paper_tear=true,
    pixel_scatter=true,
    sticker_peel=true,
    tile_reveal=true,
    prism_split=true,
}
local bindings = setmetatable({}, {__mode="k"})
local function bindingContext(node)
    local owner, scope = owners[node], scopes[node]
    local base = owner and owner.context or {time=0,frame=0,fps=60,duration=1}
    if not scope then return base end
    local ctx = {}
    for k,v in pairs(base) do ctx[k]=v end
    ctx.time, ctx.duration = scope.time or 0, scope.duration
    ctx.frame = ctx.time*ctx.fps
    ctx.state_scope = scope
    return ctx
end
-- Built-in component factories may be called through a saved sequence handle
-- while the caller is evaluating root setup. Capture the actual parent's scope.
function M._component_in_context(parent,callback)
    if parent.root then parent=parent.root end
    assert(owners[parent],"component requires a composition scene")
    return reactive.with_context(bindingContext(parent),callback)
end
local bindConstructors, unwrapChild, nativeDefinition = require("layercake.node_constructors")(M, Node,
    function(parent, build, props)
        return reactive.with_context(bindingContext(parent), function() return build(props) end)
    end)
M.add = bindConstructors(nil)
local textSelectors = require("layercake.text_selectors")(reactive, bindingContext, bindings, owners, scopes)

local primitiveOutlineKinds = {
    group="Group", rectangle="Rectangle", ellipse="Ellipse", polygon="Polygon",
    star="Star", path="Path", line="Path",
}
local primitiveOutlineFields = {
    width="width", height="height", radius="radius", points="points", roundness="roundness",
    ["inner-radius"]="innerRadius", ["outer-radius"]="outerRadius",
    ["inner-roundness"]="innerRoundness", ["outer-roundness"]="outerRoundness",
    ["shape-rotation"]="shapeRotation",
}
local primitiveOutlineTransforms = {
    rotation="rotation", scale="scale", ["scale-x"]="scaleX", ["scale-y"]="scaleY",
    ["anchor-x"]="anchorX", ["anchor-y"]="anchorY", ["skew-x"]="skewX", ["skew-y"]="skewY",
}
local function finiteNumber(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end
local function lineAttributes(options)
    assert(type(options) == "table", "line requires an options table")
    local coordinates = {options.x1, options.y1, options.x2, options.y2}
    for index = 1, 4 do
        assert(finiteNumber(coordinates[index]), "line x1, y1, x2 and y2 must be finite numbers")
    end
    local attributes = {}
    for key, value in pairs(options) do
        if key ~= "x1" and key ~= "y1" and key ~= "x2" and key ~= "y2" then
            attributes[key] = value
        end
    end
    attributes.data = M.geometry.polyline(coordinates)
    return attributes
end
local function pathGeometry(value)
    return type(value) == "userdata" and getmetatable(value) == "Layercake.Path"
end
local function outlineDescriptor(value)
    return type(value) == "table" and rawget(value, "__layercake_type") == "primitive-outline"
end
local function outlineChildCount(children, context, attached)
    assert(type(children) == "table" and #children > 0,
           context .. " group must contain at least one outline child")
    local count = #children
    for key in pairs(children) do
        assert((attached and type(key) == "string") or
               (type(key) == "number" and key % 1 == 0 and key >= 1 and key <= count),
               context .. " group children must be a dense array")
    end
    return count
end
local function outlineProperty(node, options, key, alias)
    local value
    if node then
        if alias ~= key then value = node:_property_value(alias) end
        if value == nil then value = node:_property_value(key) end
    else
        value=options[alias]
        if value == nil then value = options[key:gsub("-", "_")] end
        if value == nil then value = options[key] end
        value = reactive.resolve(value)
    end
    return value
end
local function normalizeParticleOutline(value, context, ancestors, depth)
    if type(value) ~= "table" then return value end
    local node, constructor, options
    if getmetatable(value) == Node then node = value
    else constructor, options, node = nativeDefinition(value) end
    local kind = node and primitiveOutlineKinds[node.type:lower()] or primitiveOutlineKinds[constructor]
    if not kind then return value end
    if constructor == "line" and not node then options = lineAttributes(options) end
    options = options or {}
    assert(type(options) == "table", context .. " options must be a table")

    -- Retain only the local geometry and transforms needed for an outline.
    local props = {}
    for key, alias in pairs(primitiveOutlineTransforms) do
        props[key] = outlineProperty(node, options, key, alias)
    end
    if depth > 1 then
        props.x = outlineProperty(node, options, "x", "x")
        props.y = outlineProperty(node, options, "y", "y")
    end
    local result = {__layercake_type="primitive-outline", type=kind, props=props}
    if kind == "Group" then
        local identity = node or value
        assert(not ancestors[identity], context .. " group contains a cycle")
        assert(depth < 64, context .. " group exceeds the scene nesting limit")
        ancestors[identity] = true
        local children = node and node.children or options.children
        result.children = {}
        for index = 1, outlineChildCount(children, context, node ~= nil) do
            local childContext = context .. " child " .. index
            local child = normalizeParticleOutline(children[index], childContext, ancestors, depth + 1)
            assert(outlineDescriptor(child),
                   childContext .. " must be a Group, Rectangle, Ellipse, Polygon, Star, Line, or Path")
            result.children[index] = child
        end
        ancestors[identity] = nil
    else
        for key, alias in pairs(primitiveOutlineFields) do
            props[key] = outlineProperty(node, options, key, alias)
        end
        if kind == "Path" then
            local data = outlineProperty(node, options, "path-data", "data")
            if type(data) == "string" then props.data = M._path_from_svg(data)
            elseif pathGeometry(data) then props.data = data:clone() end
        end
    end
    return result
end
local function validateParticlePath(path, context)
    assert(pathGeometry(path), context .. " must be a valid Layercake path")
    local length = path:length()
    assert(length > 0 and length < math.huge, context .. " must have positive, finite length")
end
local function validateParticlePrimitive(value, context, ancestors, depth)
    local kind, props = value.type, value.props
    assert(type(kind) == "string" and primitiveOutlineKinds[kind:lower()] == kind and type(props) == "table",
           context .. " must contain supported primitive geometry")
    for key in pairs(props) do
        assert(key == "data" or finiteNumber(props[key]), context .. " " .. key .. " must be finite")
    end
    if kind == "Group" then
        assert(not ancestors[value], context .. " group contains a cycle")
        assert(depth < 64, context .. " group exceeds the scene nesting limit")
        ancestors[value] = true
        for index = 1, outlineChildCount(value.children, context) do
            local child = value.children[index]
            local childContext = context .. " child " .. index
            assert(outlineDescriptor(child),
                   childContext .. " must be a Group, Rectangle, Ellipse, Polygon, Star, Line, or Path")
            validateParticlePrimitive(child, childContext, ancestors, depth + 1)
        end
        ancestors[value] = nil
    elseif kind == "Path" then
        validateParticlePath(props.data, context)
    else
        local width, height = props.width or 0, props.height or 0
        local radius
        if kind == "Polygon" or kind == "Star" then
            local minimum = kind == "Polygon" and 3 or 2
            local points = props.points or 5
            assert(points % 1 == 0 and points >= minimum and points <= 256,
                   context .. " points must be an integer from " .. minimum .. " to 256")
            if kind == "Polygon" then radius = props.radius
            else radius = props["outer-radius"] end
        end
        assert((width > 0 and height > 0) or (radius or 0) > 0,
               context .. " must have positive dimensions or radius")
    end
end
local function validateParticleOutline(name, value)
    local context = name .. " shape"
    if outlineDescriptor(value) then
        validateParticlePrimitive(value, context, {}, 1)
    else
        assert(pathGeometry(value),
               context .. " must be a Group, Rectangle, Ellipse, Polygon, Star, Line, Path, Layercake.path, or false")
        validateParticlePath(value, context)
    end
end

local function normalizeBuiltinShaderParams(name, params)
    if type(params) ~= "table" then return params end
    local shape = (name == "fireworks" or name == "confetti_burst") and params.shape
    if name ~= "chains" and not shape then return params end
    local result={}
    for key,value in pairs(params) do
        local choices=builtinShaderEnumOptions[name..'_'..tostring(key)]
        if choices then
            local function convert(sample)
                if type(sample)=='string' then
                    for index,choice in ipairs(choices) do if sample==choice then return index-1 end end
                elseif type(sample)=='number' and sample%1==0 and sample>=0 and sample<#choices then
                    return sample -- already normalized by a prior descriptor
                end
                error(name..' parameter '..key..' must be '..table.concat(choices,', '),0)
            end
            result[key]=reactive.is(value) and value:map(convert) or convert(value)
        elseif key == "shape" and shape then
            result[key] = normalizeParticleOutline(value, name .. " shape", {}, 1)
        else result[key]=value end
    end
    return result
end

-- The native dial takes seconds since local midnight. A negative value
-- leaves the original animation in charge of the hands.
local function clockSeconds(value)
    if value == false then return -1 end
    if value == true then
        local now = os.date("*t")
        return now.hour * 3600 + now.min * 60 + now.sec
    end
    if type(value) == "number" and (value == -1 or (value >= 0 and value < 86400)) then
        return value
    end
    if type(value) == "string" then
        local h,m,s = value:match("^(%d%d?):(%d%d):(%d%d)$")
        if not h then h,m = value:match("^(%d%d?):(%d%d)$") end
        if h and tonumber(h) < 24 and tonumber(m) < 60 and tonumber(s or 0) < 60 then
            return tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(s or 0)
        end
    end
    error("clock_tower time expects HH:MM, HH:MM:SS, seconds since midnight or a boolean")
end

local function validateBuiltinShaderParams(name, params, deferReactive)
    assert(type(params) == "table", name .. " parameters must be a table")
    local spec = assert(builtinShaderSpecs[name], "Unknown built-in shader: " .. tostring(name))
    for key, value in pairs(params) do
        local expected = spec[key]
        assert(expected ~= nil, name .. " does not accept parameter " .. tostring(key))
        if key == "shape" then
            if value ~= false then validateParticleOutline(name, value) end
        else
            -- Constructors have no owning scene yet. Validate animated samples
            -- when the descriptor is attached to a node with a known clock.
            if deferReactive and reactive.contains(value) then value=expected
            else value=reactive.resolve(value) end
            if name == "clock_tower" and key == "time" then
                if value ~= true then clockSeconds(value) end
            elseif type(expected) == "number" then
                assert(type(value) == "number" and value == value and math.abs(value) < math.huge,
                       name .. " parameter " .. key .. " must be a finite number")
                if name=='chains' then
                    if key=='animation' then assert(value%1==0 and value>=0 and value<=2,'chains animation mode is invalid')
                    elseif key=='disappear_direction' then assert(value%1==0 and value>=0 and value<=1,'chains disappear_direction is invalid')
                    elseif key=='duration' then assert(value>0,'chains duration must be positive')
                    elseif key=='chain_count' then assert(value%1==0 and value>=1 and value<=16,'chains chain_count must be an integer from 1 to 16')
                    elseif key=='seed' then assert(value%1==0 and value>=0 and value<=65535,'chains seed must be an integer from 0 to 65535')end
                end
            else
                local hex = type(value) == "string" and value:match("^#%x%x%x%x%x%x$")
                local vector = type(value) == "table" and #value == 3
                if vector then
                    for index = 1, 3 do
                        local component = value[index]
                        vector = vector and type(component) == "number" and component == component and
                                 math.abs(component) < math.huge
                    end
                    for index in pairs(value) do
                        vector = vector and type(index) == "number" and index >= 1 and
                                 index <= 3 and index == math.floor(index)
                    end
                end
                assert(hex or vector, name .. " parameter " .. key ..
                       " must be a #RRGGBB color or a three-number vector")
            end
        end
    end
end

local function shadertoyUniformType(name, value)
    value = reactive.resolve(value)
    assert(type(name) == "string" and name:match("^[A-Za-z_][A-Za-z0-9_]*$") and
           not name:match("^gl_"), "ShaderToy uniform names must be GLSL identifiers")
    assert(name ~= "layercake_matrix" and name ~= "layercake_opacity" and
           name ~= "qt_Matrix" and name ~= "qt_Opacity" and
           name ~= "layercake_time" and name ~= "layercake_frame" and
           name ~= "layercake_fps" and name ~= "layercake_resolution" and
           name ~= "shadertoy_channel_resolution" and
           name ~= "shadertoy_mouse" and name ~= "shadertoy_date",
           "ShaderToy uniform name is reserved: " .. name)
    if type(value) == "number" then
        assert(value == value and value ~= math.huge and value ~= -math.huge,
               "ShaderToy uniform " .. name .. " must be finite")
        return "float"
    end
    if type(value) == "boolean" then return "bool" end
    if type(value) == "string" and value:match("^#%x%x%x%x%x%x$") then
        return "vec3"
    end
    if type(value) == "table" then
        local length = #value
        assert(length >= 2 and length <= 4,
               "ShaderToy uniform " .. name .. " needs a vector of 2 to 4 numbers")
        for index = 1, length do
            assert(type(value[index]) == "number" and
                   value[index] == value[index] and
                   value[index] ~= math.huge and value[index] ~= -math.huge,
                   "ShaderToy uniform " .. name .. " needs a dense finite vector")
        end
        for key, component in pairs(value) do
            assert(type(key) == "number" and key == math.floor(key) and
                   key >= 1 and key <= length and type(component) == "number",
                   "ShaderToy uniform " .. name .. " needs a dense numeric vector")
        end
        return "vec" .. length
    end
    error("ShaderToy uniform " .. name .. " needs a number, boolean, color, or numeric vector")
end

local function resolveAsset(source)
    if type(source) ~= "string" then return source end
    local resolved = M._resolved_assets and M._resolved_assets[source]
    if resolved then return resolved end
    assert(not source:match("^https?://"),
           "Remote asset must be declared in composition assets: " .. source)
    return source
end

local function clockUniforms(property, value, binding)
    local params = property == "source" and value.params or value
    if params.time == nil or type(params.time) == "number" then return value, binding end
    -- Retain the live expression so every frame samples the local clock.
    if params.time == true then binding = binding or value end
    local normalized = reactive.copy(value)
    local uniforms = property == "source" and normalized.params or normalized
    uniforms.time = clockSeconds(params.time)
    return normalized, binding
end

local function applyAttributes(self, attributes, refreshing)
    local builtin
    if self.type == "Shader" then
        local source = attributes.source or self.props.source
        if type(source) == "table" and reactive.contains(source) then source = reactive.resolve(source) end
        if type(source)=="table" and source.__layercake_type=="builtin-shader" then
            builtin = source.shader
            validateBuiltinShaderParams(builtin, source.params)
        end
    end
    for key, value in pairs(attributes) do
        if key == "motion_blur" or key == "motion-blur" then
            assert(type(value) == "boolean", "motion_blur must be true or false")
            assert(owners[self] and owners[self].videoSetup,
                "declare motion_blur during setup, not in frame callbacks")
        end
        local property = key == "name" and "layer-id" or key:gsub("_", "-")
        if property=="selector" and self.type=="Text" and not refreshing then
            value=textSelectors.prepare(self,value)
        end
        if property=="uniforms" and shadertoyUniformTypes[self] and not refreshing then
            local merged = {}
            local authored = bindings[self] and bindings[self].uniforms or self.props.uniforms
            for name, prior in pairs(authored or {}) do merged[name]=prior end
            for name, current in pairs(value) do merged[name]=current end
            value=merged
        end
        -- Reactive values and compound uniforms are tables. Skip the recursive
        -- search for ordinary scalar attributes on large scenes.
        local binding = type(value) == "table" and reactive.contains(value) and value
        if binding then value = reactive.resolve(binding) end
        if self.type == "Polygon" and property == "points" then
            assert(finiteNumber(value) and value % 1 == 0 and value >= 3 and value <= 256,
                   "polygon points must be an integer from 3 to 256")
        end
        if property == "effects" then
            assert(type(value) == "table", "effects expects an array")
            for _, effect in ipairs(value) do
                local name = type(effect) == "table" and type(effect.type) == "string" and effect.type:gsub("-", "_")
                if builtinFilterNames[name] then validateBuiltinShaderParams(name, effect.params) end
            end
        end
        if property == "src" then value = resolveAsset(value) end
        if builtin then
            if property == "uniforms" then validateBuiltinShaderParams(builtin, value) end
            if builtin == "clock_tower" and (property == "source" or property == "uniforms") then
                value, binding = clockUniforms(property, value, binding)
            end
        end
        if property == "uniforms" and shadertoyUniformTypes[self] then
            assert(type(value) == "table", "ShaderToy uniforms must be a table")
            local merged = {}
            for name, prior in pairs(self.props.uniforms or {}) do merged[name] = prior end
            for name, current in pairs(value) do
                local expected = shadertoyUniformTypes[self][name]
                assert(expected or name == "shadertoy_mouse" or name == "shadertoy_date",
                       "Undeclared ShaderToy uniform: " .. tostring(name))
                if expected then
                    assert(shadertoyUniformType(name, current) == expected,
                           "ShaderToy uniform type changed: " .. name)
                end
                merged[name] = current
            end
            value = merged
        end
        -- A rejected set_params must leave the last valid animation active.
        -- Save the authored expression only after validating its sample.
        if not refreshing then
            if binding then
                bindings[self] = bindings[self] or {}
                bindings[self][property] = binding
            elseif bindings[self] then
                bindings[self][property] = nil
                if next(bindings[self])==nil then bindings[self]=nil end
            end
        end
        if self._layercake_identity then
            incremental.write(self, property, value)
            textSelectors.touch(self,property)
        else
            self.props[property] = value
        end
    end
    return self
end
local function setAttributes(self, attributes, refreshing)
    -- Resolve a property batch in its owning scene once, rather than rebuilding
    -- the same context for every field in a component's retained style.
    return reactive.with_context(bindingContext(self), function()
        return applyAttributes(self, attributes, refreshing)
    end)
end
function Node:set(attributes)
    -- Plain retained Text paint/opacity writes never read scene-clock values.
    -- These two scalar keys need no spelling normalization or reactive sample.
    -- Preserve binding removal, selector notification and the ordinary journal.
    if self.type=="Text" and self._layercake_identity and self.props.source==nil and
       type(attributes)=="table" and getmetatable(attributes)==nil then
        local scalar=true
        for key,value in pairs(attributes) do
            if not ((key=="color" and type(value)=="string") or
                    (key=="opacity" and type(value)=="number")) then scalar=false;break end
        end
        if scalar then
            local bound=bindings[self]
            for key,value in pairs(attributes) do
                if bound then bound[key]=nil end
                incremental.write(self,key,value)
                textSelectors.touch(self,key)
            end
            if bound and next(bound)==nil then bindings[self]=nil end
            return self
        end
    end
    return setAttributes(self, attributes, false)
end

-- Merge named parameters without replacing other uniforms. For built-ins,
-- the shader's defaults remain in its source descriptor.
function Node:set_params(params)
    assert(self.type == "Shader", "set_params requires a Shader node")
    assert(type(params) == "table", "set_params expects a parameters table")
    local uniforms = {}
    local authored = bindings[self] and bindings[self].uniforms or self.props.uniforms
    for name, value in pairs(authored or {}) do uniforms[name] = value end
    for name, value in pairs(params) do uniforms[name] = value end
    return self:set {uniforms = uniforms}
end

-- Keep handles alive while excluding inactive scenes from the native tree.
function Node:show(visible)
    assert(self.type ~= "Scene", "Hide a child group rather than the scene root")
    incremental.show(self, not visible)
    return self
end

-- Sample a source directly so dependent visuals do not rely on binding order.
function Node:_property_value(key)
    local source = bindings[self] and bindings[self][key]
    if source == nil then return self.props[key] end
    return reactive.with_context(bindingContext(self), function() return reactive.resolve(source) end)
end

function Node:unset(...)
    for _, key in ipairs({...}) do
        if key == "motion_blur" or key == "motion-blur" then
            assert(owners[self] and owners[self].videoSetup,
                "declare motion_blur during setup, not in frame callbacks")
        end
        local property = key == "name" and "layer-id" or key:gsub("_", "-")
        incremental.write(self, property, nil)
        if property=="selector" then textSelectors.unset(self) end
        if bindings[self] then bindings[self][property] = nil end
    end
    return self
end

local function attachChild(parent, kind, attributes, initialize)
    local parent3d = parent.type == "Scene3D" or parent.type == "Group3D" or
        parent.type == "Mesh3D" or parent.type == "Model3D" or parent.type == "Camera3D" or parent.type == "Light3D"
    if kind == "Group" and parent3d then kind = "Group3D" end
    local child3d = kind == "Group3D" or kind == "Mesh3D" or kind == "Model3D" or
        kind == "Camera3D" or kind == "Light3D"
    assert(parent3d == child3d, "3D nodes must be inside a Scene3D viewport; 2D nodes must be outside it")
    local child = setmetatable({type = kind, props = {}, children = {}}, Node)
    owners[child], scopes[child] = owners[parent], scopes[parent]
    incremental.attach(owners[child],child,parent)
    child.add = bindConstructors(child)
    child:set(attributes or {})
    incremental.finish(child)
    textSelectors.register(child)
    if initialize then initialize(child) end
    parent.children[#parent.children + 1] = child
    return child
end
local function addChild(parent, kind, attributes, initialize)
    if parent._add_child then return parent:_add_child(kind,attributes,attachChild,initialize) end
    return attachChild(parent,kind,attributes,initialize)
end

-- Attach authored vector assets using the same node handles as ordinary shapes.
function Node:import(tree)
    local node = addChild(self, tree.type, tree.props)
    for _, child in ipairs(tree.children or {}) do node:import(child) end
    return node
end

-- Compose reusable visual presets into fresh node properties. Later tables win.
-- Normalize spelling before merging so font-family and font_family override
-- the same property, just as Node:set does.
function M.style(...)
    assert(select("#", ...) > 0, "style requires at least one properties table")
    local result = {}
    for index = 1, select("#", ...) do
        local properties = select(index, ...)
        assert(type(properties) == "table", "style layer " .. index .. " must be a table")
        for key, value in pairs(properties) do
            assert(type(key) == "string", "style property names must be strings")
            result[key:gsub("-", "_")] = value
        end
    end
    return result
end

for method, kind in pairs {
    group = "Group", rectangle = "Rectangle", ellipse = "Ellipse", polygon = "Polygon",
    text = "Text", path = "Path", image = "Image", shader = "Shader", mask = "Mask",
    boolean = "Boolean", star = "Star", clip = "Clip", rich_text = "RichText",
    scene3d = "Scene3D", group3d = "Group3D", mesh = "Mesh3D",
    model = "Model3D", camera = "Camera3D", light = "Light3D",
} do
    Node[method] = function(self, attributes) return addChild(self, kind, attributes) end
end

function Node:line(options)
    return self:path(lineAttributes(options))
end

function Node:text_entrance(options)
    return M._create_text_entrance(self, options)
end
function Node:radar_text(options)
    return M.components.radar_text(self, options)
end
function Node:orbit_rings(options)
    return M.components.orbit_rings(self, options)
end
function Node:glint_text(options)
    return M.components.glint_text(self, options)
end
function Node:mirror_title(options)
    return M.components.mirror_title(self, options)
end
function Node:outline_tunnel(options)
    return M.components.outline_tunnel(self, options)
end
function Node:counterpoint_type(options)
    return M.components.counterpoint_type(self, options)
end
function Node:spiral_text(options)
    return M.components.spiral_text(self, options)
end
function Node:type_mosaic(options)
    return M.components.type_mosaic(self, options)
end
function Node:beat_replace(options)
    return M.components.beat_replace(self, options)
end
function Node:pixel_crash(options)
    return M.components.pixel_crash(self, options)
end
function Node:zipper_title(options)
    return M.components.zipper_title(self, options)
end
function Node:trace_title(options)
    return M.components.trace_title(self, options)
end
function Node:type_shuttle(options)
    return M.components.type_shuttle(self, options)
end
function Node:split_headline(options)
    return M.components.split_headline(self, options)
end
function Node:split_caption(options)
    return M.components.split_caption(self, options)
end
function Node:outline_offset(options)
    return M.components.outline_offset(self, options)
end
function Node:caption_relay(options)
    return M.components.caption_relay(self, options)
end
function Node:lyric_duet(options)
    return M.components.lyric_duet(self, options)
end
function Node:star_punctuation(options)
    return M.components.star_punctuation(self, options)
end
function Node:lyric_handoff(options)
    return M.components.lyric_handoff(self, options)
end
function Node:defocus_exit(options)
    return M.components.defocus_exit(self, options)
end
function Node:syllable_stutter(options)
    return M.components.syllable_stutter(self, options)
end
function Node:credit_lockup(options)
    return M.components.credit_lockup(self, options)
end
function Node:neon_city(options)
    return M.components.neon_city(self, options)
end
function Node:lane_flow(options)
    return M.components.lane_flow(self, options)
end
function Node:speed_ribbons(options)
    return M.components.speed_ribbons(self, options)
end
function Node:road_reflections(options)
    return M.components.road_reflections(self, options)
end
function Node:overhead_lanes(options)
    return M.components.overhead_lanes(self, options)
end
function Node:sign_parallax(options)
    return M.components.sign_parallax(self, options)
end
function Node:heart_lamps(options)
    return M.components.heart_lamps(self, options)
end
function Node:wheel_glint(options)
    return M.components.wheel_glint(self, options)
end
function Node:swing_charm(options)
    return M.components.swing_charm(self, options)
end
function Node:rearview_mirror(options)
    return M.components.rearview_mirror(self, options)
end
function Node:dash_indicators(options)
    return M.components.dash_indicators(self, options)
end
function Node:chrome_insignia(options)
    return M.components.chrome_insignia(self, options)
end
function Node:lens_ghosts(options)
    return M.components.lens_ghosts(self, options)
end
function Node:bokeh_drift(options)
    return M.components.bokeh_drift(self, options)
end
function Node:phosphor_title(options)
    return M.components.phosphor_title(self, options)
end

-- Paste ShaderToy Image/Common GLSL or load either part from a local file.
-- Channels are optional local image paths, in iChannel0..iChannel3 order.
function Node:shadertoy(options)
    if type(options) == "string" then options = {code = options} end
    assert(type(options) == "table", "shadertoy expects an options table or Image shader code")
    assert((options.code == nil) ~= (options.code_file == nil),
           "shadertoy requires exactly one of code or code_file")
    assert(options.code == nil or (type(options.code) == "string" and options.code:find("%S")),
           "shadertoy code must be nonempty GLSL text")
    assert(options.code_file == nil or (type(options.code_file) == "string" and options.code_file:find("%S")),
           "shadertoy code_file must be a nonempty file path")
    assert(options.common == nil or options.common_file == nil,
           "shadertoy accepts either common or common_file, not both")
    assert(options.common == nil or type(options.common) == "string",
           "shadertoy common must be GLSL text")
    assert(options.common_file == nil or (type(options.common_file) == "string" and options.common_file:find("%S")),
           "shadertoy common_file must be a nonempty file path")
    local channels = {}
    if options.channels ~= nil then
        assert(type(options.channels) == "table", "shadertoy channels must be a table")
        for index, value in pairs(options.channels) do
            assert(type(index) == "number" and index == math.floor(index) and
                   index >= 1 and index <= 4 and type(value) == "string",
                   "shadertoy channels must contain up to four image paths")
        end
    end
    for index = 1, 4 do
        channels[index] = options.channels and
            resolveAsset(options.channels[index]) or ""
    end
    local parameterTypes = {}
    if options.uniforms ~= nil then
        assert(type(options.uniforms) == "table", "ShaderToy uniforms must be a table")
        for name, parameter in pairs(options.uniforms) do
            if name == "shadertoy_mouse" or name == "shadertoy_date" then
                parameter = reactive.with_context(bindingContext(self),
                    function() return reactive.resolve(parameter) end)
                assert(type(parameter) == "table" and #parameter == 4,
                       "ShaderToy built-in uniforms need four numbers")
            else
                parameterTypes[name] = reactive.with_context(bindingContext(self),
                    function() return shadertoyUniformType(name, parameter) end)
            end
        end
    end
    local attributes = {}
    for key, value in pairs(options) do
        if key ~= "code" and key ~= "code_file" and key ~= "common" and
           key ~= "common_file" and key ~= "channels" and
           key ~= "mouse" and key ~= "date" then
            attributes[key] = value
        end
    end
    attributes.source = {__layercake_type = "shadertoy",
                         code = options.code or "",
                         code_file = options.code_file and resolveAsset(options.code_file) or "",
                         common = options.common or "",
                         common_file = options.common_file and resolveAsset(options.common_file) or "",
                         parameter_types = parameterTypes,
                         channels = channels}
    if options.mouse or options.date then
        local uniforms = {}
        for key, value in pairs(attributes.uniforms or {}) do uniforms[key] = value end
        if options.mouse then uniforms.shadertoy_mouse = options.mouse end
        if options.date then uniforms.shadertoy_date = options.date end
        attributes.uniforms = uniforms
    end
    local node = self:shader(attributes)
    shadertoyUniformTypes[node] = parameterTypes
    return node
end

M.inputs = {}
M.assets = {}
function M.assets.path(source)
    assert(type(source) == "string", "asset source must be a string")
    local resolved = M._resolved_assets and M._resolved_assets[source]
    assert(resolved, "Asset must be declared in composition assets: " .. source)
    return resolved
end
local inputKinds = {string=true, number=true, integer=true, boolean=true, enum=true, color=true, image=true, video=true, audio=true, font=true, file=true, object=true, array=true}
local function inputDescriptor(kind, options)
    options = options or {}; assert(type(options) == "table", kind .. " expects an options table")
    local result = {__layercake_input=kind, title=options.title, description=options.description, default=options.default, optional=options.optional == true}
    for key, value in pairs(options) do
        if key ~= "title" and key ~= "description" and key ~= "default" and key ~= "optional" then
            assert(key == "choices" or key == "fields" or key == "items" or key == "min" or key == "max" or key == "min_length" or key == "max_length" or key == "kind", kind .. " does not accept option " .. tostring(key))
            result[key] = value
        end
    end
    if kind == "enum" then assert(type(result.choices) == "table" and #result.choices > 0, "enum requires choices") end
    return result
end
for kind in pairs(inputKinds) do M.inputs[kind] = function(options) return inputDescriptor(kind, options) end end
-- Slider constructors share the same resolved value types as their scalar
-- counterparts. The Preview UI can therefore consume them without changing
-- composition evaluation semantics.
local function sliderBounds(options, kind)
    assert(type(options) == "table" and type(options.min) == "number" and type(options.max) == "number" and options.min < options.max,
           kind .. " requires numeric min and max bounds with min < max")
    return options
end
M.inputs.integer_slider = function(options) local r=inputDescriptor("integer", sliderBounds(options, "integer_slider")); r.__layercake_input="integer_slider"; return r end
M.inputs.number_slider = function(options) local r=inputDescriptor("number", sliderBounds(options, "number_slider")); r.__layercake_input="number_slider"; return r end
M.inputs.integer_range_slider = function(options)
    options = sliderBounds(options, "integer_range_slider"); local item = inputDescriptor("integer", {min=options.min, max=options.max})
    return {__layercake_input="integer_range_slider", title=options.title, description=options.description,
            default=options.default, optional=options.optional == true, min=options.min, max=options.max, min_length=2, max_length=2,
            items=item}
end
M.inputs.number_range_slider = function(options)
    options = sliderBounds(options, "number_range_slider"); local item = inputDescriptor("number", {min=options.min, max=options.max})
    return {__layercake_input="number_range_slider", title=options.title, description=options.description,
            default=options.default, optional=options.optional == true, min=options.min, max=options.max, min_length=2, max_length=2,
            items=item}
end
function M.inputs.separator(options) options=options or {}; return {__layercake_input="separator",title=options.title,description=options.description} end
function M.inputs.group(options)
    assert(type(options)=="table" and type(options.items)=="table", "group requires an items table")
    local result=inputDescriptor("object", options); result.__layercake_input="group"; result.items=options.items; return result
end
local function resolveInput(d, value, path)
    if d.__layercake_input == "integer_slider" then d=setmetatable({__layercake_input="integer",default=d.default,optional=d.optional,min=d.min,max=d.max},{__index=d}) end
    if d.__layercake_input == "number_slider" then d=setmetatable({__layercake_input="number",default=d.default,optional=d.optional,min=d.min,max=d.max},{__index=d}) end
    if d.__layercake_input == "integer_range_slider" then d=setmetatable({__layercake_input="array",default=d.default,optional=d.optional,min_length=2,max_length=2,items=d.items},{__index=d}) end
    if d.__layercake_input == "number_range_slider" then d=setmetatable({__layercake_input="array",default=d.default,optional=d.optional,min_length=2,max_length=2,items=d.items},{__index=d}) end
    if value==nil then value=d.default end
    if value==nil and not d.optional and (d.__layercake_input=="group" or d.__layercake_input=="object") then value={} end
    if value==nil then if d.optional then return nil else error(path.." is required") end end
    local kind=d.__layercake_input
    if kind=="group" or kind=="object" then
        assert(type(value)=="table",path.." must be an object")
        local out={}; for k,c in pairs(kind=="group" and d.items or d.fields or {}) do out[k]=resolveInput(c,value[k],path.."."..k) end
        return out
    end
    if kind=="array" then
        assert(type(value)=="table",path.." must be an array")
        local length=#value
        for i=1,length do assert(value[i]~=nil,path.." must be a dense array") end
        for k in pairs(value) do assert(type(k)=="number" and k%1==0 and k>=1 and k<=length,path.." must be a dense array") end
        if d.min_length then assert(length>=d.min_length,path.." must contain at least "..d.min_length.." items") end
        if d.max_length then assert(length<=d.max_length,path.." must contain at most "..d.max_length.." items") end
        local out={}; for i=1,length do out[i]=resolveInput(d.items,value[i],path.."["..i.."]") end
        return out
    end
    if kind=="number" or kind=="integer" then
        assert(type(value)=="number" and value<math.huge and value>-math.huge and
               (kind~="integer" or value%1==0),path.." must be a finite "..kind)
        if d.min then assert(value>=d.min,path.." must be at least "..d.min) end
        if d.max then assert(value<=d.max,path.." must be at most "..d.max) end
    elseif kind=="boolean" then assert(type(value)=="boolean",path.." must be a boolean")
    elseif kind=="enum" then
        local found=false; for _,choice in ipairs(d.choices) do if value==choice then found=true; break end end
        assert(found,path.." must be one of the declared choices")
    else
        assert(type(value)=="string",path.." must be a string")
        if d.min_length or d.max_length then
            local length=utf8.len(value); assert(length,path.." must be valid UTF-8")
            if d.min_length then assert(length>=d.min_length,path.." is too short") end
            if d.max_length then assert(length<=d.max_length,path.." is too long") end
        end
    end
    return value
end
local function resolveInputs(schema, values)
    local out={}; values=values or {}; for k,d in pairs(schema or {}) do if d.__layercake_input~="separator" then out[k]=resolveInput(d,values[k],k) end end; return out
end
function M.color_ramp(stops)
    assert(type(stops) == "table", "color_ramp expects an array of stops")
    local result = {__layercake_type = "color-ramp", stops = {}}
    for i, stop in ipairs(stops) do
        assert(type(stop) == "table" and type(stop.stop) == "number" and type(stop.color) == "string",
               "color_ramp stops require numeric stop and string color")
        assert(stop.stop >= 0 and stop.stop <= 1, "color_ramp stop must be between 0 and 1")
        result.stops[i] = {stop = stop.stop, color = stop.color}
    end
    assert(#result.stops >= 2, "color_ramp requires at least two stops")
    return result
end
M.graphics = {}
-- Curated, self-contained backgrounds. A constructor returns a source
-- descriptor for scene:shader; only named parameters live in this table.
M.bg = {}
builtinShaderSpecs = {
    terrazzo = {
        amount=1.0, size=22.0, density=0.8, polish=0.65, accent_color={1,0.59,0.32},
        speed=0.14, seed=521.0, phase=0.0, time_offset=0.0,
    },
    cross_stitch = {
        amount=1.0, size=12.0, thickness=0.24, sheen=0.65, cloth_color={0.94,0.86,0.74},
        speed=0.2, phase=0.0, time_offset=0.0,
    },
    basket_weave = {
        amount=1.0, size=18.0, angle=32.0, relief=0.8, warmth=0.45,
        speed=0.12, seed=523.0, phase=0.0, time_offset=0.0,
    },
    linocut = {
        amount=1.0, spacing=9.0, angle=-30.0, warp=0.7, contrast=1.25,
        ink_color={0.08,0.13,0.21}, paper_color={1,0.89,0.69},
        speed=0.16, seed=541.0, phase=0.0, time_offset=0.0,
    },
    newsprint = {
        amount=1.0, size=8.0, registration=1.6, contrast=1.2,
        ink_color={0.06,0.13,0.22}, accent_color={0.96,0.23,0.12},
        speed=0.2, phase=0.0, time_offset=0.0,
    },
    stained_glass = {
        amount=1.0, size=30.0, lead=2.5, saturation=1.4, glow=0.65,
        lead_color={0.06,0.07,0.12}, speed=0.15, seed=557.0, phase=0.0, time_offset=0.0,
    },
    kaleidoscope = {
        amount=1.0, sectors=7.0, zoom=1.15, angle=15.0, center_x=0.5, center_y=0.5,
        speed=0.08, phase=0.0, time_offset=0.0,
    },
    accordion = {
        amount=1.0, folds=6.0, compression=0.38, perspective=0.16, shading=0.65,
        speed=0.18, phase=0.0, time_offset=0.0,
    },
    magnifying_glass = {
        amount=1.0, radius=0.24, zoom=2.1, orbit=0.2, rim=0.65, center_x=0.5, center_y=0.5,
        speed=0.16, phase=0.0, time_offset=0.0,
    },
    slit_stretch = {
        amount=1.0, width=0.34, travel=0.28, angle=0.0, softness=0.08,
        speed=0.16, phase=0.0, time_offset=0.0,
    },
    broken_mirror = {
        amount=1.0, size=58.0, offset=12.0, rotation=12.0, bevel=1.5,
        speed=0.18, seed=569.0, phase=0.0, time_offset=0.0,
    },
    paper_shred = {
        amount=1.0, strips=24.0, stagger=0.6, flutter=0.4, gap=0.08,
        speed=0.15, seed=577.0, phase=0.0, time_offset=0.0,
    },
    fireworks = {
        amount=1, progress=0, center_x=0.5, center_y=0.5, scale=1, seed=1101, count=1,
        color={0.337255,0.862745,1}, accent={1,0.741176,0.376471},
        shape=false,
    },
    explosion = {
        amount=1, progress=0, center_x=0.5, center_y=0.5, scale=1, seed=1102,
        color={1,0.396078,0.207843}, accent={1,0.94902,0.635294},
    },
    glass_break = {
        amount=1, progress=0, center_x=0.5, center_y=0.5, scale=1, seed=1103,
        color={0.611765,0.819608,1}, accent={0.921569,0.968627,1},
    },
    shockwave = {
        amount=1, progress=0, center_x=0.5, center_y=0.5, scale=1, seed=1104,
        color={0.266667,0.780392,0.956863}, accent={0.905882,0.980392,1},
    },
    confetti_burst = {
        amount=1, progress=0, center_x=0.5, center_y=0.5, scale=1, seed=1105,
        color={0.94902,0.333333,0.458824}, accent={0.443137,0.870588,1},
        shape=false,
    },
    glitter_burst = {
        amount=1, progress=0, center_x=0.5, center_y=0.5, scale=1, seed=1113,
        color={0.917647,0.458824,0.819608}, accent={1,0.913725,0.615686},
    },
    lens_flash = {
        amount=1, progress=0, center_x=0.5, center_y=0.5, scale=1, seed=1114,
        color={1,0.635294,0.290196}, accent={1,0.945098,0.803922},
    },
    paper_tear = {
        amount=1, progress=0, center_x=0.5, center_y=0.5, scale=1, seed=1115,
        color={0.917647,0.839216,0.698039}, accent={1,0.980392,0.941176},
    },
    pixel_scatter = {
        amount=1, progress=0, center_x=0.5, center_y=0.5, scale=1, seed=1116,
        color={0.231373,0.686275,0.933333}, accent={0.737255,0.937255,1},
    },
    sticker_peel = {
        amount=1, progress=0, center_x=0.5, center_y=0.5, scale=1, seed=1118,
        color={0.211765,0.411765,0.745098}, accent={0.992157,0.952941,0.847059},
    },
    tile_reveal = {
        amount=1, progress=0, center_x=0.5, center_y=0.5, scale=1, seed=1119,
        color={0.223529,0.396078,0.435294}, accent={0.94902,0.898039,0.8},
    },
    prism_split = {
        amount=1, progress=0, center_x=0.5, center_y=0.5, scale=1, seed=1120,
        color={0.952941,0.223529,0.603922}, accent={0.270588,0.839216,0.92549},
    },
    chains = {
        amount=1,
        animation=0,
        disappear_direction=0,
        at=0,
        duration=3,
        chain_count=4,
        link_size=28,
        thickness=4,
        seed=23,
        color={0.3803921568627451,0.35294117647058826,0.3137254901960784},
        rust_color={0.6,0.2784313725490196,0.13333333333333333},
        highlight_color={0.8235294117647058,0.7607843137254902,0.6588235294117647},
        rust=0.7,
        roughness=0.8,
        shine=0.35,
        speed=1,
        phase=0,
        time_offset=0,
    },
    frayed_fabric = {
        amount=1,
        width=28,
        seed=1199,
        speed=0.5,
        phase=0,
        time_offset=0,
        strand_length=10,
        density=0.7,
        wind=0.75,
        gust=0.65,
        thickness=0.8,
        color={0.92,0.84,0.66},
        accent_color={0.57,0.4,0.24},
    },
    shoreline = {
        amount=1,
        width=24,
        wave_height=0.7,
        foam=0.8,
        turbulence=0.65,
        wash=0.6,
        color={0.07,0.45,0.62},
        foam_color={0.88,0.99,1},
        seed=1009,
        speed=0.45,
        phase=0,
        time_offset=0,
    },
    arc_weld = {
        amount=1,
        width=24,
        sparks=0.75,
        heat=0.9,
        cooling=0.6,
        seam=0.7,
        color={0.38,0.46,0.53},
        hot_color={1,0.89,0.64},
        seed=1031,
        speed=0.6,
        phase=0,
        time_offset=0,
    },
    chase_lights = {
        amount=1,
        width=18,
        spacing=22,
        bulb_size=5,
        chase=0.8,
        glow=0.7,
        flicker=0.1,
        color={1,0.83,0.36},
        accent_color={1,0.33,0.48},
        seed=1033,
        speed=0.7,
        phase=0,
        time_offset=0,
    },
    chain_drive = {
        amount=1,
        width=22,
        link_size=20,
        thickness=2,
        twist=0.4,
        shine=0.75,
        color={0.61,0.68,0.76},
        accent_color={0.91,0.95,1},
        seed=1039,
        speed=0.5,
        phase=0,
        time_offset=0,
    },
    contour_sonar = {
        amount=1,
        width=28,
        spacing=6,
        thickness=1,
        fade=0.7,
        glow=0.4,
        color={0.38,0.95,0.8},
        accent_color={0.82,1,0.96},
        seed=1049,
        speed=0.6,
        phase=0,
        time_offset=0,
    },
    sand_erosion = {
        amount=1,
        width=26,
        grain=1.5,
        erosion=0.6,
        gust=0.7,
        wind=8,
        density=0.8,
        color={0.86,0.66,0.43},
        accent_color={1,0.94,0.69},
        seed=1051,
        speed=0.4,
        phase=0,
        time_offset=0,
    },
    water_stream = {
        amount=1,
        width=12,
        ripples=0.7,
        foam=0.65,
        turbulence=0.55,
        depth=0.65,
        color={0.1,0.55,0.86},
        foam_color={0.85,0.98,1},
        seed=953,
        speed=0.35,
        phase=0,
        time_offset=0,
    },
    money_flow = {
        amount=1,
        width=22,
        bill_size=26,
        coin_ratio=0.35,
        detail=0.9,
        shimmer=0.6,
        color={0.18823529411764706,0.6196078431372549,0.3607843137254902},
        coin_color={1.0,0.7215686274509804,0.1803921568627451},
        seed=31,
        speed=0.65,
        phase=0,
        time_offset=0,
    },
    lava_stream = {
        amount=1,
        width=22,
        crust=0.48,
        turbulence=0.65,
        heat=0.8,
        bubbles=0.5,
        color={1.0,0.25098039215686274,0.023529411764705882},
        hot_color={1.0,0.9490196078431372,0.45098039215686275},
        seed=41,
        speed=0.55,
        phase=0,
        time_offset=0,
    },
    sketched_border = {
        amount=1,
        width=10,
        strokes=3,
        roughness=0.6,
        grain=0.55,
        wobble=0.55,
        color={0.12941176470588237,0.1607843137254902,0.2},
        seed=23,
        speed=0.8,
        phase=0,
        time_offset=0,
    },
    dashed_outline = {
        amount=1,
        stroke_width=10,
        dash_width=0,
        dash_length=12,
        gap_length=8,
        dash_offset=0,
        color={1,1,1},
        dash_color={0.06274509803921569,0.09411764705882353,0.15294117647058825},
        speed=36,
        phase=0,
        time_offset=0,
    },
    marker_outline = {
        amount=1,
        width=20,
        roughness=0.6,
        wobble=0.65,
        color={0.1607843137254902,0.20392156862745098,0.23137254901960785},
        seed=23,
        speed=0.8,
        phase=0,
        time_offset=0,
    },
    god_rays = {
        amount=1,
        reach=72,
        width=9,
        density=0.7,
        spread=0.45,
        center_x=.5,
        center_y=.5,
        intensity=1,
        shimmer=0.55,
        color={1.0,0.8941176470588236,0.6392156862745098},
        seed=79,
        speed=0.6,
        phase=0,
        time_offset=0,
    },
    speed_lines = {
        amount=1,
        reach=60,
        width=1.4,
        density=0.7,
        center_x=.5,
        center_y=.5,
        dash=0.6,
        taper=0.65,
        color={0.7176470588235294,0.9137254901960784,1.0},
        seed=83,
        speed=0.7,
        phase=0,
        time_offset=0,
    },
    glitch_border = {
        amount=1,
        width=9,
        block_size=8,
        displacement=6,
        rgb_split=3,
        frequency=4,
        intensity=0.85,
        color={0.28627450980392155,0.9019607843137255,0.8823529411764706},
        seed=89,
        speed=0.8,
        phase=0,
        time_offset=0,
    },
    police_tape = {
        amount=1,
        width=24,
        lettering=1,
        stripe_scale=18,
        stripe_width=0.35,
        wear=0.12,
        color={1.0,0.788235294117647,0.023529411764705882},
        ink_color={0.03529411764705882,0.03529411764705882,0.043137254901960784},
        seed=17,
        speed=0.4,
        phase=0,
        time_offset=0,
    },
    neon_tube = {
        amount=1,
        width=8,
        glow=0.8,
        pulse=0.3,
        flicker=0.15,
        glass=0.75,
        color={0.10196078431372549,0.9215686274509803,1.0},
        seed=53,
        speed=0.7,
        phase=0,
        time_offset=0,
    },
    growing_vines = {
        amount=1,
        growth=1,
        width=1.6,
        reach=18,
        leaf_size=9,
        density=0.7,
        curl=0.65,
        color={0.22,0.58,0.16},
        seed=863,
        speed=0.18,
        phase=0,
        time_offset=0,
    },
    burning_fire = {
        amount=1,
        height=36,
        width=1.5,
        turbulence=0.7,
        wind=0,
        gust=0.85,
        gust_frequency=1,
        gust_duration=1,
        intensity=1,
        color={1,0.24,0.025},
        core_color={1,0.98,0.86},
        seed=853,
        speed=0.35,
        phase=0,
        time_offset=0,
    },
    smoke = {
        amount=1,
        rise=44,
        width=1.5,
        spread=14,
        curl=0.65,
        wind=0,
        gust=0.85,
        gust_frequency=1,
        gust_duration=1,
        density=0.75,
        color={0.58,0.62,0.68},
        seed=857,
        speed=0.22,
        phase=0,
        time_offset=0,
    },
    lightning = {
        amount=1,
        width=1.25,
        reach=8,
        branching=0.55,
        flicker=0.65,
        glow=0.8,
        scale=22,
        intensity=1,
        color={0.25,0.65,1},
        seed=859,
        speed=0.4,
        phase=0,
        time_offset=0,
        envelope=0,
    },
    candy_stripes = {
        amount=1,
        speed=0.18,
        phase=0,
        time_offset=0,
        width=24,
        twist=0.6,
        gloss=0.75,
        contrast=0.7,
        angle=35,
        tint={0.85,0.04,0.12},
    },
    braided_stream = {
        amount=1.0,
        scale=80.0,
        width=0.28,
        meander=0.65,
        refraction=7.0,
        foam=0.6,
        angle=12.0,
        tint={0.35,0.85,1.0},
        seed=647.0,
        speed=0.18,
        phase=0.0,
        time_offset=0.0,
    },
    voxel_relief = {
        amount=1.0,
        size=18.0,
        height=0.65,
        bevel=0.12,
        light_angle=-35.0,
        shade=0.7,
        perspective=0.55,
        speed=0.16,
        phase=0.0,
        time_offset=0.0,
    },
    speed_boost = {
        amount=1.0,
        stretch=24.0,
        streaks=0.75,
        separation=0.55,
        pulse=0.65,
        angle=0.0,
        tint={0.3,0.8,1.0},
        speed=0.25,
        phase=0.0,
        time_offset=0.0,
    },
    respawn_dither = {
        amount=1.0,
        size=4.0,
        progress=0.65,
        scatter=14.0,
        glow=0.7,
        band=0.3,
        angle=90.0,
        tint={0.4,0.9,1.0},
        seed=673.0,
        speed=0.18,
        phase=0.0,
        time_offset=0.0,
    },
    neural_paths = {
        amount=1,
        spacing=48,
        synapse=2.4,
        branching=0.65,
        activation=0.85,
        retention=0.28,
        tint={0.2,0.95,1},
        seed=701,
        speed=0.18,
        phase=0,
        time_offset=0,
    },
    tensor_planes = {
        amount=1,
        planes=5,
        spacing=12,
        angle=-25,
        grid=0.45,
        depth_shade=0.65,
        speed=0.16,
        phase=0,
        time_offset=0,
    },
    op_checker = {
        amount=1,
        size=48,
        bend=0.65,
        contrast=0.8,
        colorize=0.8,
        angle=18,
        first_color={1,0.12,0.5},
        second_color={0.05,0.88,0.95},
        speed=0.12,
        phase=0,
        time_offset=0,
    },
    chromatic_rings = {
        amount=1,
        spacing=42,
        eccentricity=0.35,
        wave=0.45,
        softness=0.25,
        colorize=0.85,
        center_x=0.5,
        center_y=0.5,
        first_color={1,0.1,0.4},
        second_color={0.05,0.8,1},
        third_color={1,0.82,0.12},
        speed=0.14,
        phase=0,
        time_offset=0,
    },
    microchip = {
        amount=1,
        size=48,
        pins=8,
        etch=0.65,
        shine=0.7,
        speed=0.18,
        seed=521,
        phase=0,
        time_offset=0,
    },
    fiber_optics = {
        amount=1,
        spacing=6,
        bend=8,
        focus=0.5,
        glow=0.8,
        speed=0.25,
        seed=523,
        phase=0,
        time_offset=0,
    },
    logic_gates = {
        amount=1,
        size=40,
        weight=1.4,
        activity=0.7,
        brightness=1.3,
        speed=0.22,
        seed=541,
        phase=0,
        time_offset=0,
    },
    spell_circle = {
        amount=1,
        radius=0.42,
        rings=4,
        symbols=12,
        width=1.2,
        glow=0.8,
        tint={0.65,0.4,1},
        center_x=0.5,
        center_y=0.5,
        speed=0.15,
        phase=0,
        time_offset=0,
    },
    dragon_embers = {
        amount=1,
        size=38,
        cracks=0.07,
        heat=0.8,
        speed=0.2,
        seed=571,
        phase=0,
        time_offset=0,
        charring=0.55,
    },
    steam_veil = {
        amount=1.0,
        scale=56.0,
        density=0.45,
        drift=0.4,
        refraction=4.0,
        brightness=0.4,
        speed=0.2,
        seed=379.0,
        phase=0.0,
        time_offset=0.0,
    },
    knife_cuts = {
        amount=1.0,
        size=24.0,
        gap=0.08,
        lift=6.0,
        angle=-15.0,
        shading=0.6,
        speed=0.2,
        seed=383.0,
        phase=0.0,
        time_offset=0.0,
    },
    luggage_tags = {
        amount=1.0,
        size=36.0,
        swing=0.3,
        string_width=0.8,
        hole=0.08,
        wear=0.3,
        speed=0.16,
        seed=433.0,
        phase=0.0,
        time_offset=0.0,
    },
    heartbeat = {
        amount=1.0,
        spacing=28.0,
        height=0.35,
        width=1.3,
        trail=0.6,
        glow=0.8,
        tint={0.2,1,0.55},
        variation=1.0,
        rhythm=0.85,
        seed=443.0,
        speed=0.18,
        phase=0.0,
        time_offset=0.0,
    },
    sonogram = {
        amount=1.0,
        grain=0.55,
        frequency=1.5,
        contrast=1.3,
        scan=0.6,
        tint={0.7,0.85,0.72},
        center_x=0.5,
        center_y=1.0,
        speed=0.2,
        seed=449.0,
        phase=0.0,
        time_offset=0.0,
    },
    handheld = {
        amount=1.0,
        size=4.0,
        contrast=1.2,
        dither=0.7,
        response=0.4,
        tint={0.65,0.8,0.3},
        speed=0.2,
        phase=0.0,
        time_offset=0.0,
    },
    damage_flash = {
        amount=1.0,
        force=0.6,
        width=0.12,
        shake=5.0,
        tint={1,0.13,0.08},
        scanlines=0.25,
        speed=0.25,
        phase=0.0,
        time_offset=0.0,
    },
    binary_stream = {
        amount=1.0,
        size=14.0,
        flow=0.7,
        density=0.85,
        contrast=1.0,
        brightness=1.2,
        speed=0.3,
        seed=461.0,
        phase=0.0,
        time_offset=0.0,
    },
    syntax_highlight = {
        amount=1.0,
        size=14.0,
        indent=0.3,
        density=0.8,
        brightness=1.2,
        palette=0.65,
        speed=0.22,
        seed=463.0,
        phase=0.0,
        time_offset=0.0,
    },
    byte_blocks = {
        amount=1.0,
        size=20.0,
        gap=0.12,
        packing=0.85,
        pulse=0.6,
        brightness=1.2,
        speed=0.2,
        phase=0.0,
        time_offset=0.0,
    },
    data_packets = {
        amount=1.0,
        size=24.0,
        packet_length=0.6,
        trail=0.4,
        jitter=0.35,
        brightness=1.3,
        speed=0.25,
        seed=467.0,
        phase=0.0,
        time_offset=0.0,
    },
    flag_wave = {
        amount=1.0,
        amplitude=12.0,
        wavelength=72.0,
        flutter=0.35,
        shading=0.5,
        angle=0.0,
        speed=0.18,
        phase=0.0,
        time_offset=0.0,
    },
    page_curl = {
        amount=1.0,
        curl=0.6,
        radius=0.12,
        angle=0.0,
        shading=0.6,
        backside=0.65,
        speed=0.15,
        phase=0.0,
        time_offset=0.0,
    },
    cushion = {
        amount=1.0,
        inflation=0.6,
        roundness=1.5,
        shading=0.5,
        zoom=0.92,
        speed=0.18,
        phase=0.0,
        time_offset=0.0,
    },
    triangular_facets = {
        amount=1.0,
        size=28.0,
        bevel=0.08,
        relief=0.65,
        variation=0.12,
        speed=0.18,
        seed=311.0,
        phase=0.0,
        time_offset=0.0,
    },
    hex_relief = {
        amount=1.0,
        size=26.0,
        depth=0.6,
        rim=0.1,
        gloss=0.6,
        light_angle=25.0,
        speed=0.18,
        phase=0.0,
        time_offset=0.0,
    },
    wood_rings = {
        amount=1.0,
        scale=48.0,
        warp=0.4,
        grain=0.3,
        warmth=0.6,
        speed=0.15,
        seed=331.0,
        phase=0.0,
        time_offset=0.0,
    },
    crosshatch = {
        amount=1.0,
        spacing=9.0,
        width=0.8,
        layers=3.0,
        angle=30.0,
        contrast=1.0,
        speed=0.16,
        phase=0.0,
        time_offset=0.0,
    },
    scratchboard = {
        amount=1.0,
        size=12.0,
        strokes=4.0,
        width=1.0,
        jitter=0.5,
        contrast=1.0,
        speed=0.2,
        seed=337.0,
        phase=0.0,
        time_offset=0.0,
    },
    plotter_paths = {
        amount=1.0,
        size=18.0,
        bend=0.5,
        thickness=1.3,
        follow=0.8,
        trail=0.65,
        speed=0.2,
        phase=0.0,
        time_offset=0.0,
    },
    constellation = {
        amount=1.0,
        size=28.0,
        radius=2.0,
        links=0.7,
        drift=0.3,
        brightness=1.4,
        speed=0.18,
        seed=347.0,
        phase=0.0,
        time_offset=0.0,
    },
    pinwheel_tiles = {
        amount=1.0,
        size=28.0,
        blades=4.0,
        twist=0.55,
        gap=0.12,
        shine=0.4,
        speed=0.2,
        seed=349.0,
        phase=0.0,
        time_offset=0.0,
    },
    flip_discs = {
        amount=1.0,
        size=20.0,
        tilt=1.0,
        gap=0.1,
        contrast=1.0,
        brightness=1.0,
        speed=0.2,
        seed=353.0,
        phase=0.0,
        time_offset=0.0,
    },
    aperture_tiles = {
        amount=1.0,
        size=36.0,
        blades=6.0,
        opening=0.65,
        spin=0.25,
        shading=0.6,
        speed=0.2,
        phase=0.0,
        time_offset=0.0,
    },
    lcd_cells = {
        amount=1.0,
        size=12.0,
        gap=0.12,
        grid=0.25,
        response=0.65,
        brightness=1.2,
        speed=0.2,
        phase=0.0,
        time_offset=0.0,
    },
    zipper_rows = {
        amount=1.0,
        size=32.0,
        opening=0.6,
        tooth=0.25,
        stagger=0.35,
        shading=0.5,
        speed=0.2,
        phase=0.0,
        time_offset=0.0,
    },
    polar_twist = {
        amount=1.0,
        turns=0.3,
        radius=0.7,
        falloff=2.0,
        center_x=0.5,
        center_y=0.5,
        speed=0.17,
        phase=0.0,
        time_offset=0.0,
    },
    brushed_steel = {
        amount=1.0,
        grain=0.25,
        brush_scale=3.0,
        angle=0.0,
        metallic=0.75,
        highlight=0.65,
        speed=0.18,
        seed=239.0,
        phase=0.0,
        time_offset=0.0,
    },
    mosaic_grout = {
        amount=1.0,
        size=28.0,
        grout=0.08,
        bevel=0.15,
        relief=0.6,
        variation=0.12,
        speed=0.18,
        seed=257.0,
        phase=0.0,
        time_offset=0.0,
    },
    chain_mail = {
        amount=1.0,
        size=24.0,
        thickness=0.13,
        overlap=0.25,
        shine=0.8,
        tilt=0.35,
        speed=0.2,
        seed=263.0,
        phase=0.0,
        time_offset=0.0,
    },
    carbon_fiber = {
        amount=1.0,
        size=12.0,
        angle=45.0,
        depth=0.6,
        shine=0.7,
        tint={0.12,0.14,0.16},
        speed=0.2,
        phase=0.0,
        time_offset=0.0,
    },
    herringbone = {
        amount=1.0,
        size=32.0,
        angle=0.0,
        grain=0.25,
        bevel=0.12,
        gloss=0.6,
        speed=0.18,
        seed=271.0,
        phase=0.0,
        time_offset=0.0,
    },
    stipple = {
        amount=1.0,
        size=8.0,
        contrast=1.0,
        coverage=0.85,
        jitter=0.5,
        animate=0.4,
        speed=0.25,
        seed=277.0,
        phase=0.0,
        time_offset=0.0,
    },
    line_wave = {
        amount=1.0,
        spacing=12.0,
        thickness=0.65,
        bend=3.0,
        frequency=80.0,
        angle=0.0,
        contrast=1.0,
        speed=0.2,
        phase=0.0,
        time_offset=0.0,
    },
    rosette_tiles = {
        amount=1.0,
        size=28.0,
        petals=6.0,
        radius=0.4,
        pinch=0.4,
        spin=0.4,
        brightness=1.1,
        speed=0.2,
        seed=281.0,
        phase=0.0,
        time_offset=0.0,
    },
    ascii_mono = {
        amount=1.0,
        size=16.0,
        contrast=1.0,
        exposure=1.0,
        gamma=1.0,
        dither=0.35,
        invert=0.0,
        speed=0.2,
        seed=293.0,
        phase=0.0,
        time_offset=0.0,
    },
    chromatic_breath = {
        amount=1.0,
        separation=8.0,
        radius=0.6,
        center_x=0.5,
        center_y=0.5,
        twist=0.2,
        speed=0.2,
        phase=0.0,
        time_offset=0.0,
    },
    focus_orbit = {
        amount=1.0,
        radius=0.22,
        feather=0.08,
        blur=10.0,
        orbit=0.25,
        center_x=0.5,
        center_y=0.5,
        speed=0.14,
        phase=0.0,
        time_offset=0.0,
    },
    spherical_wrap = {
        amount=1.0,
        radius=0.45,
        rotation=0.0,
        tilt=15.0,
        shading=0.6,
        gloss=0.4,
        speed=0.12,
        phase=0.0,
        time_offset=0.0,
    },
    cylindrical_wrap = {
        amount=1.0,
        radius=0.42,
        rotation=0.0,
        tilt=0.0,
        shading=0.6,
        gloss=0.35,
        speed=0.14,
        phase=0.0,
        time_offset=0.0,
    },
    glass_orb = {
        amount=1.0,
        radius=0.24,
        magnify=1.8,
        refraction=12.0,
        gloss=0.55,
        orbit=0.2,
        center_x=0.5,
        center_y=0.5,
        speed=0.12,
        phase=0.0,
        time_offset=0.0,
    },
    xray_scan = {
        amount=1.0,
        contrast=1.5,
        edge_strength=1.2,
        scan=0.5,
        width=0.12,
        color={0.3,0.85,1.0},
        speed=0.2,
        phase=0.0,
        time_offset=0.0,
    },
    blueprint_scan = {
        amount=1.0,
        scale=24.0,
        width=1.5,
        grid=0.25,
        ink=0.9,
        color={0.3,0.85,1.0},
        base=0.15,
        speed=0.18,
        phase=0.0,
        time_offset=0.0,
    },
    cyanotype = {
        amount=1.0,
        exposure=1.2,
        contrast=1.2,
        grain=0.15,
        develop=0.35,
        tint={0.03,0.2,0.55},
        speed=0.15,
        seed=179.0,
        phase=0.0,
        time_offset=0.0,
    },
    echo_zoom = {
        amount=1.0,
        zoom=0.08,
        echoes=5.0,
        decay=0.6,
        strength=0.8,
        center_x=0.5,
        center_y=0.5,
        speed=0.15,
        phase=0.0,
        time_offset=0.0,
    },
    echo_rotate = {
        amount=1.0,
        angle=6.0,
        echoes=5.0,
        decay=0.6,
        strength=0.7,
        center_x=0.5,
        center_y=0.5,
        speed=0.15,
        phase=0.0,
        time_offset=0.0,
    },
    radar_sweep = {
        amount=1.0,
        width=0.12,
        trail=0.6,
        rings=0.2,
        detail=1.5,
        base=0.25,
        color={0.2,1.0,0.5},
        center_x=0.5,
        center_y=0.5,
        speed=0.18,
        phase=0.0,
        time_offset=0.0,
    },
    signal_blocks = {
        amount=1.0,
        size=24.0,
        shift=16.0,
        density=0.2,
        chroma=2.0,
        hold=4.0,
        speed=0.5,
        seed=193.0,
        phase=0.0,
        time_offset=0.0,
    },
    seven_segment = {
        amount=1.0,
        size=18.0,
        thickness=0.1,
        gap=0.04,
        brightness=1.3,
        background=0.08,
        change=0.7,
        speed=0.3,
        seed=199.0,
        phase=0.0,
        time_offset=0.0,
    },
    glyph_rain = {
        amount=1.0,
        size=14.0,
        trail=0.45,
        density=0.7,
        brightness=1.4,
        background=0.1,
        speed=0.3,
        seed=211.0,
        phase=0.0,
        time_offset=0.0,
    },
    shape_mosaic = {
        amount=1.0,
        size=18.0,
        gap=0.15,
        morph=0.8,
        spin=0.4,
        brightness=1.1,
        speed=0.25,
        seed=227.0,
        phase=0.0,
        time_offset=0.0,
    },
    lenticular_tilt = {
        amount=1.0,
        pitch=12.0,
        shift=14.0,
        tilt=0.7,
        ridge=0.25,
        angle=0.0,
        speed=0.2,
        phase=0.0,
        time_offset=0.0,
    },
    parallax_relief = {
        amount=1.0,
        depth=12.0,
        light_angle=-135.0,
        shading=0.7,
        gloss=0.4,
        speed=0.16,
        phase=0.0,
        time_offset=0.0,
    },
    radial_slats = {
        amount=1.0,
        sectors=12.0,
        twist=0.25,
        gap=0.035,
        center_x=0.5,
        center_y=0.5,
        speed=0.18,
        phase=0.0,
        time_offset=0.0,
    },
    polar_wrap = {
        amount=1.0,
        radius=0.48,
        inner_radius=0.12,
        rotation=0.0,
        center_x=0.5,
        center_y=0.5,
        speed=0.1,
        phase=0.0,
        time_offset=0.0,
    },
    recursive_zoom = {
        amount=1.0,
        ratio=0.55,
        rotation=0.0,
        center_x=0.5,
        center_y=0.5,
        speed=0.18,
        phase=0.0,
        time_offset=0.0,
    },
    spectral_echo = {
        amount=1.0,
        spacing=18.0,
        echoes=4.0,
        decay=0.6,
        angle=0.0,
        intensity=0.8,
        speed=0.2,
        phase=0.0,
        time_offset=0.0,
    },
    halation = {
        amount=1.0,
        radius=12.0,
        threshold=0.5,
        softness=0.15,
        intensity=1.0,
        tint={1.0,0.24,0.08},
        speed=0.2,
        phase=0.0,
        time_offset=0.0,
    },
    crt_display = {
        amount=1.0,
        curvature=0.12,
        pitch=3.0,
        scanlines=0.3,
        mask=0.4,
        roll=0.4,
        brightness=1.25,
        speed=0.2,
        phase=0.0,
        time_offset=0.0,
    },
    laser_raster = {
        amount=1.0,
        width=18.0,
        pitch=4.0,
        detail=1.5,
        brightness=1.2,
        base=0.3,
        angle=0.0,
        color={0.2,1.0,0.6},
        speed=0.2,
        phase=0.0,
        time_offset=0.0,
    },
    pencil_wobble = {
        amount=1.0,
        jitter=1.8,
        scale=18.0,
        width=1.2,
        strength=0.8,
        paper=0.2,
        speed=0.8,
        seed=151.0,
        phase=0.0,
        time_offset=0.0,
    },
    ascii_mosaic = {
        amount=1.0,
        size=12.0,
        contrast=1.2,
        background=0.12,
        change=0.6,
        speed=0.4,
        seed=163.0,
        phase=0.0,
        time_offset=0.0,
    },
    liquid_warp = {
        amount=1.0,
        scale=60.0,
        distortion=14.0,
        complexity=0.6,
        speed=0.18,
        seed=167.0,
        phase=0.0,
        time_offset=0.0,
    },
    dot_orbit = {
        amount=1.0,
        pitch=14.0,
        radius=0.22,
        orbit=0.23,
        gloss=0.6,
        scatter=0.7,
        speed=0.3,
        seed=173.0,
        phase=0.0,
        time_offset=0.0,
    },
    cmyk_press = {
        amount=1.0,
        pitch=10.0,
        registration=1.5,
        dot_gain=0.0,
        ink_density=0.9,
        angle=15.0,
        paper=0.15,
        phase=0.0,
        speed=0.15,
        time_offset=0.0,
    },
    pin_art = {
        amount=1.0,
        pitch=12.0,
        lift=8.0,
        radius=0.34,
        gloss=0.65,
        wave=0.5,
        light_angle=-135.0,
        phase=0.0,
        speed=0.2,
        time_offset=0.0,
    },
    sliding_tiles = {
        amount=1.0,
        size=40.0,
        travel=7.0,
        gap=0.04,
        stagger=0.8,
        angle=0.0,
        phase=0.0,
        speed=0.22,
        time_offset=0.0,
        seed=107.0,
    },
    wave_ribbons = {
        amount=1.0,
        band_height=22.0,
        amplitude=12.0,
        twist=0.65,
        frequency=0.8,
        angle=0.0,
        phase=0.0,
        speed=0.25,
        time_offset=0.0,
    },
    vhs_tracking = {
        amount=1.0,
        jitter=3.0,
        tracking=18.0,
        chroma=2.0,
        scanlines=0.15,
        grain=0.1,
        line_height=3.0,
        phase=0.0,
        speed=0.4,
        time_offset=0.0,
        seed=109.0,
    },
    lacquer = {
        amount=1.0,
        gloss=0.8,
        width=0.25,
        curvature=0.5,
        roughness=0.15,
        light_angle=-30.0,
        tint={1.0,0.98,0.95},
        phase=0.0,
        speed=0.18,
        time_offset=0.0,
        seed=127.0,
    },
    circuit_trace = {
        amount=1.0,
        size=28.0,
        width=1.3,
        nodes=0.7,
        glow=0.8,
        base=0.25,
        color={0.3,1.0,0.65},
        phase=0.0,
        speed=0.25,
        time_offset=0.0,
        seed=131.0,
    },
    cut_crystal = {
        amount=1.0,
        size=40.0,
        refraction=8.0,
        dispersion=0.4,
        gloss=0.7,
        angle=0.0,
        phase=0.0,
        speed=0.15,
        time_offset=0.0,
        seed=137.0,
    },
    anamorphic_flare = {
        amount=1.0,
        reach=64.0,
        threshold=0.6,
        softness=0.15,
        intensity=0.8,
        angle=0.0,
        tint={0.45,0.75,1.0},
        phase=0.0,
        speed=0.25,
        time_offset=0.0,
    },
    diffraction_spikes = {
        amount=1.0,
        reach=32.0,
        rays=6.0,
        threshold=0.6,
        softness=0.15,
        intensity=0.8,
        rotation=0.0,
        tint={1.0,0.85,0.6},
        phase=0.0,
        speed=0.15,
        time_offset=0.0,
    },
    glitter_coat = {
        amount=1.0,
        size=8.0,
        density=0.35,
        intensity=0.75,
        sharpness=0.65,
        tint={1.0,0.9,0.65},
        phase=0.0,
        speed=0.4,
        time_offset=0.0,
        seed=149.0,
    },
    liquid_chrome = {
        amount=1.0, scale=64.0, flow=.65, relief=.7, reflectivity=.8, color_retention=.7,
        light_angle=-135.0, tint={.78,.88,1.0}, phase=0.0, speed=.12, time_offset=0.0, seed=61.0,
    },
    oil_slick = {
        amount=1.0, thickness=.6, scale=96.0, turbulence=.65, strength=.65, saturation=1.0,
        light_angle=-135.0, phase=0.0, speed=.12, time_offset=0.0, seed=67.0,
    },
    caustic_light = {
        amount=1.0, scale=50.0, intensity=.75, sharpness=.65, distortion=.65,
        color={.45,.9,1.0}, phase=0.0, speed=.14, time_offset=0.0, seed=71.0,
    },
    ripple_lens = {
        amount=1.0, amplitude=8.0, wavelength=48.0, damping=1.4, center_x=.5, center_y=.5,
        chromatic=.18, phase=0.0, speed=.6, time_offset=0.0,
    },
    glass_tiles = {
        amount=1.0, size=32.0, bevel=.18, refraction=10.0, dispersion=.15, gloss=.65,
        angle=0.0, phase=0.0, speed=.12, time_offset=0.0, seed=73.0,
    },
    led_matrix = {
        amount=1.0, pitch=8.0, radius=.38, brightness=1.4, glow=.4, scan=.35, scan_width=.18,
        angle=0.0, phase=0.0, speed=.3, time_offset=0.0,
    },
    embroidered_stitch = {
        amount=1.0, stitch_size=10.0, thread_width=.22, relief=.7, variation=.25,
        angle=-35.0, light_angle=-130.0, phase=0.0, speed=.15, time_offset=0.0, seed=79.0,
    },
    vinyl_groove = {
        amount=1.0, spacing=5.0, depth=.6, center_x=.5, center_y=.5, eccentricity=.15,
        gloss=.75, light_angle=-130.0, phase=0.0, speed=.15, time_offset=0.0,
    },
    jelly = {
        amount=1.0, stretch=.12, wobble=.035, frequency=3.0, damping=.15,
        phase=0.0, speed=.6, time_offset=0.0,
    },
    bevel_light = {
        amount=1.0, width=4.0, depth=.8, gloss=.65, detail=.35, light_angle=-135.0,
        phase=0.0, speed=.15, time_offset=0.0,
    },
    edge_current = {
        amount=1.0, width=3.0, pulse_length=.18, pulses=3.0, glow=1.0, detail=.5,
        center_x=.5, center_y=.5, color={.25,.85,1.0},
        phase=0.0, speed=.2, time_offset=0.0,
    },
    rain_lens = {
        amount=1.0, drop_size=14.0, density=.7, refraction=.65, highlight=.65, trail=.4,
        phase=0.0, speed=.35, time_offset=0.0, seed=41.0,
    },
    heat_haze = {
        amount=1.0, distortion=10.0, scale=48.0, turbulence=.7, falloff=.3, angle=-90.0,
        phase=0.0, speed=.35, time_offset=0.0, seed=43.0,
    },
    engraving = {
        amount=1.0, spacing=6.0, width=.6, angle=-35.0, depth=.6, progress=1.0, light_angle=-130.0,
        phase=0.0, speed=.15, time_offset=0.0,
    },
    sequin_flip = {
        amount=1.0, size=12.0, tilt=2.4, wavelength=10.0, angle=0.0, gloss=.8,
        phase=0.0, speed=.25, time_offset=0.0, seed=53.0,
    },
    cracked_glaze = {
        amount=1.0, cell_size=36.0, growth=1.0, gap=1.5, depth=.7, gloss=.45,
        light_angle=-130.0, center_x=.5, center_y=.5,
        phase=0.0, speed=.18, time_offset=0.0, seed=59.0,
    },
    ink_weather = {
        speed = 1.0, time_offset = 0.0, spread = 1.28, detail = 1.0, glow = 0.62,
        blue = {0.025, 0.115, 0.48}, violet = {0.30, 0.13, 0.55},
        rose = {0.99, 0.37, 0.52}, cyan = {0.08, 0.67, 0.76},
    },
    aurora = {
        speed = 0.3, wave_amplitude = 0.12, wave_detail = 0.04,
        ribbon_y = 0.74, ribbon_width = 16.0, filament_density = 170.0,
        glow = 1.0, background = {0.045, 0.054, 0.057},
        gold = {0.68, 0.47, 0.17}, teal = {0.08, 0.4, 0.34},
    },
    velvet_light = {
        position_x = 0.70, position_y = 0.62, radius = 0.45,
        softness = 0.90, intensity = 0.65, drift = 0.12,
        angle = -24.0, stretch = 1.8, grain = 0.035,
        speed = 0.35, time_offset = 0.0, seed = 7.0,
        background = {0.012, 0.015, 0.032},
        warm = {0.96, 0.74, 0.52}, cool = {0.32, 0.25, 0.62},
        blue = {0.08, 0.18, 0.48},
    },
    focus_reveal = {
        progress = 0.58, angle = 0.0, softness = 0.12, blur = 18.0,
        edge_width = 0.025, glow = 0.40, trail = 0.45,
        turbulence = 0.35, detail = 1.0, speed = 0.6,
        time_offset = 0.0, seed = 7.0,
        edge_color = {0.42, 0.90, 0.94}, haze_color = {1.0, 0.79, 0.51},
    },
    holographic_foil = {
        amount=1.0, angle=-35.0, scale=3.0, intensity=.8, roughness=.65,
        phase=0.0, speed=.12, time_offset=0.0, seed=11.0,
    },
    frosted_glass = {
        amount=1.0, diffusion=8.0, grain_scale=1.5, frost=.65, drift=1.0,
        speed=0.0, time_offset=0.0, seed=13.0,
    },
    woven_fabric = {
        amount=1.0, thread_size=5.0, contrast=.8, roughness=.65, angle=0.0,
        phase=0.0, speed=0.0, time_offset=0.0, seed=17.0,
    },
    risograph_ink = {
        amount=1.0, registration=2.5, grain=.55, grain_scale=1.0,
        ink_density=.9, paper=.2, phase=0.0, speed=.12, time_offset=0.0, seed=23.0,
    },
    fluted_glass = {
        rib_width = 32.0, angle = 0.0, refraction = 0.65, dispersion = 0.12,
        highlight = 0.5, amount = 1.0, phase = 0.0, speed = 0.0, time_offset = 0.0,
    },
    foil_glide = {
        position = 0.58, angle = -25.0, width = 0.16, softness = 0.65, intensity = 0.65,
        bands = 2.0, ripple = 0.12, grain = 0.03, speed = 0.10, time_offset = 0.0, seed = 7.0,
        pearl = {1.0, 0.98, 0.90}, gold = {1.0, 0.70, 0.29},
        violet = {0.62, 0.48, 0.95}, cyan = {0.34, 0.94, 1.0},
    },
    silk_current = {
        fold_scale = 1.40, flow_angle = -25.0, warp = 0.45,
        sheen = 0.65, sharpness = 32.0, light_angle = 135.0,
        quiet_area = 0.65, grain = 0.012, speed = 0.20, time_offset = 0.0, seed = 9.0,
        background = {0.008, 0.023, 0.043}, petrol = {0.035, 0.20, 0.31},
        sea_glass = {0.65, 0.91, 0.87},
    },
    dune_light = {
        scale = 1.30, height = 0.45, ridge_count = 4.0, warp = 0.20,
        light_angle = 35.0, light_height = 0.65, contrast = 1.0,
        grain = 0.06, speed = 0.12, time_offset = 0.0, seed = 4.0,
        sand = {0.98, 0.82, 0.65}, clay = {0.62, 0.28, 0.18},
        background = {1.0, 0.87, 0.72},
    },
    prism_drift = {
        rib_count = 18.0, angle = -8.0, bend = 0.6, refraction = 0.45,
        dispersion = 0.18, glow = 1.0, quiet_area = 0.95, grain = 0.008,
        speed = 0.12, time_offset = 0.0, seed = 21.0,
        background = {0.012, 0.018, 0.052}, indigo = {0.055, 0.10, 0.40},
        violet = {0.40, 0.12, 0.66}, apricot = {1.0, 0.52, 0.24},
    },
    eclipse_halo = {
        radius = 0.515, center_x = 0.896, center_y = 0.497, softness = 0.18,
        glow = 0.80, rim_width = 0.020, light_angle = -140.0, drift = 0.025,
        quiet_area = 0.90, grain = 0.010, speed = 0.08, time_offset = 0.0, seed = 23.0,
        background = {0.004, 0.007, 0.012}, apricot = {1.0, 0.61, 0.36}, ivory = {1.0, 0.98, 0.90},
    },
    chromatic_weave = {
        density = 32.0, warp = 0.35, interference = 0.60, angle = 0.0,
        line_width = 0.035, glow = 0.65, quiet_area = 0.95,
        grain = 0.008, speed = 0.12, time_offset = 0.0, seed = 19.0,
        background = {0.003, 0.009, 0.016}, teal = {0.05, 0.55, 0.70},
        violet = {0.45, 0.08, 0.90}, amber = {1.0, 0.63, 0.35},
    },
    paper_fold = {
        folds = 3.0, depth = 0.25, angle = 30.0, spread = 21.0, softness = 0.06,
        anchor_x = 0.40, anchor_y = 0.81, drift = 0.04, quiet_area = 0.80,
        grain = 0.008, speed = 0.06, time_offset = 0.0, seed = 17.0,
        ivory = {0.99, 0.96, 0.90}, peach = {1.0, 0.83, 0.69}, shadow = {0.66, 0.61, 0.69},
    },
    topographic_drift = {
        density = 22.0, line_width = 0.75, drift = 0.10, glow = 1.0,
        speed = 0.16, time_offset = 0.0, seed = 41.0, grain = 0.015,
        background = {0.035, 0.047, 0.055}, teal = {0.14, 0.28, 0.32}, cyan = {0.19, 0.65, 0.80},
    },
    lava_lagoon = {
        scale = 1.0, drift = 0.12, edge_width = 0.014, glow = 1.0, grain = 0.018,
        speed = 0.18, time_offset = 0.0, seed = 43.0,
        background = {0.082353, 0.054902, 0.094118}, plum = {0.207843, 0.054902, 0.149020},
        coral = {0.933333, 0.266667, 0.196078}, gold = {1.0, 0.815686, 0.470588},
    },
    orbiting_arcs = {
        band_width = 0.12, rotation = 0.0, glow = 1.0, grain = 0.02,
        speed = 0.10, time_offset = 0.0, seed = 47.0,
        background = {0.062745, 0.074510, 0.082353}, petrol = {0.090196, 0.188235, 0.250980},
        cyan = {0.137255, 0.721569, 0.937255}, amber = {0.874510, 0.694118, 0.478431},
    },
    pentagon_tunnel = {
        center_x = 0.5, center_y = 0.48, rotation = 0.0, spacing = 0.24,
        glow = 1.0, vignette = 0.25, grain = 0.008,
        speed = 0.22, time_offset = 0.0, seed = 7.0,
        background = {0.06, 0.062, 0.065}, band = {0.16, 0.165, 0.17},
        blue = {0.03, 0.19, 0.27},
    },
    swirly_tunnel = {
        center_x = 0.5, center_y = 0.48, rotation = 0.0, spacing = 0.32,
        swirl = 5.0, twist = 0.08, glow = 1.0, vignette = 0.25, grain = 0.008,
        speed = 0.22, time_offset = 0.0, seed = 7.0,
        background = {0.04, 0.042, 0.045}, band = {0.14, 0.145, 0.15},
        blue = {0.005, 0.19, 0.30},
    },
    synthwave = {
        horizon = 0.59, sun_x = 0.5, sun_y = 0.38, sun_radius = 0.273,
        stripe_count = 7.0, mountain_height = 0.115,
        grid_scale = 1.0, grid_width = 1.1, glow = 0.65,
        speed = 0.45, time_offset = 0.0, seed = 17.0,
        background = {0.028, 0.008, 0.095}, haze = {0.82, 0.008, 0.48},
        sun_top = {1.0, 0.91, 0.16}, sun_bottom = {1.0, 0.025, 0.42},
        mountain = {0.08, 0.022, 0.15},
        grid_pink = {0.95, 0.025, 0.80}, grid_blue = {0.30, 0.12, 1.0},
    },
    rose_window = {
        petals = 12.0, lead = 0.007, glow = 0.75, grain = 0.023,
        speed = 0.32, time_offset = 0.0, seed = 167.0,
        frame = {0.045, 0.025, 0.11}, cobalt = {0.12, 0.38, 0.92}, ruby = {0.95, 0.13, 0.38},
        amber = {1, 0.65, 0.15},
    },
    pendulum_wave = {
        count = 18.0, swing = 0.56, trail = 0.75, grain = 0.008,
        speed = 0.85, time_offset = 0.0, seed = 173.0,
        background = {0.012, 0.019, 0.046}, cyan = {0.05, 0.99, 0.86}, magenta = {1, 0.14, 0.52},
    },
    dotted_wave = {
        rows = 32.0, height = 0.14, point_size = 1.0, grain = 0.008,
        speed = 0.6, time_offset = 0.0, seed = 181.0,
        background = {0.045, 0.018, 0.105}, trough = {0.29, 0.19, 0.91}, crest = {1, 0.48, 0.67},
    },
    truchet_paths = {
        rows = 5.0, gap = 0.17, dashes = 0.75, grain = 0.018,
        speed = 0.22, time_offset = 0.0, seed = 191.0,
        ground = {0.95, 0.65, 0.82}, track = {0.27, 0.13, 0.53}, stripe = {1, 0.93, 0.45},
    },
    night_train = {
        windows = 1.0, travel = 1.0, moon_size = 0.098, grain = 0.016,
        speed = 0.54, time_offset = 0.0, seed = 239.0,
        sky = {0.034, 0.055, 0.18}, mist = {0.29, 0.7, 0.85}, iron = {0.031, 0.044, 0.095},
        enamel = {0.72, 0.13, 0.18}, lamp = {1.0, 0.81, 0.43},
    },
    clock_tower = {
        face_light = 1.0, tower_x = 0.65, rate = 1.0, time = -1.0, grain = 0.018,
        speed = 0.45, time_offset = 0.0, seed = 257.0,
        sky = {0.018, 0.098, 0.17}, fog = {0.21, 0.73, 0.67}, stone = {0.042, 0.16, 0.2},
        copper = {0.7, 0.42, 0.19}, ivory = {1.0, 0.88, 0.53},
    },
    alpine_glow = {
        sun_x = 0.67, sun_y = 0.32, sun_radius = 0.094, relief = 1.0, mist = 0.65,
        speed = 0.35, time_offset = 0.0, seed = 67.0,
        sky = {0.42, 0.32, 0.63}, haze = {1.0, 0.55, 0.43}, sun = {1.0, 0.94, 0.72},
        ridge = {0.10, 0.07, 0.23},
    },
    moonlit_tide = {
        horizon = 0.54, moon_x = 0.37, moon_y = 0.31, moon_radius = 0.114,
        waves = 1.0, shimmer = 1.0, speed = 0.32, time_offset = 0.0, seed = 71.0,
        sky = {0.013, 0.026, 0.13}, mist = {0.23, 0.51, 0.84},
        ocean = {0.012, 0.04, 0.14}, moon = {0.79, 0.98, 1.0},
    },
    firefly_garden = {
        grass_height = 0.4, breeze = 0.65, density = 0.78, glow = 1.0,
        speed = 0.42, time_offset = 0.0, seed = 73.0,
        sky = {0.008, 0.072, 0.10}, mist = {0.14, 0.54, 0.42},
        grass = {0.012, 0.112, 0.092}, light = {1.0, 0.94, 0.29},
    },
    cloud_sea = {
        horizon = 0.54, scale = 1.0, billow = 1.0, silver_lining = 0.8,
        speed = 0.22, time_offset = 0.0, seed = 79.0,
        sky = {0.13, 0.43, 0.89}, horizon_color = {0.80, 0.92, 1.0},
        shadow = {0.42, 0.45, 0.77}, sunlight = {1.0, 0.87, 0.77},
    },
    city_rain = {
        horizon = 0.66, skyline = 1.0, rain = 0.72, reflections = 1.0,
        speed = 0.5, time_offset = 0.0, seed = 83.0,
        sky = {0.048, 0.04, 0.13}, fog = {0.50, 0.18, 0.43},
        tower = {0.027, 0.028, 0.09}, neon = {0.08, 0.88, 1.0}, signage = {1.0, 0.27, 0.17},
    },
    ribbon_canyon = {
        layers = 9.0, bend = 1.0, angle = -24.0, shadow = 0.65, grain = 0.032,
        speed = 0.32, time_offset = 0.0, seed = 89.0,
        ink = {0.055, 0.045, 0.16}, plum = {0.47, 0.10, 0.36},
        coral = {1.0, 0.3, 0.25}, peach = {1.0, 0.86, 0.62},
    },
    bauhaus_mobile = {
        rows = 3.0, gap = 0.06, swing = 1.0, grain = 0.045,
        speed = 0.42, time_offset = 0.0, seed = 97.0,
        paper = {0.97, 0.91, 0.79}, ink = {0.045, 0.13, 0.19}, rust = {0.92, 0.24, 0.13},
        ochre = {0.98, 0.68, 0.11}, jade = {0.07, 0.54, 0.51},
    },
    star_nursery = {
        scale = 1.0, stars = 0.78, dust = 1.0, glow = 1.0, grain = 0.015,
        speed = 0.12, time_offset = 0.0, seed = 101.0,
        space = {0.012, 0.012, 0.055}, gas = {0.18, 0.44, 1.0},
        ember = {1.0, 0.24, 0.43}, starlight = {1.0, 0.94, 0.78},
    },
    soap_bubbles = {
        size = 1.0, iridescence = 0.85, drift = 0.8, grain = 0.01,
        speed = 0.18, time_offset = 0.0, seed = 103.0,
        deep = {0.025, 0.065, 0.24}, shallow = {0.16, 0.78, 0.78}, light = {1.0, 0.94, 0.99},
    },
    light_tracks = {
        lanes = 24.0, spread = 1.0, bend = 1.0, glow = 1.0, grain = 0.014,
        speed = 0.35, time_offset = 0.0, seed = 107.0,
        background = {0.012, 0.025, 0.055}, cool = {0.05, 0.74, 1.0},
        warm = {1.0, 0.34, 0.07},
    },
    maple_grove = {
        foliage = 1.0, leaves = 0.8, breeze = 0.8, grain = 0.027,
        speed = 0.37, time_offset = 0.0, seed = 109.0,
        sky = {1.0, 0.88, 0.61}, bark = {0.2, 0.08, 0.13}, gold = {1.0, 0.63, 0.07},
        scarlet = {0.84, 0.1, 0.07},
    },
    wheat_field = {
        ears = 1.0, gusts = 0.9, sun_radius = 0.093, grain = 0.022,
        speed = 0.41, time_offset = 0.0, seed = 227.0,
        sky = {0.22, 0.38, 0.67}, haze = {1.0, 0.61, 0.34}, straw = {1.0, 0.78, 0.29},
        earth = {0.35, 0.14, 0.095},
    },
    volcanic_island = {
        lava = 1.0, smoke = 0.9, sparks = 0.9, grain = 0.017,
        speed = 0.41, time_offset = 0.0, seed = 229.0,
        night = {0.065, 0.048, 0.19}, horizon = {0.91, 0.21, 0.32}, basalt = {0.039, 0.027, 0.095},
        molten = {1.0, 0.28, 0.032},
    },
    snow_cabin = {
        snow = 0.9, windows = 1.0, cabin_x = 0.62, grain = 0.017,
        speed = 0.35, time_offset = 0.0, seed = 113.0,
        sky = {0.12, 0.16, 0.42}, ice = {0.84, 0.91, 1.0}, wood = {0.32, 0.12, 0.18},
        fire = {1.0, 0.6, 0.12},
    },
    boreal_night = {
        aurora = 1.0, trees = 1.0, stars = 0.7, grain = 0.012,
        speed = 0.28, time_offset = 0.0, seed = 127.0,
        sky = {0.025, 0.018, 0.13}, pine = {0.003, 0.048, 0.09}, mint = {0.1, 1.0, 0.68},
        violet = {0.44, 0.16, 0.85},
    },
    coral_reef = {
        shafts = 0.9, coral_height = 1.0, fish = 1.0, grain = 0.014,
        speed = 0.32, time_offset = 0.0, seed = 131.0,
        deep = {0.018, 0.083, 0.25}, surface = {0.04, 0.8, 0.82}, coral = {1.0, 0.24, 0.29},
        shoal = {1.0, 0.78, 0.14},
    },
    wildflower_hills = {
        flowers = 1.0, breeze = 0.85, rolling = 1.0, grain = 0.022,
        speed = 0.33, time_offset = 0.0, seed = 149.0,
        sky = {0.23, 0.72, 0.94}, grass = {0.48, 0.74, 0.21}, shadow = {0.037, 0.25, 0.24},
        poppy = {1.0, 0.16, 0.18}, cream = {1.0, 0.98, 0.82},
    },
    ringed_planet = {
        rings = 1.0, radius = 0.28, tilt = -18.0, grain = 0.012,
        speed = 0.18, time_offset = 0.0, seed = 167.0,
        space = {0.023, 0.019, 0.063}, gas = {0.18, 0.39, 0.63}, sand = {1.0, 0.62, 0.33},
        ice = {1.0, 0.91, 0.72},
    },
    jellyfish_bloom = {
        tendrils = 1.0, pulse = 0.85, plankton = 0.7, grain = 0.013,
        speed = 0.55, time_offset = 0.0, seed = 269.0,
        abyss = {0.012, 0.024, 0.13}, water = {0.045, 0.33, 0.46},
        bell = {0.58, 0.39, 1.0}, light = {0.34, 0.98, 0.94},
    },
    spiral_galaxy = {
        arms = 1.0, dust = 0.82, inclination = 47.0, grain = 0.013,
        speed = 0.16, time_offset = 0.0, seed = 283.0,
        void_color = {0.012, 0.01, 0.055}, halo = {0.24, 0.33, 1.0},
        nebula = {1.0, 0.17, 0.4}, core = {1.0, 0.77, 0.46},
    },
    solar_flares = {
        prominences = 1.0, granulation = 0.84, corona = 0.76, grain = 0.009,
        speed = 0.29, time_offset = 0.0, seed = 293.0,
        night = {0.041, 0.012, 0.072}, ember = {0.72, 0.05, 0.021},
        plasma = {1.0, 0.37, 0.045}, gold = {1.0, 0.96, 0.51},
    },
    porcelain_pulse = {
        ridges = 8.0, depth = 0.35, softness = 0.70, center_x = 1.06,
        center_y = 0.36, oval = 0.58, distortion = 0.25, light_angle = -135.0,
        quiet_area = 0.90, grain = 0.004, speed = 0.12, time_offset = 0.0, seed = 37.0,
        ivory = {0.96, 0.935, 0.90}, mist = {0.64, 0.69, 0.73}, rose = {1.0, 0.79, 0.66},
    },
}
for name, defaults in pairs(builtinShaderSpecs) do
    if not builtinFilterNames[name] then M.bg[name] = function(options)
        options = options or {}
        validateBuiltinShaderParams(name, options, true)
        local params = {}
        for key, value in pairs(defaults) do
            params[key] = type(value) == "table" and not reactive.is(value) and {table.unpack(value)} or value
        end
        for key, value in pairs(options) do
            params[key] = type(value) == "table" and not reactive.is(value) and {table.unpack(value)} or value
        end
        return {__layercake_type = "builtin-shader", shader = name, params = params}
    end end
end
local graphicsSpecs = {
    noise = {scale=true, octaves=true, seed=true, ramp=true, speed=true},
    dots = {size=true, spacing=true, softness=true, angle=true, ramp=true},
    rings = {size=true, thickness=true, softness=true, center_x=true, center_y=true, ramp=true},
    hex_grid = {size=true, line_width=true, softness=true, angle=true, ramp=true},
    brick = {width=true, height=true, mortar=true, offset=true, softness=true, ramp=true},
    warped_rings = {scale=true, rings=true, distortion=true, seed=true, ramp=true, speed=true},
    flow_bands = {scale=true, turbulence=true, veins=true, seed=true, ramp=true, speed=true},
    rings = {size=true, thickness=true, softness=true, center_x=true, center_y=true, ramp=true},
    dots = {size=true, spacing=true, softness=true, angle=true, ramp=true},
    plasma = {scale=true, speed=true, seed=true, ramp=true},
    brick = {width=true, height=true, mortar=true, offset=true, softness=true, ramp=true},
    checker = {size=true, angle=true, ramp=true},
    stripes = {size=true, angle=true, softness=true, ramp=true},
    caustics = {scale=true, speed=true, strength=true, seed=true, ramp=true},
    voronoi = {scale=true, jitter=true, seed=true, ramp=true, speed=true},
    gradient = {angle=true, center_x=true, center_y=true, ramp=true},
    checker = {size=true, angle=true, ramp=true},
    stripes = {size=true, angle=true, softness=true, ramp=true},
}
local function graphicsSource(name, options)
    options = options or {}
    assert(type(options) == "table", name .. " expects an options table")
    local result = {__layercake_type = "generated-graphics", generator = name}
    for key, value in pairs(options) do
        assert(graphicsSpecs[name][key], name .. " does not accept option " .. tostring(key))
        assert(type(value) ~= "number" or (value == value and math.abs(value) < math.huge), name .. " option " .. key .. " must be finite")
        result[key:gsub("_", "-")] = value
    end
    if result.scale == nil then result.scale = 4 end
    if result.speed == nil then result.speed = 1 end
    if result.strength == nil then result.strength = 1 end
    result.anim = 0
    result.angle = result.angle or 0
    result.radius = result.radius or .3
    result.octaves = result.octaves or 4
    result.turns = result.turns or 5
    result.segments = result.segments or 6
    result.depth = result.depth or 6
    result.twist = result.twist or 2
    result.seed = result.seed or 42
    return result
end
for name in pairs(graphicsSpecs) do
    M.graphics[name] = function(options) return graphicsSource(name, options) end
end
-- Effect constructors return plain descriptor tables.  The counter is scoped to
-- this Lua state, so generated seeds remain stable for the lifetime of a
-- preview/render session while explicit seeds remain reproducible.
local effectSeed = math.random(0, 2147483647)
local extendedEffectSeed = 0
local effectSpecs = {
    blur = {radius=true}, glow = {color=true, radius=true, strength=true},
    motion_blur = {x=true, y=true, samples=true},
    color = {brightness=true, contrast=true, saturation=true, hue=true},
    displacement = {x=true, y=true, frequency=true, phase=true},
    grain = {amount=true, seed=true}, pixelate = {pixel_size=true},
    glitch = {amount=true, block_size=true, slice_count=true, displacement=true, rgb_split=true, speed=true, seed=true},
    fisheye = {strength=true},
    anaglyph = {eye_separation=true, convergence=true, red=true, cyan=true, ghost_suppression=true},
    vignette = {radius=true, softness=true, roundness=true, color=true, opacity=true},
    sharpen = {amount=true, radius=true}, edge_detect = {amount=true, threshold=true},
    radial_blur = {amount=true, samples=true}, zoom_blur = {amount=true, samples=true},
    ripple = {amount=true, frequency=true, phase=true, center_x=true, center_y=true},
    swirl = {amount=true, radius=true, center_x=true, center_y=true},
    lens_flare = {radius=true, strength=true, center_x=true, center_y=true},
    crt = {curvature=true, scanlines=true, vignette=true},
    invert = {amount=true},
    drop_shadow = {x=true, y=true, radius=true, opacity=true, color=true},
    emboss = {amount=true, angle=true},
    alpha_dilate = {radius=true},
    alpha_erode = {radius=true},
    inner_shadow = {x=true, y=true, radius=true, opacity=true, color=true},
    echo = {amount=true, offset_x=true, offset_y=true, decay=true},
    trail = {amount=true, decay=true, offset_x=true, offset_y=true},
    slit_scan = {amount=true, speed=true, phase=true},
    frame_blend = {amount=true},
    freeze = {frame=true},
    stutter = {interval=true, phase=true},
    time_displace = {amount=true, delay=true},
    clip_rectangle = {left=true, top=true, right=true, bottom=true, feather=true},
    clip_circle = {center_x=true, center_y=true, radius=true, feather=true},
    clip_shape = {path=true, feather=true},
}
local extendedEffectSpecs = {
    color_key={key_color=true,similarity=true,smoothness=true,spill_suppression=true},
    duotone={shadow_color=true,highlight_color=true,amount=true},
    exposure={stops=true},
    levels={input_black=true,input_white=true,gamma=true,output_black=true,output_white=true},
    lut={content=true,amount=true},
    shadows_highlights={shadows=true,highlights=true},
    tint={color=true,amount=true},
    white_balance={temperature=true,tint=true},
    vibrance={amount=true}, thermal_vision={amount=true},
    region_blur={x=true,y=true,width=true,height=true,radius=true,feather=true,roundness=true},
    linear_progressive_blur={radius=true,start=true,["end"]=true,angle=true},
    radial_progressive_blur={radius=true,center_x=true,center_y=true,
                             inner_radius=true,outer_radius=true},
    outline={radius=true,color=true,opacity=true},
    light_trail={radius=true,angle=true,strength=true,threshold=true,
                 direction=true,distance=true,intensity=true,decay=true,
                 samples=true,color=true},
    halftone={size=true,color=true,amount=true},
    paper={amount=true,seed=true},
    roughen_edges={amount=true,radius=true,border=true,scale=true,seed=true},
    pixel_dissolve={progress=true,size=true,seed=true}, speckle={amount=true,seed=true},
    shine={progress=true,width=true,amount=true},
    shrinkwrap={amount=true,displacement=true,highlight_intensity=true,
                wrinkle_density=true,edge_tension=true,phase=true,seed=true},
    linear_progressive_pixelate={pixel_size=true,start=true,["end"]=true,angle=true},
    radial_progressive_pixelate={pixel_size=true,center_x=true,center_y=true,
                                 inner_radius=true,outer_radius=true},
    liquid_contours={scale=true,color=true,background=true,amount=true},
    gridlines={scale=true,width=true,color=true,amount=true},
    light_leak={center_x=true,center_y=true,falloff=true,color=true,
                second_color=true,amount=true},
    starburst={center_x=true,center_y=true,rays=true,rotation=true,
               color=true,glow=true,amount=true},
    starburst_stripes={center_x=true,center_y=true,rays=true,rotation=true,
                       color=true,second_color=true,glow=true,
                       glow_color=true,glow_radius=true,amount=true},
    starburst_glow={center_x=true,center_y=true,rays=true,rotation=true,
                    color=true,second_color=true,core_color=true,halo_color=true,
                    length=true,length_variation=true,ray_width=true,
                    width_variation=true,angle_jitter=true,intensity=true,
                    intensity_variation=true,end_fade=true,core_radius=true,
                    core_intensity=true,halo_radius=true,halo_intensity=true,
                    amount=true,seed=true,blend=true,ray_settings=true},
    tv_signal_off={seed=true,amount=true},
    film_burn={seed=true,amount=true,progress=true,time=true,width=true,
               distortion=true,color=true,core_color=true,origin=true,canvas=true},
}
for name,spec in pairs(extendedEffectSpecs) do effectSpecs[name]=spec end
local opticsDefaults = {
    lens_flare={radius=16,strength=.5,center_x=.5,center_y=.5},
    radial_blur={amount=.08,samples=16}, zoom_blur={amount=.08,samples=16},
    ripple={amount=.02,frequency=24,phase=0,center_x=.5,center_y=.5},
    swirl={amount=.5,radius=.5,center_x=.5,center_y=.5},
}
local function effectConstructor(name, options)
    options = options or {}
    assert(type(options) == "table", name .. " expects an options table")
    local spec = assert(effectSpecs[name], "unknown effect " .. name)
    local result = {type = name:gsub("_", "-")}
    if name == "clip_shape" then
        assert(type(options.path) == "table" and #options.path >= 3, "clip_shape path requires at least 3 points")
        for i, point in ipairs(options.path) do
            assert(type(point) == "table" and #point == 2 and type(point[1]) == "number" and type(point[2]) == "number", "clip_shape path points must be {x, y}")
            assert(point[1] >= 0 and point[2] >= 0, "clip_shape coordinates must be non-negative")
        end
    end
    if opticsDefaults[name] then
        for key,value in pairs(opticsDefaults[name]) do result[key:gsub("_","-")]=value end
        for key,value in pairs(options) do
            assert(type(value)=="number", name .. " option " .. key .. " must be numeric")
            if key=="samples" then assert(value>=2 and value<=32 and value==math.floor(value), "samples must be an integer from 2 to 32") end
            if key=="radius" then assert(value>0 and value<=256, "radius must be in (0,256]") end
            if key=="zoom" then assert(value>0 and value<=16, "zoom must be in (0,16]") end
        end
    end
    for key, value in pairs(options) do
        assert(spec[key] or key == "disabled", name .. " does not accept option " .. tostring(key))
        if key == "disabled" then
            assert(type(value) == "boolean", name .. " disabled must be boolean")
        elseif extendedEffectSpecs[name] then
            local stringOption = key == "content" or key == "color" or
                key == "key_color" or key == "shadow_color" or
                key == "highlight_color" or key == "background" or
                key == "second_color" or key == "core_color" or
                key == "halo_color" or key == "glow_color" or
                key == "origin" or key == "blend"
            local booleanOption = key == "canvas"
            local tableOption = name == "starburst_glow" and key == "ray_settings"
            assert(type(value) == (stringOption and "string" or
                                   booleanOption and "boolean" or
                                   tableOption and "table" or "number"),
                   name .. " option " .. key .. " has the wrong type")
        end
        if type(value) == "number" then
            assert(value == value and math.abs(value) < math.huge, name .. " option " .. key .. " must be finite")
            if key == "amount" or key == "opacity" or key == "softness" or key == "strength" or key == "glow" then
                assert(value >= 0 and value <= 1, name .. " option " .. key .. " must be between 0 and 1")
            end
        end
        if name == "film_burn" and key == "origin" then
            assert(value == "left" or value == "right" or
                   value == "top" or value == "bottom",
                   "film_burn origin must be left, right, top, or bottom")
        end
        if (name == "starburst" or name == "starburst_stripes" or name == "starburst_glow") and key == "rays" then
            assert(value == math.floor(value) and value >= 2 and value <= 128,
                   name .. " rays must be an integer from 2 to 128")
        end
        if name == "starburst_stripes" and key == "glow_radius" then
            assert(value >= .001 and value <= 2,
                   "starburst_stripes glow_radius must be between .001 and 2")
        end
        if name == "starburst_glow" then
            local bounds = {
                length={.01,2}, length_variation={0,1}, ray_width={.1,20},
                width_variation={0,1}, angle_jitter={0,.4},
                intensity={0,4}, intensity_variation={0,1}, end_fade={0,1},
                core_radius={.001,2}, core_intensity={0,4},
                halo_radius={.001,2}, halo_intensity={0,4},
            }
            if bounds[key] then
                assert(value >= bounds[key][1] and value <= bounds[key][2],
                       name .. " option " .. key .. " is out of range")
            end
            if key == "blend" then
                assert(value == "screen" or value == "add" or value == "normal",
                       "starburst_glow blend must be screen, add, or normal")
            end
            if key == "ray_settings" then
                assert(#value <= (options.rays or 32),
                       "ray_settings cannot exceed the ray count")
                local normalized = {}
                for index, ray in ipairs(value) do
                    assert(type(ray) == "table", "ray_settings entries must be tables")
                    normalized[index] = {}
                    for property, setting in pairs(ray) do
                        assert(property == "length" or property == "intensity" or
                               property == "width" or property == "angle_offset" or
                               property == "color",
                               "unknown ray_settings property " .. tostring(property))
                        if property == "color" then
                            assert(type(setting) == "string", "ray color must be a string")
                        else
                            assert(type(setting) == "number" and setting == setting and
                                   math.abs(setting) < math.huge,
                                   "ray setting must be finite and numeric")
                            local rayBounds = {
                                length={.01,2}, intensity={0,4}, width={.1,20},
                                angle_offset={-360,360},
                            }
                            assert(setting >= rayBounds[property][1] and
                                   setting <= rayBounds[property][2],
                                   "ray setting " .. property .. " is out of range")
                        end
                        normalized[index][property:gsub("_","-")] = setting
                    end
                end
                value = normalized
            end
        end
        local canonical = key:gsub("_", "-")
        result[canonical] = value
    end
    if name == "clip_rectangle" then
        result.left = math.max(0, result.left or 0); result.top = math.max(0, result.top or 0)
        result.right = result.right == nil and 1 or result.right
        result.bottom = result.bottom == nil and 1 or result.bottom
        result.right = math.max(0, result.right); result.bottom = math.max(0, result.bottom)
        result.feather = math.max(0, result.feather or 0)
    elseif name == "clip_circle" then
        result.center_x = result.center_x == nil and .5 or result.center_x
        result.center_y = result.center_y == nil and .5 or result.center_y
        result.radius = result.radius == nil and .5 or result.radius
        result.radius = math.max(0, result.radius); result.feather = math.max(0, result.feather or 0)
    elseif name == "clip_shape" then result.feather = math.max(0, result.feather or 0) end
    if spec.seed and result.seed == nil then
        if extendedEffectSpecs[name] then
            extendedEffectSeed = extendedEffectSeed + 1
            result.seed = extendedEffectSeed
        else
            effectSeed = (effectSeed + 1) % 2147483648
            result.seed = effectSeed
        end
    elseif result.seed ~= nil then
        assert(type(result.seed) == "number" and result.seed == math.floor(result.seed), name .. " seed must be an integer")
    end
    if name == "lut" then
        assert(type(options.content) == "string" and
               options.content:find("LUT_3D_SIZE", 1, true),
               "lut requires .cube content with LUT_3D_SIZE")
    end
    return result
end
M.fx = {}
for name in pairs(effectSpecs) do
    M.fx[name] = function(options) return effectConstructor(name, options) end
end
for name in pairs(builtinFilterNames) do
    M.fx[name] = function(options)
        options = normalizeBuiltinShaderParams(name, options or {})
        validateBuiltinShaderParams(name, options, true)
        local params = {}
        for key, value in pairs(builtinShaderSpecs[name]) do
            params[key] = type(value) == "table" and {table.unpack(value)} or value
        end
        for key, value in pairs(options) do params[key] = value end
        return {type = name:gsub("_", "-"), params = params}
    end
end
-- Update one native filter while preserving the array order and its other parameters.
function Node:set_effect_params(index, params)
    assert(type(index) == "number" and index % 1 == 0, "effect index must be an integer")
    assert(type(params) == "table", "set_effect_params expects a parameters table")
    local authored = bindings[self] and bindings[self].effects or self.props.effects
    local effect = authored and authored[index]
    assert(effect and builtinFilterNames[effect.type:gsub("-", "_")],
           "set_effect_params requires a native filter at the given index")
    local effects, merged = {}, {}
    for i, prior in ipairs(authored) do effects[i] = prior end
    for key, value in pairs(effect.params) do merged[key] = value end
    for key, value in pairs(params) do merged[key] = value end
    effects[index] = reactive.with_context(bindingContext(self), function()
        return M.fx[effect.type:gsub("-", "_")](merged)
    end)
    return self:set {effects = effects}
end
local presetBases = setmetatable({}, {__mode = "k"})
-- Capture authored values once so repeated and reverse seeks never accumulate offsets.
for _, kind in ipairs {"entrance", "exit"} do
    Node[kind] = function(self, time, options)
        local base = presetBases[self]
        if not base then
            base = {}
            for key, fallback in pairs {x=0,y=0,scale=1,opacity=1,blur=0} do
                base[key] = self.props[key] == nil and fallback or self.props[key]
            end
            presetBases[self] = base
        end
        local settings = {}
        for key, value in pairs(base) do settings[key] = value end
        for key, value in pairs(options or {}) do settings[key] = value end
        return self:set(M.animation[kind](time, settings))
    end
end
local autoLayouts = setmetatable({}, {__mode = "k"})
local textMeasurements = setmetatable({}, {__mode = "k"})
local function copyTable(source)
    local result = {}
    for key, value in pairs(source) do result[key] = value end
    return result
end
-- Explicit layout remains a one-shot pass. Automatic layout is resolved on a
-- render snapshot so computed dimensions never replace authored dimensions.
function Node:layout(kind, options)
    local calculate = assert(M.layout[kind], "unknown layout kind")
    options = options or {}
    assert(type(options) == "table", "layout options must be a table")
    assert(options.auto == nil or type(options.auto) == "boolean", "layout auto must be boolean")
    if options.auto then
        assert(kind == "stack" or kind == "grid" or kind == "align" or kind == "distribute",
               "automatic layout supports stack, grid, align or distribute")
        assert(self.type == "Group" or self.type == "Rectangle" or self.type == "Clip" or self.type == "Scene",
               "automatic layout requires a group, rectangle, clip or scene")
        local settings = copyTable(options)
        settings.auto = nil
        -- Validate before installing the layout; children and bounds are resolved later.
        local validation = copyTable(settings)
        validation.width = validation.width or self.props.width
        validation.height = validation.height or self.props.height
        if kind == "distribute" and settings.direction == "row" and validation.width == nil then
            validation.width = 2 * (settings.padding or 0)
        end
        calculate({}, validation)
        autoLayouts[self] = {kind=kind, options=settings}
        owners[self].autoLayout = true
        return self
    end
    autoLayouts[self] = nil
    local sizes = {}
    for i, child in ipairs(self.children) do sizes[i] = child.props end
    local boxes, bounds = calculate(sizes, options)
    for i, box in ipairs(boxes) do self.children[i]:set(box) end
    return self, bounds
end

local function layoutDimension(value, name)
    if value == nil then return nil end
    assert(type(value) == "number" and value >= 0 and value < math.huge,
           "automatic layout " .. name .. " must be finite and non-negative")
    return value
end

local function measuredText(node, props, width)
    assert(width > 0 or props.text == nil or props.text == "",
           "automatic text layout requires positive available width")
    local settings = {width=math.max(width, .000001)}
    for key, fallback in pairs {
        font_size=72, font_family="Sans Serif", font_weight=400, font_style="normal",
        font_ligatures=false, letter_spacing=0, line_height=0, wrap="word",
    } do
        local value = props[key:gsub("_", "-")]
        settings[key] = value == nil and fallback or value
    end
    local size = layoutDimension(settings.font_size, "font size")
    settings.font_size = math.max(1, math.floor(size + .5))
    local weight = layoutDimension(settings.font_weight, "font weight")
    settings.font_weight = math.max(1, math.min(1000, math.floor(weight + .5)))
    local text = props.text or ""
    local cache = textMeasurements[node]
    local matches = cache and cache.text == text
    if matches then
        for key, value in pairs(settings) do
            if cache.settings[key] ~= value then matches = false; break end
        end
    end
    if not matches then
        cache = {text=text, settings=settings, metrics=M.text.measure_text(text, settings)}
        textMeasurements[node] = cache
    end
    local metrics = cache.metrics
    local lines = metrics.lines
    local limit = props["max-lines"]
    if limit ~= nil then
        layoutDimension(limit, "max_lines")
        assert(limit % 1 == 0, "automatic layout max_lines must be an integer")
        if limit > 0 and limit < #lines then
            local limited = {}
            for i = 1, limit do limited[i] = lines[i] end
            lines = limited
        end
    end
    -- Render exactly the measured line breaks with the same font and spacing.
    props.text, props.wrap = table.concat(lines, "\n"), "none"
    props["line-height"] = metrics.line_height
    return #lines * metrics.line_height
end

local function automaticLayout(node, availableWidth, participant, depth, forcedWidth, forcedHeight)
    depth = depth or 0
    assert(depth < 64, "automatic layout exceeds 64 levels")
    local result = {type=node.type, props=copyTable(node.props), children={},
                    _layercake_hidden=node._layercake_hidden}
    local props, config = result.props, autoLayouts[node]
    if forcedWidth ~= nil then props.width = forcedWidth end
    if forcedHeight ~= nil then props.height = forcedHeight end
    if config then
        local options = copyTable(config.options)
        local width = forcedWidth or layoutDimension(options.width or props.width, "width") or availableWidth
        local height = forcedHeight or layoutDimension(options.height or props.height, "height")
        local padding, gap = options.padding or 0, options.gap or 0
        local contentWidth = width - 2 * padding
        assert(contentWidth >= 0, "automatic layout width must contain its padding")
        local childWidth = contentWidth
        if config.kind == "grid" then
            local columns = options.columns or 1
            childWidth = (contentWidth - (columns-1)*(options.gap_x or gap)) / columns
            assert(childWidth >= 0, "automatic layout grid gaps exceed available width")
        elseif config.kind ~= "align" and options.direction == "row" then
            local occupied, flexible = math.max(0, #node.children-1)*gap, 0
            for _, child in ipairs(node.children) do
                local childConfig = autoLayouts[child]
                local explicit = layoutDimension(childConfig and childConfig.options.width or child.props.width, "child width")
                if explicit ~= nil then occupied = occupied + explicit
                elseif child.type == "Text" or childConfig then flexible = flexible + 1 end
            end
            childWidth = flexible > 0 and math.max(0, contentWidth-occupied)/flexible or contentWidth
        end
        local sizes = {}
        local stretchWidth = (config.kind == "grid" or config.kind == "align") and options.align_x == "stretch"
            or (config.kind == "stack" or config.kind == "distribute") and options.direction ~= "row" and options.align == "stretch"
        for i, child in ipairs(node.children) do
            result.children[i] = automaticLayout(child, childWidth, true, depth+1, stretchWidth and childWidth or nil)
            sizes[i] = result.children[i].props
        end
        options.width, options.height = width, height
        local boxes, bounds = M.layout[config.kind](sizes, options)
        props.width, props.height = bounds.width, bounds.height
        for i, box in ipairs(boxes) do
            local childProps = result.children[i].props
            if box.width ~= (childProps.width or 0) or box.height ~= (childProps.height or 0) then
                result.children[i] = automaticLayout(node.children[i], childWidth, true, depth+1, box.width, box.height)
                childProps = result.children[i].props
            end
            -- Authored x/y are visual offsets, independent of flow geometry.
            childProps.x = box.x + (childProps.x or 0)
            childProps.y = box.y + (childProps.y or 0)
            childProps.width, childProps.height = box.width, box.height
        end
    else
        local width = props.width
        if participant then
            width = layoutDimension(width, "child width")
            local height = layoutDimension(props.height, "child height")
            if node.type == "Text" then
                width = width or availableWidth
                local measuredHeight = measuredText(node, props, width)
                props.width, props.height = width, height or measuredHeight
            end
        end
        for i, child in ipairs(node.children) do
            result.children[i] = automaticLayout(child, type(width)=="number" and width or availableWidth, false, depth+1)
        end
    end
    return result
end
local sequences = setmetatable({}, {__mode = "k"})
local elementCues = setmetatable({}, {__mode = "k"})
local particleSystems = setmetatable({}, {__mode = "k"})
local videos = setmetatable({}, {__mode = "k"})
local animatedAssets = setmetatable({}, {__mode = "k"})
local videoInfoCache = setmetatable({}, {__mode = "k"})
local captionSystems = setmetatable({}, {__mode = "k"})

function Node:captions(cues, attributes)
    local owner = assert(owners[self], "captions require a composition scene")
    attributes = attributes or {}
    local visual = {text=""}
    local captionOptions = {highlight_color=true,active_word_scale=true,word_animation=true,
        rise_distance=true,rise_duration=true,unspoken_opacity=true}
    for key, value in pairs(attributes) do
        if not captionOptions[key] then visual[key]=value end
    end
    local node = self:rich_text(visual)
    captionSystems[owner][#captionSystems[owner]+1] = {
        node=node, track=M.captions.track(cues, attributes), scope=scopes[self]}
    return node
end

-- Video timing is fixed at setup; ordinary visual properties remain animatable.
function Node:video(options)
    local owner = assert(owners[self], "video requires a composition scene")
    assert(owner.videoSetup, "create video nodes in setup, not frame callbacks")
    assert(type(options.src) == "string", "video requires src")
    local resolved = {}
    for key, value in pairs(options) do resolved[key] = value end
    resolved.src = resolveAsset(options.src)
    options = resolved
    local info = videoInfoCache[owner][options.src] or M._video_info(options.src)
    assert(type(info) == "table", info)
    videoInfoCache[owner][options.src] = info
    local attributes = {width=info.width, height=info.height}
    local timing = {from=true,duration=true,trim_before=true,trim_after=true,
                    playback_rate=true,loop=true,volume=true,muted=true,fade_in=true,fade_out=true}
    for key, value in pairs(options) do
        if not timing[key] and key ~= "_edit_hold" then attributes[key] = value end
    end
    local node = addChild(self, "Video", attributes)
    videos[owner][#videos[owner]+1] = {node=node, options=options, info=info,
                                      scope=scopes[self], edit_hold=options._edit_hold}
    return node
end

-- Imported animation files share native timing and the regular image/effects path.
for method, format in pairs {lottie="lottie", animated_image="image"} do
    Node[method] = function(self, options)
        local owner = assert(owners[self], "animated assets require a composition scene")
        assert(owner.videoSetup, "create animated assets during setup")
        assert(type(options.src) == "string", "animated assets require src")
        local resolved = {}
        for key, value in pairs(options) do resolved[key] = value end
        resolved.src = resolveAsset(options.src)
        options = resolved
        local info = M._animation_info(options.src, format)
        assert(type(info) == "table", info)
        local attributes = {width=info.width, height=info.height, animated_format=format}
        local timing = {from=true,duration=true,trim_before=true,trim_after=true,playback_rate=true,loop=true}
        for key, value in pairs(options) do
            if not timing[key] then attributes[key]=value end
        end
        local node = self:image(attributes)
        animatedAssets[owner][#animatedAssets[owner]+1] = {node=node,options=options,info=info,scope=scopes[self]}
        return node
    end
end

-- Native evaluation updates a fixed pool in one call, using sequence-local time.
-- Emitter options describe the effect; group attributes are supplied separately.
function Node:particle_emitter(options, attributes)
    local owner = assert(owners[self], "particles require a composition scene")
    local emitter = M.particles.particle_emitter(options or {})
    local node, pool = self:group(attributes or {}), {}
    for i = 1, emitter:capacity() do
        local particle = node:group {opacity = 0}
        particle:ellipse {width = emitter:size(), height = emitter:size()}
        pool[i] = particle
    end
    local systems = particleSystems[owner]
    systems[#systems+1] = {emitter=emitter, pool=pool, scope=scopes[self]}
    return node
end

-- Sequence times are seconds relative to the enclosing sequence.
function Node:sequence(options)
    local start, duration = options.start or 0, options.duration
    assert(type(start) == "number" and start == start and math.abs(start) < math.huge,
           "sequence start must be finite")
    assert(type(duration) == "number" and duration >= 0 and duration < math.huge,
           "sequence duration must be finite and non-negative")
    local owner = assert(owners[self], "sequence requires a composition scene")
    local attributes = {}
    for key, value in pairs(options) do
        if key ~= "start" and key ~= "duration" and key ~= "time_origin" and
           key ~= "hold_start" and key ~= "hold_end" and key ~= "setup" then attributes[key] = value end
    end
    local node = self:group(attributes)
    local parent = scopes[self]
    local state = {node=node, start=start, duration=duration, parent=parent,
                   time_origin=options.time_origin or start,
                   hold_start=options.hold_start,hold_end=options.hold_end,
                   callbacks={}, cues={}}
    sequences[node], scopes[node] = state, state
    local origin, scope = 0, state
    while scope do origin=origin+scope.time_origin; scope=scope.parent end
    sceneSfx[node] = M._sfx._scene(owner, origin)
    owner[#owner+1] = state
    node:show(false)
    if options.setup then node:setup(options.setup) end
    return node
end

function Node:setup(callback)
    assert(sequences[self], "scoped setup requires a sequence")
    assert(owners[self].videoSetup, "sequence setup must run during composition setup")
    assert(type(callback)=="function", "sequence setup requires a function")
    local update=reactive.with_context(bindingContext(self), function() return callback(self) end)
    assert(update==nil or type(update)=="function", "sequence setup must return a callback or nil")
    if update then self:on_frame(update) end
    return self
end

function Node:on_frame(callback)
    local state = assert(sequences[self], "on_frame requires a sequence")
    assert(type(callback) == "function", "on_frame requires a function")
    state.callbacks[#state.callbacks+1] = callback
    return self
end

local function finiteTime(value, label)
    assert(type(value) == "number" and value == value and math.abs(value) < math.huge,
           label .. " must be finite")
    return value
end

-- Named sequence cues also supply the local times used by property tracks.
function Node:cue(options,...)
    assert(select("#",...)==0, "cue expects a single name or options table")
    if type(options)=="string" then
        local cue=elementCues[self] and elementCues[self][options]
        assert(cue, "unknown element cue: "..options.."; declare the element animation first")
        return cue
    end
    local owner=assert(owners[self], "cue requires a composition scene")
    reactive.setup_only(owner,"cue")
    local scope=scopes[self] or owner
    assert(self.type=="Scene" or sequences[self], "shared cues require a scene or sequence")
    assert(type(options)=="table", "cue expects an options table")
    for key in pairs(options) do
        assert(key=="at" or key=="name", "unknown cue option: "..tostring(key))
    end
    assert(options.at~=nil, "cue requires at")
    local cue=reactive.cue(owner,scope,reactive.copy(options.at))
    local context=bindingContext(self)
    local at=reactive.cue_time(cue,context)
    assert(at>=0 and (not context.duration or at<=context.duration), "cue time must be inside its scene")
    local name=options.name
    if name~=nil then
        assert(type(name)=="string" and name~="", "cue name must be a non-empty string")
        local state=sequences[self]
        if state then
            assert(state.cues[name]==nil, "duplicate cue: "..name)
            state.cues[name]=at
        end
        owner.markers[#owner.markers+1]={name=name,cue=cue}
    end
    return cue
end

local function keyTime(state, at)
    if reactive.is_cue(at) then
        return reactive.cue_time(at,bindingContext(state.node))
    end
    if type(at)=="table" and at.seconds~=nil then return finiteTime(at.seconds,"keyframe time") end
    if type(at) == "number" then return finiteTime(at, "keyframe time") end
    local name, offset
    if type(at) == "string" then name, offset = at, 0
    elseif type(at) == "table" then name, offset = at.cue, at.offset or 0
    else error("keyframe at must be a time or cue", 3) end
    assert(type(name) == "string", "keyframe cue must be a name")
    assert(state.cues[name] ~= nil, "unknown cue: " .. name)
    return state.cues[name] + finiteTime(offset, "cue offset")
end

-- Tracks use sequence-local time, so reverse and repeated seeks agree.
-- Numeric keys interpolate; string and boolean keys hold until the next key.
-- A sample function handles values that cannot be represented by keyframes.
function Node:animate(target, tracks)
    target = unwrapChild(target)
    local state = assert(sequences[self], "animate requires a sequence")
    assert(type(target) == "table" and owners[target] == owners[self],
           "animate target must belong to the same composition")
    assert(type(tracks) == "table", "animate tracks must be a table")
    local compiled = {}
    for property, keys in pairs(tracks) do
        assert(type(property) == "string" and type(keys) == "table",
               "animate properties require a track table")
        if keys.sample then
            assert(type(keys.sample) == "function" and #keys == 0,
                   "animate sample must be a function without keyframes")
            compiled[property] = keys
        else
            assert(#keys > 0, "animate properties require a non-empty keyframe array")
            local track, valueType = {}, nil
            for i, key in ipairs(keys) do
                assert(type(key) == "table", "animate keyframe must be a table")
                local at = keyTime(state, key.at)
                local kind = type(key.value)
                assert((kind == "number" and key.value == key.value and math.abs(key.value) < math.huge)
                       or kind == "string" or kind == "boolean",
                       "animate keyframe values must be finite numbers, strings or booleans")
                assert(i == 1 or at > track[i-1].at, "animate keyframe times must increase")
                assert(valueType == nil or valueType == kind, "animate keyframe types must match")
                valueType = kind
                local easing = key.easing or "linear"
                if easing == "hold" then easing = function() return 0 end
                elseif type(easing) == "string" then easing = M.animation.easing[easing] end
                assert(type(easing) == "function", "unknown animate easing")
                track[i] = {at=at, value=key.value, easing=easing}
            end
            compiled[property] = track
        end
    end
    self:on_frame(function(ctx)
        local values = {}
        for property, track in pairs(compiled) do
            local sample
            if track.sample then
                sample = track.sample(ctx.time, ctx)
                assert(sample ~= nil and (type(sample) ~= "number" or
                       (sample == sample and math.abs(sample) < math.huge)),
                       "animate sample must return a finite value")
            else
                sample = track[1].value
                for i = 2, #track do
                    local nextKey, previous = track[i], track[i-1]
                    if ctx.time < nextKey.at then
                        if ctx.time >= previous.at and type(sample) == "number" then
                            local progress = (ctx.time - previous.at) / (nextKey.at - previous.at)
                            local amount = nextKey.easing(progress)
                            sample = previous.value + (nextKey.value - previous.value) * amount
                        end
                        break
                    end
                    sample = nextKey.value
                end
            end
            if property == "visible" then
                assert(type(sample) == "boolean", "animate visible values must be booleans")
                target:show(sample)
            else values[property] = sample end
        end
        if next(values) then target:set(values) end
    end)
    return target
end

local transitionPlans = setmetatable({}, {__mode = "k"})
local restingDefaults = {
    x=0, y=0, rotation=0, skew_x=0, skew_y=0, blur=0,
    opacity=1, scale=1, scale_x=1, scale_y=1,
}

local function transitionSample(plan, time)
    local segments = plan.segments
    local value = segments[1].from
    for _, segment in ipairs(segments) do
        if time < segment.at then break end
        if time < segment.finish then
            local progress = (time - segment.at) / segment.duration
            return segment.from + (segment.to - segment.from) * segment.easing(progress)
        end
        value = segment.to
    end
    return value
end

local function declareTransition(stage, target, options, kind)
    local state = assert(sequences[stage], "declarative " .. kind .. " requires a sequence")
    assert(type(target) == "table" and owners[target] == owners[stage],
           kind .. " target must belong to the same composition")
    assert(type(options) == "table", kind .. " requires options")
    local from, to = options.from or {}, options.to or {}
    assert(type(from) == "table" and type(to) == "table", kind .. " endpoints must be tables")
    assert(next(kind == "enter" and from or to) ~= nil,
           kind .. " requires " .. (kind == "enter" and "from" or "to") .. " properties")
    local duration = finiteTime(type(options.duration)=="table" and options.duration.seconds or options.duration or .65, kind .. " duration")
    assert(duration > 0, kind .. " duration must be positive")
    local index = options.index or 1
    local stagger = finiteTime(options.stagger or 0, kind .. " stagger")
    assert(type(index) == "number" and index >= 1 and index % 1 == 0,
           kind .. " index must be a positive integer")
    assert(stagger >= 0, kind .. " stagger must be non-negative")
    local at = finiteTime(keyTime(state, options.cue or options.at) + (index - 1) * stagger, kind .. " start")
    local finish = finiteTime(at + duration, kind .. " end")
    local easing = options.easing or (kind == "enter" and "out_cubic" or "in_cubic")
    if type(easing) == "string" then easing = M.animation.easing[easing] end
    assert(type(easing) == "function", "unknown " .. kind .. " easing")

    local properties = {}
    for property in pairs(from) do properties[property] = true end
    for property in pairs(to) do properties[property] = true end
    local existing = transitionPlans[stage]
    local plans = existing and existing[target] or nil
    local additions = {}
    for property in pairs(properties) do
        assert(type(property) == "string" and property ~= "visible",
               kind .. " property names must be numeric node properties")
        local authored = target.props[property:gsub("_", "-")]
        if authored == nil then authored = restingDefaults[property] end
        local start = from[property] == nil and authored or from[property]
        local stop = to[property] == nil and authored or to[property]
        assert(type(start) == "number" and start == start and math.abs(start) < math.huge and
               type(stop) == "number" and stop == stop and math.abs(stop) < math.huge,
               kind .. " property " .. property .. " needs finite numeric endpoints")
        local segments = {}
        if plans and plans[property] then
            for i, segment in ipairs(plans[property].segments) do segments[i] = segment end
        end
        segments[#segments+1] = {at=at, finish=finish, duration=duration,
                                 from=start, to=stop, easing=easing}
        table.sort(segments, function(a, b) return a.at < b.at end)
        for i = 2, #segments do
            assert(segments[i].at >= segments[i-1].finish,
                   kind .. " overlaps another transition on " .. property)
        end
        additions[property] = segments
    end

    if not existing then existing = {}; transitionPlans[stage] = existing end
    if not plans then plans = {}; existing[target] = plans end
    local tracks = {}
    for property, segments in pairs(additions) do
        local plan = plans[property]
        if plan then plan.segments = segments
        else
            plan = {segments=segments}
            plans[property] = plan
            tracks[property] = {sample=function(time) return transitionSample(plan, time) end}
        end
    end
    if next(tracks) then stage:animate(target, tracks) end
    return target
end

function M._install_motion_styles()
require("layercake.motion")(M,Node,reactive,{
    asset=resolveAsset,
    automatic_layout=function(node) return autoLayouts[node]~=nil end,
    context=bindingContext,
    sample_epoch=function(node) return owners[node].context end,
    owner=function(node) return owners[node] end,
    scope=function(node) return scopes[node] or owners[node] end,
    authored=function(node,key)
        local value=bindings[node] and bindings[node][key]
        if value==nil then value=node.props[key] end
        return value
    end,
    cues=function(node)
        elementCues[node]=elementCues[node] or {}
        return elementCues[node]
    end,
})
M._install_motion_styles=nil
end

function Node:enter(target, options)
    return declareTransition(self, unwrapChild(target), options, "enter")
end

local frameExit = Node.exit
function Node:exit(targetOrTime, options)
    if type(targetOrTime) == "table" then
        return declareTransition(self, unwrapChild(targetOrTime), options, "exit")
    end
    return frameExit(self, targetOrTime, options)
end

-- Build an ordered chain once. Each action declares tracks using its resolved
-- interval; frame evaluation remains a pure sample of scene time.
function Node:chain(steps, options)
    local state = assert(sequences[self], "chain requires a sequence")
    assert(type(steps) == "table" and #steps > 0, "chain requires a non-empty steps array")
    options = options or {}
    assert(type(options) == "table", "chain options must be a table")
    local start = keyTime(state, options.at or 0)
    assert(start >= 0 and start <= state.duration, "chain start must be inside its sequence")
    local definitions, actions, names, cursor = {}, {}, {}, start
    for i, step in ipairs(steps) do
        assert(type(step) == "table", "chain step " .. i .. " must be a table")
        local name, duration, delay = step.name, step.duration, step.delay
        if delay == nil then delay = 0 end
        assert(type(name) == "string" and name ~= "", "chain step " .. i .. " needs a name")
        assert(not names[name] and state.cues[name] == nil, "duplicate chain cue: " .. name)
        assert(type(duration) == "number" and duration == duration and
               duration >= 0 and duration < math.huge,
               "chain step " .. name .. " needs a finite non-negative duration")
        assert(type(delay) == "number" and delay == delay and math.abs(delay) < math.huge,
               "chain step " .. name .. " needs a finite delay")
        assert(step.action == nil or type(step.action) == "function",
               "chain step " .. name .. " action must be a function")
        local stepStart = finiteTime(cursor + delay, "chain step " .. name .. " start")
        local stepFinish = finiteTime(stepStart + duration, "chain step " .. name .. " finish")
        assert(stepStart >= 0 and stepFinish <= state.duration,
               "chain step " .. name .. " exceeds its sequence")
        cursor = stepFinish
        names[name] = true
        definitions[i] = {name=name, start=stepStart, duration=duration}
        actions[i] = step.action
    end
    local timing = M.animation.timeline(definitions, {start=definitions[1].start})
    for _, step in ipairs(definitions) do
        self:cue {name=step.name, at=M.seconds(timing:cue(step.name).start)}
    end
    for i, step in ipairs(definitions) do
        if actions[i] then actions[i](timing:cue(step.name)) end
    end
    return timing
end

-- Keep authoring/cache state outside the serialized native scene tree.
local codeStates = setmetatable({}, {__mode = "k"})
local codeDefaults = {
    code = "", language = "lua", theme = "dark", tab_size = 2,
    width = 800, height = 450, font_size = 20, font_family = "JetBrains Mono",
    font_weight = 450, line_height = 30, padding_x = 16, padding_y = 16,
    background_opacity = 1, radius = 12,
}
local Code = {}
Code.__index = function(self, key)
    if key == "lines" then return codeStates[self].rows end
    return Code[key] or Node[key]
end

function Code:set(attributes)
    local state = codeStates[self]
    local options, rootAttributes = {}, {}
    for key, default in pairs(codeDefaults) do
        options[key] = state.options[key] == nil and default or state.options[key]
    end
    local layoutChanged = state.highlight == nil
    for key, value in pairs(attributes) do
        local option = key:gsub("-", "_")
        if codeDefaults[option] ~= nil then
            if options[option] ~= value then layoutChanged = true end
            options[option] = value
        else
            rootAttributes[key] = value
        end
    end
    for _, key in ipairs({"width", "height", "font_size", "line_height", "padding_x", "padding_y", "radius"}) do
        local value = options[key]
        assert(type(value) == "number" and value == value and value < math.huge and value >= 0,
               key .. " must be a finite non-negative number")
    end
    assert(options.font_size > 0 and options.line_height > 0, "Font size and line height must be positive")
    assert(type(options.font_family) == "string", "font_family must be a string")
    assert(type(options.font_weight) == "number" and options.font_weight >= 1 and options.font_weight <= 1000,
           "font_weight must be between 1 and 1000")
    assert(type(options.background_opacity) == "number" and options.background_opacity >= 0 and options.background_opacity <= 1,
           "background_opacity must be between 0 and 1")

    local highlightingChanged = state.highlight == nil
    for _, key in ipairs({"code", "language", "theme", "tab_size"}) do
        if options[key] ~= state.options[key] then highlightingChanged = true end
    end
    -- The native library only runs when source, language, theme or tabs change.
    local highlighted = state.highlight
    if highlightingChanged then highlighted = M.text.highlight_code(options.code, options) end
    state.options, state.highlight = options, highlighted
    Node.set(self, rootAttributes)
    if not layoutChanged then return self end
    Node.set(self, {width = options.width, height = options.height})

    if not state.background then
        state.background = self:rectangle {}
        state.clip = self:clip {}
    end
    state.background:set {
        width = options.width, height = options.height, radius = options.radius,
        fill = highlighted.background, opacity = options.background_opacity,
    }
    state.clip:set {width = options.width, height = options.height}
    for i, line in ipairs(highlighted.lines) do
        local row = state.rows[i]
        if not row then
            row = state.clip:group {}
            row:rich_text {}
            state.rows[i] = row
        end
        row:set {x = 0, y = options.padding_y + (i-1)*options.line_height, anchor_y = options.line_height/2}
        row.children[1]:set {
            x = options.padding_x - 4, y = 0,
            width = math.max(0, options.width - options.padding_x*2 + 8), height = options.line_height,
            text = line.html, color = highlighted.foreground, font_family = options.font_family,
            font_size = options.font_size, font_weight = options.font_weight,
            vertical_align = "center", line_height = math.min(options.line_height, options.font_size*1.25),
            wrap = "none", font_ligatures = true,
        }
    end
    for i = #state.rows, #highlighted.lines + 1, -1 do
        incremental.topology(state.clip)
        state.rows[i], state.clip.children[i] = nil, nil
    end
    return self
end

function Code:unset(...)
    local defaults = {}
    for _, key in ipairs({...}) do
        local option = key:gsub("-", "_")
        if codeDefaults[option] ~= nil then defaults[option] = codeDefaults[option]
        else Node.unset(self, key) end
    end
    return self:set(defaults)
end

function Node:code(attributes)
    return addChild(self,"Group",{},function(node)
        setmetatable(node, Code)
        codeStates[node] = {options = {}, rows = {}}
        node:set(attributes or {})
    end)
end

function M.composition(options)
    assert(type(options.setup) == "function", "composition requires setup(scene)")
    assert(options.calculate_metadata==nil or type(options.calculate_metadata)=="function",
           "calculate_metadata must be a function")
    assert(options.incremental==nil or type(options.incremental)=="boolean", "incremental must be boolean")
    local root, update
    local scheduled = {incremental=options.incremental==true}
    scheduled.sfxCues = {}
    scheduled.markers = {}
    particleSystems[scheduled] = {}
    videos[scheduled] = {}
    animatedAssets[scheduled] = {}
    videoInfoCache[scheduled] = {}
    captionSystems[scheduled] = {}
    local metadata = {}
    for key, value in pairs(options) do
        if key ~= "setup" and key ~= "calculate_metadata" and key ~= "incremental" then metadata[key] = value end
    end
    metadata.resolve_metadata = function(props)
        local inputs=resolveInputs(options.inputs,props)
        if not options.calculate_metadata then return {} end
        local result=options.calculate_metadata(inputs)
        assert(type(result)=="table", "calculate_metadata must return a table")
        for key in pairs(result) do
            assert(key=="duration_in_frames", "calculate_metadata does not support "..tostring(key))
        end
        return result
    end
    local function renderFrame(frame, props, composition)
        local context = {
            frame=frame, time=frame/composition.fps, fps=composition.fps,
            global_time=frame/composition.fps, global_frame=frame,
            width=composition.width, height=composition.height, props=props,
            inputs=resolveInputs(options.inputs,props),
            state_owner=scheduled,state_scope=scheduled,
            duration=composition.durationInFrames and composition.durationInFrames/composition.fps,
        }
        scheduled.context = context
        if not root then
            root = setmetatable({type = "Scene", props = {}, children = {}}, Node)
            owners[root] = scheduled
            sceneSfx[root] = M._sfx._scene(scheduled, 0)
            incremental.attach(scheduled,root,nil)
            incremental.finish(root)
            root.add = bindConstructors(root)
            local setupContext={}
            for key,value in pairs(context) do setupContext[key]=value end
            setupContext.frame,setupContext.time=0,0
            setupContext.global_frame,setupContext.global_time=0,0
            scheduled.context=setupContext
            scheduled.videoSetup = true
            update = reactive.with_context(setupContext, function()
                return options.setup(root, context.inputs, composition)
            end)
            scheduled.videoSetup = nil
            assert(update == nil or type(update) == "function",
                   "setup must return a frame function or nil")
            reactive.finish_setup(scheduled)
            scheduled.context=context
        end
        if update then
            reactive.with_context(context, function() update(context) end)
        end
        for _, sequence in ipairs(scheduled) do
            local parent = sequence.parent
            local parentTime = parent and parent.time or frame / composition.fps
            local spanTime = parentTime - sequence.start
            -- Decimal timeline arithmetic can fall a few ulps either side of
            -- a cut. Keep starts inclusive and ends exclusive without snapping
            -- authored sub-frame spans to whole frames.
            local tolerance = 8 * 2^-52 * math.max(math.abs(frame / composition.fps),
                math.abs(parentTime), math.abs(sequence.start), math.abs(sequence.time_origin))
            local endTolerance = math.max(tolerance, 8 * 2^-52 * sequence.duration)
            local time = parentTime - sequence.time_origin
            if math.abs(time) <= tolerance then time = 0 end
            if sequence.hold_start ~= nil then time=math.max(sequence.hold_start,time) end
            if sequence.hold_end ~= nil then time=math.min(sequence.hold_end,time) end
            local active = (not parent or parent.active) and spanTime >= -tolerance and
                           spanTime < sequence.duration - endTolerance
            sequence.time, sequence.active = time, active
            sequence.node:show(active)
            if active then
                local context = {
                    time=time, frame=time*composition.fps, duration=sequence.duration,
                    global_time=frame/composition.fps, global_frame=frame,
                    width=composition.width, height=composition.height,
                    fps=composition.fps, props=props,
                    state_owner=scheduled,state_scope=sequence,
                }
                reactive.with_context(context, function()
                    for _, callback in ipairs(sequence.callbacks) do callback(context) end
                end)
            end
        end
        for _, system in ipairs(particleSystems[scheduled]) do
            local scope = system.scope
            if not scope or scope.active then
                -- Keep the original clock for rounding at sequence-local emission boundaries.
                system.emitter:update(scope and scope.time or context.time, system.pool, context.time)
            end
        end
        for _, video in ipairs(videos[scheduled]) do
            local o, fps = video.options, composition.fps
            local function finite(name, fallback)
                local v = o[name]
                if v == nil then v = fallback end
                assert(type(v)=="number" and v>=0 and v<math.huge, "video "..name.." must be finite and non-negative")
                return v
            end
            local from = finite("from", 0)
            local rate = finite("playback_rate", 1)
            assert(rate>0, "video playback_rate must be positive")
            local first = finite("trim_before", 0)
            local last = finite("trim_after", video.info.duration * fps)
            assert(last>first and last<=video.info.duration*fps+0.00001, "video trim range is outside source")
            assert(o.loop==nil or type(o.loop)=="boolean", "video loop must be boolean")
            assert(o.muted==nil or type(o.muted)=="boolean", "video muted must be boolean")
            local duration = finite("duration", (last-first)/rate)
            local globalFrom = from
            local scope = video.scope
            local parent = scope
            while parent do
                assert(parent.start>=0, "video sequences require non-negative starts")
                globalFrom = globalFrom + parent.time_origin*fps
                parent = parent.parent
            end
            local visibleDuration = duration
            parent = scope
            while parent do
                local endTime = parent.start+parent.duration
                local ancestor = parent.parent
                while ancestor do endTime=endTime+ancestor.start; ancestor=ancestor.parent end
                visibleDuration = math.max(0, math.min(visibleDuration, endTime*fps-globalFrom))
                parent=parent.parent
            end
            if not o.loop then visibleDuration=math.min(visibleDuration,(last-first)/rate) end
            local localFrame = frame-globalFrom
            local visualActive=video.edit_hold and scope and scope.active or
                (localFrame>=0 and localFrame<visibleDuration and (not scope or scope.active))
            video.node:show(visualActive)
            local visualFrame=video.edit_hold and
                math.max(0,math.min(localFrame,math.max(0,duration-1))) or
                math.max(0,localFrame)
            local sourceFrame = visualFrame*rate
            if o.loop then sourceFrame=sourceFrame%(last-first) end
            video.node:set {source_time=(first+sourceFrame)/fps}
            video.audio = {src=o.src,from=globalFrom,duration=visibleDuration,trim_before=first,
                trim_after=last,playback_rate=rate,loop=o.loop,volume=o.volume,
                muted=o.muted,fade_in=o.fade_in,fade_out=o.fade_out}
        end
        for _, asset in ipairs(animatedAssets[scheduled]) do
            local scope = asset.scope
            local time, active = M._animation_clock(asset.options,
                scope and scope.time*composition.fps or frame, composition.fps, asset.info.duration)
            if asset.options.source_time == nil then asset.node:set {source_time=time} end
            asset.node:show(active and (not scope or scope.active))
        end
        for _, captions in ipairs(captionSystems[scheduled]) do
            local scope=captions.scope
            local state=captions.track:at(scope and scope.time or frame/composition.fps)
            captions.node:set {text=state.rich_text,caption_word_spans=state.word_spans}
            captions.node:show(state.active and (not scope or scope.active))
        end
        for node, properties in pairs(bindings) do
            if owners[node] == scheduled and (not scopes[node] or scopes[node].active) then
                setAttributes(node, properties, true)
            end
        end
        textSelectors.update(scheduled)
        return scheduled.autoLayout and automaticLayout(root, composition.width, false) or root
    end
    metadata.render = renderFrame
    metadata.cue_markers = function(fps)
        local markers = {}
        for _, marker in ipairs(scheduled.markers) do
            local ctx={state_owner=scheduled,state_scope=scheduled,duration=scheduled.context.duration,fps=fps}
            markers[#markers + 1] = {name=marker.name, frame=math.floor(reactive.cue_time(marker.cue,ctx) * fps + .5)}
        end
        return markers
    end
    metadata.prepare_audio = function(composition, props)
        metadata.render(0, props, composition)
        local tracks = M._sfx._tracks(options.audio, scheduled.sfxCues)
        for _, video in ipairs(videos[scheduled]) do
            if video.info.audio then tracks[#tracks+1]=video.audio end
        end
        metadata.audio=tracks
    end
    return metadata
end

-- An edit arranges reusable scene definitions on one timeline. Stingers are
-- boundary overlays: their cut_at moment coincides with the next scene start.
function M.edit(options)
    assert(type(options) == "table" and type(options.scenes) == "table",
           "edit requires a scenes array")
    assert(type(options.fps) == "number" and options.fps > 0 and options.fps < math.huge,
           "edit requires a positive finite fps")
    assert(options.setup == nil or type(options.setup) == "function",
           "edit setup must be a function")
    assert(options.on_frame == nil or type(options.on_frame) == "function",
           "edit on_frame must be a function")
    assert(options.overlay == nil or type(options.overlay) == "function",
           "edit overlay must be a function")
    assert(options.calculate_metadata == nil and options.duration_in_frames == nil,
           "edit calculates its duration from its scenes")
    local definitions, order, names = {}, {}, {}
    local function finite(value, label, positive)
        assert(type(value) == "number" and value == value and value < math.huge and
               value > -math.huge and (not positive or value > 0),
               label .. " must be a finite " .. (positive and "positive" or "number"))
        return value
    end
    for i, entry in ipairs(options.scenes) do
        assert(type(entry) == "table", "edit scene " .. i .. " must be a table")
        assert(entry.kind == nil or entry.kind == "stinger",
               "edit scene " .. i .. " has an unknown kind")
        assert(type(entry.build) == "function" or type(entry.src) == "string",
               "edit scene " .. i .. " requires build(stage) or src")
        assert(not (entry.build and entry.src), "edit scene " .. i .. " cannot have both build and src")
        if entry.duration ~= nil then finite(entry.duration, "edit scene " .. i .. " duration", true) end
        if entry.kind ~= "stinger" then
            assert(entry.duration ~= nil, "edit scene " .. i .. " requires duration")
        else
            finite(entry.cut_at, "edit stinger " .. i .. " cut_at", false)
            assert(entry.cut_at >= 0, "edit stinger cut_at must be non-negative")
        end
        if entry.name ~= nil then
            assert(type(entry.name) == "string" and entry.name ~= "", "edit scene name must be a non-empty string")
            assert(not names[entry.name], "duplicate edit scene name: " .. entry.name)
            names[entry.name] = entry
        end
        assert(not definitions[entry], "edit cannot list the same scene table twice")
        definitions[entry] = true
        order[i] = entry
    end
    for key in pairs(options.scenes) do
        assert(type(key) == "number" and key % 1 == 0 and key >= 1 and key <= #order,
               "edit scenes must be a dense array")
    end

    local function stingerDuration(entry)
        if not entry.src then return entry.duration end
        local info = M._video_info(resolveAsset(entry.src))
        assert(type(info) == "table" and type(info.duration) == "number",
               "cannot read edit stinger video duration")
        local first = entry.trim_before or 0
        local last = entry.trim_after or info.duration * options.fps
        local rate = entry.playback_rate or 1
        assert(type(first) == "number" and first >= 0 and first < math.huge and
               type(last) == "number" and last > first and
               last <= info.duration * options.fps + .00001 and
               type(rate) == "number" and rate > 0 and rate < math.huge,
               "edit stinger video has an invalid trim or playback rate")
        local available = (last - first) / (options.fps * rate)
        if entry.duration and not entry.loop then
            assert(entry.duration <= available + .000001,
                   "edit stinger duration exceeds its video source")
        end
        return finite(entry.duration or available, "edit stinger video duration", true)
    end
    local function plan()
        local scenes, stingers, elapsed = {}, {}, 0
        local previous, pending
        for i, entry in ipairs(order) do
            if entry.kind == "stinger" then
                assert(previous and not pending and i < #order,
                       "edit stinger must sit between two scenes")
                pending = entry
            else
                local duration = entry.duration
                if pending then
                    local length = stingerDuration(pending)
                    assert(pending.cut_at < length, "edit stinger cut_at must be before its end")
                    assert(pending.cut_at <= previous.duration,
                           "edit stinger starts before the preceding scene")
                    assert(length - pending.cut_at <= duration,
                           "edit stinger ends after the following scene")
                    stingers[#stingers + 1] = {
                        entry = pending, start = elapsed - pending.cut_at,
                        duration = length, before = previous, after = entry,
                    }
                    pending = nil
                end
                scenes[#scenes + 1] = {entry = entry, start = elapsed, duration = duration}
                elapsed = elapsed + duration
                previous = entry
            end
        end
        assert(#scenes > 0, "edit requires at least one regular scene")
        assert(not pending, "edit cannot end with a stinger")
        local frames = elapsed * options.fps
        assert(math.abs(frames - math.floor(frames + .5)) < 0.000001,
               "edit total duration must align with whole frames")
        return scenes, stingers, math.floor(frames + .5)
    end
    local frozen = false
    local timelineSections = nil
    local metadata = {}
    for key, value in pairs(options) do
        if key ~= "scenes" and key ~= "setup" and key ~= "on_frame" and key ~= "overlay" then metadata[key] = value end
    end
    metadata.calculate_metadata = function()
        local _, _, frames = plan()
        return {duration_in_frames = frames}
    end
    metadata.setup = function(root, inputs, composition)
        local scenes, stingers = plan()
        timelineSections = {scenes = {}, transitions = {}}
        for _, item in ipairs(scenes) do
            timelineSections.scenes[#timelineSections.scenes + 1] = {
                name = item.entry.name or "Scene",
                from = item.start * options.fps,
                to = (item.start + item.duration) * options.fps,
            }
        end
        for _, item in ipairs(stingers) do
            timelineSections.transitions[#timelineSections.transitions + 1] = {
                name = item.entry.name or "Transition",
                from = item.start * options.fps,
                to = (item.start + item.duration) * options.fps,
                cut = (item.start + item.entry.cut_at) * options.fps,
            }
        end
        frozen = true
        local parent, update = root, nil
        if options.setup then
            parent, update = options.setup(root, inputs)
            if parent == nil then parent = root end
            assert(type(parent) == "table" and type(parent.sequence) == "function",
                   "edit setup must return a scene node or nil")
            assert(update == nil or type(update) == "function",
                   "edit setup frame update must be a function or nil")
        end
        local function build(entry, stage)
            if entry.build then
                local callback = reactive.with_context(bindingContext(stage), function()
                    return entry.build(stage, inputs)
                end)
                assert(callback == nil or type(callback) == "function",
                       "edit scene build must return a frame function or nil")
                if callback then stage:on_frame(callback) end
            else
                local video = {src = entry.src, duration = stage._edit_duration * options.fps,
                               _edit_hold=true}
                for key, value in pairs(entry) do
                    if key ~= "name" and key ~= "kind" and key ~= "src" and
                       key ~= "duration" and key ~= "cut_at" then video[key] = value end
                end
                stage:video(video)
            end
        end
        local beforeCut, afterCut, sceneNodes = {}, {}, {}
        for _, item in ipairs(stingers) do
            if item.entry.transition_style and
               item.entry.transition_style ~= "fade_through_black" and
               item.entry.transition_style ~= "cut_on_flash" then
                beforeCut[item.after] = item
                afterCut[item.before] = item
            end
        end
        local width, height = composition.width, composition.height
        local sceneParent=parent
        for _, item in ipairs(stingers) do
            if item.entry.isolated_transition then
                -- Keep authored scene z values local throughout the edit,
                -- including exact cut endpoints and frames between transitions.
                sceneParent=parent:group{width=width,height=height,effects={{type="color"}}}
                break
            end
        end
        for _, item in ipairs(scenes) do
            local preceding, following = beforeCut[item.entry], afterCut[item.entry]
            local pre = preceding and preceding.entry.cut_at or 0
            local post = following and
                (following.duration - following.entry.cut_at) or 0
            local viewport, motion, host
            if preceding or following then
                viewport = sceneParent:clip {x=0,y=0,width=width,height=height}
                motion = viewport:group {x=0,y=0,width=width,height=height}
                host = motion
            else
                host = sceneParent
            end
            local stage = host:sequence {
                start = item.start - pre, duration = item.duration + pre + post,
                time_origin = item.start, hold_start = 0,
                hold_end = math.max(0, item.duration - 1/options.fps),
                name = item.entry.name,
            }
            sceneNodes[item.entry] = {stage=motion,viewport=viewport}
            stage._edit_duration = item.duration
            build(item.entry, stage)
            stage._edit_duration = nil
        end
        if options.overlay then options.overlay(parent, inputs) end
        -- Stingers are created after every regular scene so they render above
        -- both sides of the cut, including the incoming scene.
        for _, item in ipairs(stingers) do
            local stage = parent:sequence {start = item.start, duration = item.duration,
                                           name = item.entry.name}
            stage._edit_duration = item.duration
            stage._edit_width,stage._edit_height = width,height
            build(item.entry, stage)
            stage._edit_duration,stage._edit_width,stage._edit_height = nil,nil,nil
        end
        return function(ctx)
            for _, pair in pairs(sceneNodes) do
                if pair.stage then
                    pair.stage:set {x=0,y=0,scale=1,scale_x=1,scale_y=1,
                        anchor_x=0,anchor_y=0,opacity=1,z_index=0,blend_mode="normal",effects={}}
                    pair.viewport:set {x=0,y=0,width=width,height=height}
                end
            end
            for _, item in ipairs(stingers) do
                local kind = item.entry.transition_style
                -- Decimal scene durations can put a cut boundary a few ulps
                -- beyond its frame time. Apply the clamped endpoint instead of
                -- briefly showing both unmasked scenes on that single frame.
                if kind and ctx.time >= item.start - 1e-9 and
                   ctx.time <= item.start + item.duration + 1e-9 then
                    local eased = M.transitions._edit_progress(ctx.time-item.start,item.duration,item.entry)
                    M.transitions._apply_simple(kind,sceneNodes[item.before],
                        sceneNodes[item.after],eased,width,height,
                        item.entry.direction,item.entry)
                end
            end
            for _, item in ipairs(scenes) do
                if ctx.time >= item.start and ctx.time < item.start + item.duration then
                    ctx.edit_scene = item.entry.name
                    ctx.edit_scene_time = ctx.time - item.start
                    break
                end
            end
            if update then update(ctx) end
            if options.on_frame then options.on_frame(ctx) end
        end
    end
    metadata.timeline_sections = function() return timelineSections end
    local result = M.composition(metadata)
    function result:arrange(entries)
        assert(not frozen, "cannot rearrange an edit after scene setup")
        assert(type(entries) == "table" and #entries == #order,
               "edit arrangement must include every scene once")
        local nextOrder, seen = {}, {}
        for i, entry in ipairs(entries) do
            if type(entry) == "string" then entry = names[entry] end
            assert(definitions[entry] and not seen[entry],
                   "edit arrangement contains an unknown or repeated scene")
            nextOrder[i], seen[entry] = entry, true
        end
        for key in pairs(entries) do
            assert(type(key) == "number" and key % 1 == 0 and key >= 1 and key <= #order,
                   "edit arrangement must be a dense array")
        end
        order = nextOrder
        return self
    end
    function result:move(scene, position)
        assert(not frozen, "cannot rearrange an edit after scene setup")
        if type(scene) == "string" then scene = names[scene] end
        assert(definitions[scene], "edit move requires a declared scene")
        assert(type(position) == "number" and position % 1 == 0 and
               position >= 1 and position <= #order, "edit move position is out of range")
        local nextOrder = {}
        for _, entry in ipairs(order) do if entry ~= scene then nextOrder[#nextOrder+1] = entry end end
        table.insert(nextOrder, position, scene)
        return self:arrange(nextOrder)
    end
    function result:composition() return self end
    return result
end
return M
