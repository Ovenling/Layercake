
return function(M, Node, buildInContext)
    local two = {group=true,rectangle=true,ellipse=true,polygon=true,line=true,text=true,path=true,image=true,
        shader=true,mask=true,boolean=true,star=true,clip=true,rich_text=true,
        video=true,particles=true,particle_emitter=true,captions=true,text_entrance=true,shadertoy=true,sequence=true,code=true,
        media=true,annotation=true,vector=true,lottie=true,animated_image=true}
    local three = {group='group3d',mesh='mesh',model='model',camera='camera',light='light',sequence='sequence'}
    local spatial = {Scene3D=true,Group3D=true,Mesh3D=true,Model3D=true,Camera3D=true,Light3D=true}
    local groups = {
        charts={'area_chart','bar_chart','box_plot','bump_chart','calendar_heatmap','candlestick_chart',
            'chord','comparison_bars','correlogram','donut_chart','dumbbell_chart','flame_graph',
            'funnel_chart','gantt_chart','gauge','heatmap','histogram','line_chart',
            'lollipop_chart','marimekko_chart','parallel_coordinates','polar_area_chart','population_pyramid','proportion_bar',
            'quadrant_chart','radar_chart','radial_bar_chart','sankey','scatter_plot',
            'slope_chart','sparkline','stacked_area_chart','streamgraph','sunburst_chart','target_meter',
            'ternary_plot','treemap','unit_grid','waterfall_chart'},
        diagrams={'connector','database_schema','decision_tree','dependency_graph','diagram_node',
            'fishbone','flow_diagram','genealogical_tree','mind_map','organization_chart',
            'sequence_diagram','step_path',
            'swimlane_diagram','timeline','tournament_bracket','tree_diagram','venn_diagram'},
        math={'formula_block','geometry_board','math_derivation','math_transform','number_line'},
    }
    local category={}
    for family,names in pairs(groups) do
        for _,name in ipairs(names) do category[name]=family end
    end
    -- Definitions and their attached handles stay outside the serialized scene.
    local definitions=setmetatable({}, {__mode='k'})
    local contentSlots={surface={content=true},app_window={content=true},browser_window={content=true},
        device_frame={content=true},dialog={content=true},split_pane={left=true,right=true}}
    local componentTypes=setmetatable({}, {__mode='k'})
    local bind,validate,invoke
    local depth=0
    local placement={x=true,y=true,width=true,height=true,opacity=true,name=true,
        rotation=true,scale=true,scale_x=true,scale_y=true,anchor_x=true,anchor_y=true,
        z_index=true,visible=true,blend_mode=true,effects=true}
    local function copy(value,seen)
        if type(value)~='table' or getmetatable(value) then return value end
        seen=seen or {}
        if seen[value] then return seen[value] end
        local result={};seen[value]=result
        for key,item in pairs(value) do result[key]=copy(item,seen) end
        return result
    end
    local function specification(options)
        assert(type(options)=='table','component requires { Component, props... }')
        local spec=assert(componentTypes[options[1]],'first component entry must be a Layercake.component')
        for key in pairs(options) do
            assert(type(key)=='string' or key==1,'component props must be named fields')
        end
        return spec
    end
    local function unwrap(value)
        local definition=definitions[value]
        if definition then return assert(definition.handle,'child definition is not attached yet') end
        return value
    end
    local function nativeDefinition(value)
        local definition=definitions[value]
        if not definition or definition.scope~='add' or not two[definition.name] then return end
        return definition.name,definition.args[definition.optionIndex],definition.handle
    end
    local function metadata(options)
        if type(options)~='table' then return options,{} end
        local properties,meta={},{}
        for key,value in pairs(options) do
            if key=='children' or key=='ref' or key=='slots' then meta[key]=value
            else properties[key]=value end
        end
        return properties,meta
    end
    local function checkRef(ref)
        assert(ref==nil or type(ref)=='string' and #ref>0,'ref must be a nonempty string')
    end
    local function validateList(children,is3d,seen)
        assert(type(children)=='table','children must be an ordered array of definitions')
        local count=0
        for key in pairs(children) do
            assert(type(key)=='number' and key%1==0 and key>=1,'children must be a dense ordered array')
            count=count+1
        end
        local refs={}
        for index=1,count do
            local definition=assert(definitions[children[index]],'children must contain static Layercake.add definitions')
            assert(not definition.handle and not seen[definition],'child definition cannot be attached more than once')
            seen[definition]=true
            local _,meta=metadata(definition.args[definition.optionIndex])
            checkRef(meta.ref)
            if meta.ref then
                assert(not refs[meta.ref],'duplicate child ref: '..meta.ref)
                refs[meta.ref]=true
            end
            validate(definition.name,definition.scope,meta,is3d,seen)
        end
    end
    validate=function(name,scope,meta,is3d,seen)
        checkRef(meta.ref)
        local child3d=false
        if scope=='three_d' then
            assert(name=='scene' and not is3d or name~='scene' and is3d,
                '3D nodes must be inside a Scene3D viewport; 2D nodes must be outside it')
            child3d=true
        else
            assert(not is3d,'2D nodes must be outside a Scene3D viewport')
        end
        if meta.children~=nil then validateList(meta.children,child3d,seen) end
        if meta.slots~=nil then
            assert(type(meta.slots)=='table','slots must be a table of child arrays')
            for slot,children in pairs(meta.slots) do
                assert(name=='component' or contentSlots[name] and contentSlots[name][slot],'unknown content slot: '..tostring(slot))
                assert(slot~='content' or not meta.children,'use children or slots.content, not both')
                validateList(children,false,seen)
            end
        end
    end
    local function mount(parent,children,library)
        for _,child in ipairs(children or {}) do
            local definition=definitions[child]
            -- Bind against the real parent to retain content gates, local clocks,
            -- namespace restrictions, and theme semantics.
            local factory=bind(parent,definition.library or library,definition.scope)
            local constructor=assert(factory[definition.name],'constructor unavailable for this parent')
            definition.handle=constructor(factory,table.unpack(definition.args,1,definition.args.n))
        end
    end
    local function instantiate(parent,library,options)
        local spec=specification(options)
        local supplied,meta=metadata(options)
        local props=copy(spec.defaults)
        for key,value in pairs(supplied) do if key~=1 then props[key]=copy(value) end end
        local root=buildInContext(parent,spec.build,props)
        local definition=assert(definitions[root],'component build must return a Layercake.add definition')
        assert(not definition.handle,'component build returned an already attached definition')
        local args=table.pack(table.unpack(definition.args,1,definition.args.n))
        local rootOptions=copy(args[definition.optionIndex] or {})
        assert(type(rootOptions)=='table','component root must accept an options table')
        for key in pairs(placement) do if props[key]~=nil then rootOptions[key]=props[key] end end
        rootOptions.ref=meta.ref
        if meta.children then
            local children={}
            for _,child in ipairs(rootOptions.children or {}) do children[#children+1]=child end
            for _,child in ipairs(meta.children) do children[#children+1]=child end
            rootOptions.children=children
        end
        if meta.slots then
            rootOptions.slots=rootOptions.slots or {}
            for slot,children in pairs(meta.slots) do
                local list=rootOptions.slots[slot] or {}
                for _,child in ipairs(children) do list[#list+1]=child end
                rootOptions.slots[slot]=list
            end
        end
        args[definition.optionIndex]=rootOptions
        local factory=bind(parent,definition.library or library,definition.scope)
        local constructor=assert(factory[definition.name],'component root is unavailable for this parent')
        local result=constructor(factory,table.unpack(args,1,args.n))
        definition.handle=result
        return result
    end
    invoke=function(parent,library,scope,name,args,optionIndex,nativeMethod,builder)
        local options,meta=metadata(args[optionIndex])
        validate(name,scope,meta,spatial[parent.type] or false,{})
        if meta.ref then assert(parent.children[meta.ref]==nil,'duplicate child ref: '..meta.ref) end
        if name=='component' then
            specification(args[optionIndex])
            depth=depth+1
            if depth>64 then depth=depth-1;error('custom components exceed the nesting limit') end
            local ok,result=pcall(instantiate,parent,library,args[optionIndex])
            depth=depth-1
            if not ok then error(result,0) end
            return result
        end
        args[optionIndex]=options
        local setup=name=='sequence' and type(options)=='table' and options.setup or nil
        if setup then options.setup=nil end
        local result
        if nativeMethod then result=Node[nativeMethod](parent,table.unpack(args,1,args.n))
        else result=builder(parent,options) end
        if result.root then
            if type(result.add)~='table' then result.add=result.root.add end
            result.children=(result.parts.content or result.root).children
        end
        local target=result.root and (result.parts.content or result.root) or result
        mount(target,meta.children,library)
        for slot,children in pairs(meta.slots or {}) do mount(result.parts[slot],children,library) end
        if meta.ref then parent.children[meta.ref]=result end
        if setup then result:setup(setup) end
        return result
    end
    local function defer(library,scope,name,args,optionIndex)
        local _,meta=metadata(args[optionIndex])
        checkRef(meta.ref)
        local value={}
        definitions[value]={library=library,scope=scope,name=name,args=args,optionIndex=optionIndex}
        return setmetatable(value,{
            __index=function(_,key)
                local handle=unwrap(value)
                local member=handle[key]
                if type(member)~='function' then return member end
                return function(self,...)
                    assert(self==value,'use child definition methods with a colon')
                    return member(handle,...)
                end
            end,
            __newindex=function(_,key,item) unwrap(value)[key]=item end,
        })
    end
    bind=function(parent, library, scope)
        scope=scope or 'add'
        local is3d=parent and spatial[parent.type] or false
        local native={}
        if scope=='add' and not is3d then native=two
        elseif scope=='three_d' then
            if not parent then
                native={scene='scene3d'}
                for name,method in pairs(three) do native[name]=method end
            else native=is3d and three or {scene='scene3d'} end
        end
        local path=scope=='add' and 'add' or 'add.'..scope
        local factory={}
        local function component(name)
            if is3d or scope=='three_d' then return nil end
            if (scope=='add' and category[name]) or (scope~='add' and category[name]~=scope) then return nil end
            local builder=(library or M.components)[name]
            return type(builder)=='function' and builder or nil
        end
        local function names()
            local result,seen={},{}
            for name in pairs(native) do result[#result+1]=name;seen[name]=true end
            if scope=='add' and not is3d then result[#result+1]='component';seen.component=true end
            if not is3d and scope~='three_d' then
                for _,name in ipairs(M.components.names()) do
                    if component(name) and not seen[name] then result[#result+1]=name end
                end
            end
            table.sort(result)
            return result
        end
        return setmetatable(factory,{__index=function(_,name)
            local method
            if scope=='add' and (name=='three_d' or not is3d and groups[name]) then
                local child=bind(parent,library,name)
                rawset(factory,name,child)
                return child
            elseif name=='names' then method=function(self)
                assert(self==factory,'use '..path..':names()');return names()
            end
            elseif name=='with_theme' and not is3d and scope~='three_d' then method=function(self,overrides)
                assert(self==factory,'use '..path..':with_theme(options)')
                assert(type(overrides)=='table','theme overrides must be a table')
                local merged={}
                for key,value in pairs(library and library.theme or {}) do merged[key]=value end
                for key,value in pairs(overrides) do merged[key]=value end
                return bind(parent,M.components.with_theme(merged),scope)
            end
            elseif name=='component' and scope=='add' and not is3d then method=function(self,options)
                assert(self==factory,'use '..path..':component { Component, props... }')
                specification(options)
                if not parent then return defer(library,scope,name,table.pack(copy(options)),1) end
                return invoke(parent,library,scope,name,table.pack(options),1)
            end
            elseif native[name] then method=function(self,...)
                assert(self==factory,'use '..path..':'..name..'(options)')
                local args=table.pack(...)
                local optionIndex=(name=='captions' or name=='particle_emitter') and 2 or 1
                if not parent then return defer(library,scope,name,args,optionIndex) end
                local dispatch=native[name]==true and name or native[name]
                return invoke(parent,library,scope,name,args,optionIndex,dispatch)
            end
            elseif component(name) and name~='with_theme' and name~='pretty_json' and name~='theme' then
                method=function(self,options)
                    assert(self==factory,'use '..path..':'..name..'(options)')
                    local args=table.pack(options)
                    if not parent then return defer(library,scope,name,args,1) end
                    return invoke(parent,library,scope,name,args,1,nil,component(name))
                end
            end
            if method then rawset(factory,name,method) end
            return method
        end})
    end
    function M.component(options)
        assert(type(options)=='table' and type(options.build)=='function','component definition requires build(props)')
        assert(options.defaults==nil or type(options.defaults)=='table','component defaults must be a table')
        local constructor
        constructor=function(props)
            assert(props==nil or type(props)=='table','component props must be a table')
            local request=copy(props or {})
            assert(request[1]==nil,'component props must be named fields')
            request[1]=constructor
            return defer(nil,'add','component',table.pack(request),1)
        end
        componentTypes[constructor]={build=options.build,defaults=copy(options.defaults or {})}
        return constructor
    end
    return bind,unwrap,nativeDefinition
end
