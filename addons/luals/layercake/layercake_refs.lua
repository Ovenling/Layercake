-- Resolve syntax and lexical bindings with LuaLS's parser. User code is never
-- executed. Generated casts and classes exist only in the server's virtual text.
local parser = require 'parser'
local catalog = require 'layercake_catalog'
local merger = require 'string-merger'
local guide = parser.guide
local contentComponents={['Layercake.Surface']=true,['Layercake.AppWindow']=true,
    ['Layercake.BrowserWindow']=true,['Layercake.DeviceFrame']=true,['Layercake.Dialog']=true,
    ['Layercake.DashedOutline']=true}
local spatialNodes={['Layercake.Scene3D']=true,['Layercake.Group3D']=true,['Layercake.Sequence3D']=true,
    ['Layercake.Mesh']=true,['Layercake.Model']=true,['Layercake.Camera']=true,['Layercake.Light']=true}
local function fieldName(name)
    if name:match('^[%a_][%w_]*$') then return name end
    local quoted=('%q'):format(name):gsub('\\\n','\\n')
    return '['..quoted..']'
end

local function key(source)
    if source.field then return source.field[1] end
    if source.method then return source.method[1] end
    if source.index and source.index.type=='string' then return source.index[1] end
end

local function hash(value)
    local result=2166136261
    for index=1,#value do result=((result ~ value:byte(index))*16777619) & 0xffffffff end
    return ('%08x'):format(result)
end

return function(uri,text)
    -- Skip library declarations and files that cannot mention this API. This
    -- substring check is only a fast path; all interpretation uses the AST.
    if not text:find('add',1,true) and not text:find('component',1,true) then return nil end
    local state=parser.compile(text,'Lua','Lua 5.4')
    if not state or not state.ast then return nil end
    parser.luadoc(state)
    local callbacks,memo,busy,mutated,mounted={},{},{},{},{}
    local resolve
    local function stable(localNode)
        for _,reference in ipairs(localNode.ref or {}) do
            if reference.type=='setlocal' then return false end
        end
        return true
    end
    local function sourceValue(source,seen)
        if not source then return nil end
        if mutated[source] then return nil end
        seen=seen or {}
        if seen[source] then return nil end
        seen[source]=true
        if source.type=='paren' then return sourceValue(source.exp,seen) end
        if source.type=='select' and (source.sindex or 1)==1 then return sourceValue(source.vararg,seen) end
        if source.type=='getlocal' and stable(source.node) then return sourceValue(source.node.value,seen) end
        return source
    end
    -- A table alias that is changed later cannot safely supply literal refs.
    guide.eachSourceTypes(state.ast,{'setfield','setindex','setmethod'},function(write)
        local base=write.node
        while base and (base.type=='getfield' or base.type=='getindex') do base=base.node end
        local original=sourceValue(base)
        if original and original.type=='table' then mutated[original]=true end
    end)
    local function field(options,name)
        options=sourceValue(options)
        if not options or options.type~='table' then return nil end
        local value
        for _,entry in ipairs(options) do
            if key(entry)==name then value=entry.value end
        end
        return value
    end
    local function options(node)
        if node.options then return node.options end
        if node.entry.option and node.call.args then
            return node.call.args[node.entry.option+1]
        end
    end
    local function combineLists(first,second)
        first,second=sourceValue(first),sourceValue(second)
        if not first or first.type~='table' then return second end
        if not second or second.type~='table' then return first end
        local combined={type='table'}
        for _,entry in ipairs(first) do combined[#combined+1]=entry end
        for _,entry in ipairs(second) do combined[#combined+1]=entry end
        return combined
    end
    local function children(node)
        return combineLists(field(options(node),'children'),field(node.instanceOptions,'children'))
    end
    local function namedChildren(list)
        list=sourceValue(list)
        local result={}
        if not list or list.type~='table' then return result end
        for _,item in ipairs(list) do
            if item.type=='tableexp' then
                local child=resolve(item.value)
                if child and child.kind=='node' and child.static then
                    local ref=sourceValue(field(child.instanceOptions or options(child),'ref'))
                    if ref and ref.type=='string' and #ref[1]>0 then result[ref[1]]=child end
                end
            end
        end
        return result
    end
    resolve=function(source)
        if not source then return nil end
        if memo[source]~=nil then return memo[source] or nil end
        if busy[source] then return nil end
        busy[source]=true
        local result
        local kind=source.type
        if kind=='paren' then result=resolve(source.exp)
        elseif kind=='select' and (source.sindex or 1)==1 then result=resolve(source.vararg)
        elseif kind=='getlocal' then
            if callbacks[source.node] then result=callbacks[source.node]
            elseif stable(source.node) then result=resolve(source.node.value) end
        elseif kind=='getglobal' and source[1]=='Layercake' then result={kind='module'}
        elseif kind=='getfield' or kind=='getmethod' or kind=='getindex' then
            local receiver=resolve(source.node)
            local name=key(source)
            if receiver then
                if receiver.kind=='module' then
                    if name=='add' then result={kind='factory',scope='add',static=true}
                    elseif name=='composition' then result={kind='composition'}
                    elseif name=='edit' then result={kind='edit'}
                    elseif name=='component' then result={kind='component_definition'} end
                elseif receiver.kind=='external_value' then result={kind='external_value'}
                elseif receiver.kind=='node' and name=='add' then
                    result={kind='factory',scope='add',static=false,spatial=spatialNodes[receiver.entry.type],owner=receiver.call}
                elseif receiver.kind=='node' and name=='children' then
                    local nodes=namedChildren(children(receiver))
                    local direct=false
                    local block=guide.getParentBlock(source)
                    for _,ref in ipairs(mounted[receiver.call] or {}) do
                        if ref.block==block and ref.node.call.finish<source.start then
                            nodes[ref.name]=ref.node
                            direct=true
                        end
                    end
                    result={kind='children',nodes=nodes,direct=direct}
                elseif receiver.kind=='node' and name=='parts' and receiver.entry.component then
                    result={kind='parts',owner=receiver}
                elseif receiver.kind=='parts' then
                    local ownerOptions=options(receiver.owner)
                    local list=combineLists(field(field(ownerOptions,'slots'),name),
                        field(field(receiver.owner.instanceOptions,'slots'),name))
                    if not list and name=='content' and contentComponents[receiver.owner.entry.type] then
                        list=children(receiver.owner)
                    end
                    if list then
                        result={kind='node',entry={type='Layercake.Node'},call=source,static=false,
                            options={type='table',{type='tablefield',field={'children'},value=list}},slot=true}
                    end
                elseif receiver.kind=='children' then result=receiver.nodes[name]
                elseif receiver.kind=='factory' then
                    if receiver.scope=='add' and catalog[name] and (name=='three_d' or not receiver.spatial) then
                        result={kind='factory',scope=name,static=receiver.static,spatial=receiver.spatial,owner=receiver.owner}
                    elseif name=='with_theme' and receiver.scope~='three_d' and not receiver.spatial then
                        result={kind='theme',factory=receiver}
                    elseif name=='component' and receiver.scope=='add' and not receiver.spatial then
                        result={kind='custom_constructor',factory=receiver}
                    elseif catalog[receiver.scope][name] then
                        local allowed=receiver.static or receiver.scope=='three_d' and
                            (receiver.spatial and name~='scene' or not receiver.spatial and name=='scene') or
                            receiver.scope~='three_d' and not receiver.spatial
                        if allowed then result={kind='constructor',factory=receiver,entry=catalog[receiver.scope][name]} end
                    end
                end
            end
        elseif kind=='call' then
            local callee=resolve(source.node)
            if callee and callee.kind=='component_definition' then
                local spec=sourceValue(source.args and source.args[1])
                local build=sourceValue(field(spec,'build'))
                local returned
                if build and build.type=='function' then
                    for _,statement in ipairs(build) do
                        if statement.type=='return' and statement[1] then returned=resolve(statement[1]) end
                    end
                end
                result={kind='custom_type',layout=returned,build=build,spec=spec,call=source}
            elseif callee and callee.kind=='custom_type' then
                local layout=callee.layout
                result={kind='node',entry=layout and layout.entry or {type='Layercake.Node'},
                    call=source,static=true,options=layout and options(layout),
                    instanceOptions=source.args and source.args[1],custom=true}
            elseif callee and callee.kind=='external_value' and field(source.args and source.args[1],'ref') then
                result={kind='node',entry={type='Layercake.Node'},call=source,static=true,
                    instanceOptions=source.args[1],external=true}
            elseif callee and callee.kind=='custom_constructor' then
                local request=sourceValue(source.args and source.args[2])
                local first=request and request.type=='table' and request[1]
                local component=first and first.type=='tableexp' and resolve(first.value)
                local layout=component and component.kind=='custom_type' and component.layout
                result={kind='node',entry=layout and layout.entry or {type='Layercake.Node'},call=source,
                    static=callee.factory.static,options=layout and options(layout),
                    instanceOptions=request,custom=true,constructor=first and first.value,external=not layout,
                    owner=callee.factory.owner}
            elseif source.node.type=='getglobal' and source.node[1]=='require' and
                source.args and source.args[1] and source.args[1].type=='string' then
                result={kind='external_value'}
            elseif callee and callee.kind=='theme' then result=callee.factory
            elseif callee and callee.kind=='constructor' then
                -- Colon calls carry a synthetic self argument in the AST.
                -- Function aliases must pass their factory explicitly.
                local self=source.args and source.args[1]
                if self and (self.type=='self' or resolve(self) and resolve(self).kind=='factory') then
                    result={kind='node',entry=callee.entry,call=source,static=callee.factory.static,owner=callee.factory.owner}
                end
            end
        end
        busy[source]=nil
        memo[source]=result or false
        return result
    end
    local sequenceCallbacks={}
    local function inferCallback(source, typeName, annotate)
        local callback=sourceValue(source)
        if callback and callback.type=='function' and callback.args and callback.args[1] then
            local node={kind='node',entry={type=typeName},call={args={}},static=false}
            local parameter=callback.args[1]
            if not callbacks[parameter] and annotate then
                local annotated=false
                for _,doc in ipairs(callback.bindDocs or {}) do
                    if doc.type=='doc.param' and doc.param[1]==parameter[1] then annotated=true end
                end
                if not annotated then
                    sequenceCallbacks[#sequenceCallbacks+1]={setup=callback,node=node}
                end
            end
            callbacks[parameter]=node
        end
    end

    -- Follow literal scene lists and stable aliases to recover ref completion
    -- inside edit builders as well as ordinary composition setup callbacks.
    guide.eachSourceType(state.ast,'call',function(call)
        local callee=resolve(call.node)
        local args=call.args and call.args[1]
        if callee and (callee.kind=='composition' or callee.kind=='edit') then
            inferCallback(field(args,'setup'),'Layercake.Scene',callee.kind=='edit')
            if callee.kind=='edit' then
                inferCallback(field(args,'overlay'),'Layercake.Node',true)
                local scenes=sourceValue(field(args,'scenes'))
                if scenes and scenes.type=='table' then
                    for _,entry in ipairs(scenes) do
                        if entry.type=='tableexp' then
                            inferCallback(field(entry.value,'build'),'Layercake.Sequence',true)
                        end
                    end
                end
            end
        end
    end)
    -- Resolving callbacks above may have encountered their parameters before
    -- they were registered. Start the main traversal with a fresh memo.
    memo={}
    local calls={}
    guide.eachSourceType(state.ast,'call',function(call) calls[#calls+1]=call end)
    table.sort(calls,function(a,b) return a.start<b.start end)
    for _,call in ipairs(calls) do
        local node=resolve(call)
        if node and node.kind=='node' and (node.entry.type=='Layercake.Sequence' or node.entry.type=='Layercake.Sequence3D') then
            local setup=field(options(node),'setup')
            if setup and setup.type=='function' and setup.args and setup.args[1] then
                callbacks[setup.args[1]]={kind='node',entry=node.entry,call=call,static=false}
                sequenceCallbacks[#sequenceCallbacks+1]={setup=setup,node=node}
            end
        end
    end
    memo={}
    -- A direct attachment establishes its ref after the statement in the
    -- same block. Nested calls and conditional attachments do not establish
    -- bindings for other blocks.
    for _,call in ipairs(calls) do
        local node=resolve(call)
        if node and node.kind=='node' and node.owner then
            local statement=call
            while statement.parent and (statement.parent.type=='select' or
                statement.parent.type=='local' or statement.parent.type=='setlocal') do
                statement=statement.parent
            end
            local block=statement.parent
            local ref=sourceValue(field(node.instanceOptions or options(node),'ref'))
            if block and guide.isBlockType(block) and ref and ref.type=='string' and #ref[1]>0 then
                local refs=mounted[node.owner] or {}
                refs[#refs+1]={name=ref[1],node=node,block=block}
                mounted[node.owner]=refs
            end
        end
    end
    memo={}
    local declarations,helpers,diffs,shapes={},{},{},{}
    local prefix='__Layercake_'..hash(uri)..'_'
    local componentHelper=prefix..'component'
    local usedComponentHelper=false
    local serial=0
    local function newClass(base,generics)
        serial=serial+1
        local name=prefix..serial
        declarations[#declarations+1]='---@class '..name..(generics and #generics>0 and '<'..table.concat(generics,', ')..'>' or '')..(base and ': '..base or '')
        return name
    end
    local shape
    local function childMap(nodes,context)
        if not next(nodes) then return 'Layercake.Children' end
        -- Build children first: nested class declarations must not interrupt
        -- the fields belonging to this class.
        local fields,names={},{}
        for name in pairs(nodes) do names[#names+1]=name end
        table.sort(names)
        for _,name in ipairs(names) do fields[#fields+1]={name,shape(nodes[name],context)} end
        local class=newClass('Layercake.Children',context and context.names)
        for _,item in ipairs(fields) do
            declarations[#declarations+1]='---@field '..fieldName(item[1])..' '..item[2]
        end
        return class..(context and #context.names>0 and '<'..table.concat(context.names,', ')..'>' or '')
    end
    local function childrenType(list,context)
        return childMap(namedChildren(list),context)
    end
    shape=function(node,context)
        if context and (node.external or node.custom) then
            local name=context.types[node.call]
            if not name then
                name='T'..(#context.names+1)
                context.names[#context.names+1]=name
                context.captures[#context.captures+1]=node
                context.types[node.call]=name
            end
            return name
        end
        local cache=context and context.shapes or shapes
        if cache[node.call] then return cache[node.call] end
        local opts=options(node)
        if not field(opts,'children') and not field(opts,'slots') then
            return node.entry.type
        end
        -- Conservative fallback also bounds recursive/malformed definitions.
        cache[node.call]=node.entry.type..'<Layercake.Children'..
            (node.entry.component and ', Layercake.Parts' or '')..'>'
        local children=childrenType(combineLists(field(opts,'children'),field(node.instanceOptions,'children')),context)
        local parts='Layercake.Parts'
        local result=node.entry.type..'<'..children..(node.entry.component and ', '..parts or '')..'>'
        cache[node.call]=result
        return result
    end
    guide.eachSourceType(state.ast,'call',function(call)
        local component=resolve(call)
        if component and component.kind=='custom_type' then
            local propsType
            local build=component.build
            local parameter=build and build.args and build.args[1]
            for _,doc in ipairs(build and build.bindDocs or {}) do
                if doc.type=='doc.param' and parameter and doc.param[1]==parameter[1] then
                    local a=guide.positionToOffset(state,doc.extends.start)+1
                    local b=guide.positionToOffset(state,doc.extends.finish)
                    propsType=text:sub(a,b)
                end
            end
            if not propsType then
                local defaults=sourceValue(field(component.spec,'defaults'))
                local fields={}
                for _,entry in ipairs(defaults and defaults.type=='table' and defaults or {}) do
                    local name=key(entry)
                    local value=sourceValue(entry.value)
                    if name and value then
                        local kind=({string='string',number='number',integer='number',boolean='boolean',
                            ['function']='function',table='table'})[value.type] or 'any'
                        fields[#fields+1]='---@field '..fieldName(name)..'? '..kind
                    end
                end
                propsType=newClass('Layercake.ComponentProps')
                for _,line in ipairs(fields) do declarations[#declarations+1]=line end
            end
            -- A props class immediately above `local Card = ...` otherwise
            -- annotates Card itself. Bind that declaration to a virtual local.
            for _,doc in ipairs(state.ast.docs or {}) do
                if doc.type=='doc.class' and doc.class[1]==propsType and doc.bindSource and doc.bindSource.type=='local'
                    and resolve(doc.bindSource.value)==component then
                    local at=guide.positionToOffset(state,doc.bindSource.start)+1
                    local lineStart=text:sub(1,at-1):match('.*()\n') or 0
                    local before=text:sub(lineStart+1,at-1)
                    local localAt=before:find('local%s+$')
                    if localAt then
                        local point=lineStart+localAt
                        diffs[#diffs+1]={start=point,finish=point-1,text='local '..prefix..'props\n'}
                    end
                end
            end
            local helper=prefix..'cast_'..(#helpers+1)
            if build and build.type=='function' then
                -- Infer the result from the actual builder function, including
                -- casts inside it. A syntax-only shape loses imported layouts.
                helpers[#helpers+1]='---@type fun<R>(build: fun(props: '..propsType..'): R): Layercake.CustomComponent<'..propsType..', R>\nlocal '..helper..'\n'
                local a=guide.positionToOffset(state,call.start)+1
                local b=guide.positionToOffset(state,call.finish)
                local expression=call.args[1]
                local c=guide.positionToOffset(state,expression.start)+1
                local d=guide.positionToOffset(state,expression.finish)
                if c>=a and d<=b then
                    diffs[#diffs+1]={start=a,finish=c-1,text=helper..'(('}
                    diffs[#diffs+1]={start=d+1,finish=b,text=').build)'}
                end
            end
        end
    end)
    -- Capture the prop type from the component before checking its options.
    -- Inferring both together would let incorrect props widen the generic type.
    guide.eachSourceType(state.ast,'call',function(call)
        local node=resolve(call)
        local constructor=node and node.custom and node.constructor
        if type(constructor)=='table' then
            local a=guide.positionToOffset(state,constructor.start)+1
            local b=guide.positionToOffset(state,constructor.finish)
            local start=guide.positionToOffset(state,call.node.start)+1
            local finish=guide.positionToOffset(state,call.node.finish)
            diffs[#diffs+1]={start=start,finish=finish,
                text=componentHelper..'('..text:sub(a,b)..')'}
            usedComponentHelper=true
        end
    end)
    -- An attachment may append children to the builder's existing ref map.
    -- Keep that map as a generic input: a builder may come from another file.
    guide.eachSourceType(state.ast,'call',function(call)
        local node=resolve(call)
        if not node or not node.custom then return end
        local extra=field(node.instanceOptions,'children')
        if not extra or not next(namedChildren(extra)) then return end
        local context={names={},captures={},types={},shapes={}}
        local children=childrenType(extra,context)
        local helper=prefix..'cast_'..(#helpers+1)
        local params={}
        for index in ipairs(context.captures) do
            params[#params+1]=', child'..index..': '..context.names[index]
        end
        local input,result
        if node.external then
            context.names[#context.names+1]='R'
            input='R';result='R|Layercake.Node<'..children..'>'
        else
            context.names[#context.names+1]='C'
            local parts=node.entry.component and ', P' or ''
            if node.entry.component then context.names[#context.names+1]='P' end
            input=node.entry.type..'<C'..parts..'>'
            result=node.entry.type..'<C|'..children..parts..'>'
        end
        helpers[#helpers+1]='---@type fun<'..table.concat(context.names,', ')..'>(value: '..input..table.concat(params)..'): '..result..'\nlocal '..helper..'\n'
        local start=guide.positionToOffset(state,call.start)+1
        local finish=guide.positionToOffset(state,call.finish)
        if node.constructor then
            -- Fold the wrapper into the callee replacement to avoid two diffs
            -- competing at the same source offset.
            for _,diff in ipairs(diffs) do
                if diff.start==start and diff.finish>=start then diff.text=helper..'('..diff.text;break end
            end
        else
            diffs[#diffs+1]={start=start,finish=start-1,text=helper..'('}
        end
        diffs[#diffs+1]={start=finish+1,finish=finish,text=')',samples=context.captures}
    end)
    guide.eachSourceType(state.ast,'call',function(call)
        local node=resolve(call)
        if node and node.kind=='node' and not node.custom and not node.constructor and (field(options(node),'children') or field(options(node),'slots')) then
            local start=guide.positionToOffset(state,call.start)+1
            local finish=guide.positionToOffset(state,call.finish)
            local last=text:sub(finish,finish)
            if last=='}' or last==')' then
                local context={names={},captures={},types={},shapes={}}
                local inferred=shape(node,context)
                local helper=prefix..'cast_'..(#helpers+1)
                -- A typed identity boundary prevents LuaLS from propagating
                -- the mounted ref map back into the ordered definition array.
                -- Direct @as casts otherwise produce false missing-fields.
                local params={}
                for index in ipairs(context.captures) do
                    params[#params+1]=', child'..index..': '..context.names[index]
                end
                local generic=#context.names>0 and '<'..table.concat(context.names,', ')..'>' or ''
                helpers[#helpers+1]='---@type fun'..generic..'(value: any'..table.concat(params)..'): '..inferred..'\nlocal '..helper..'\n'
                diffs[#diffs+1]={start=start,finish=start-1,text=helper..'('}
                diffs[#diffs+1]={start=finish+1,finish=finish,text=')',samples=context.captures}
            end
        end
    end)
    -- Keep ordinary component parts open. Narrow only recognized slot reads,
    -- otherwise a precise ref map would hide unrelated parts such as headers.
    guide.eachSourceTypes(state.ast,{'getfield','getindex'},function(source)
        local node=resolve(source)
        if node and (node.slot or node.kind=='children' and node.direct) then
            local start=guide.positionToOffset(state,source.start)+1
            local finish=guide.positionToOffset(state,source.finish)
            local helper=prefix..'cast_'..(#helpers+1)
            local inferred=node.slot and shape(node) or childMap(node.nodes)
            helpers[#helpers+1]='---@type fun(value: any): '..inferred..'\nlocal '..helper..'\n'
            diffs[#diffs+1]={start=start,finish=start-1,text=helper..'('}
            diffs[#diffs+1]={start=finish+1,finish=finish,text=')'}
        end
    end)
    for _,callback in ipairs(sequenceCallbacks) do
        local at=guide.positionToOffset(state,callback.setup.start)+1
        diffs[#diffs+1]={start=at,finish=at-1,text='\n---@param '..callback.setup.args[1][1]..' '..shape(callback.node)..'\n'}
    end
    -- Generic samples must carry all the child's own virtual casts too. Using
    -- its original text would discard instance-added refs in nested layouts.
    local renderCall
    local rendered={}
    local function diffText(diff)
        local samples={}
        for _,node in ipairs(diff.samples or {}) do samples[#samples+1]=', '..renderCall(node.call) end
        return table.concat(samples)..diff.text
    end
    renderCall=function(call)
        if rendered[call] then return rendered[call] end
        local a=guide.positionToOffset(state,call.start)+1
        local b=guide.positionToOffset(state,call.finish)
        local edits={}
        for _,diff in ipairs(diffs) do
            if diff.start>=a and diff.start<=b+1 and diff.finish<=b then
                edits[#edits+1]={start=diff.start-a+1,finish=diff.finish-a+1,text=diffText(diff)}
            end
        end
        local result=merger.mergeDiff(text:sub(a,b),edits)
        rendered[call]=result
        return result
    end
    for _,diff in ipairs(diffs) do
        if diff.samples then diff.text=diffText(diff);diff.samples=nil end
    end
    if usedComponentHelper then
        helpers[#helpers+1]='---@type fun<P, R>(component: Layercake.CustomComponent<P, R>): fun(props: P): R\nlocal '..componentHelper..'\n'
    end
    if #diffs==0 then return nil end
    diffs[#diffs+1]={start=1,finish=0,text=table.concat(helpers)}
    if #declarations>0 then
        diffs[#diffs+1]={start=#text+1,finish=#text,text='\n'..table.concat(declarations,'\n')..'\n'}
    end
    return diffs
end
