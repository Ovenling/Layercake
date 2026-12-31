
-- Sample the authored timeline, never the previous rendered frame. A finite
-- trailing window keeps interrupted background transitions continuous and
-- makes independent, sequential, and backward renders agree.
local incremental=require("layercake.incremental")
return function(reactive, bindingContext, bindings, owners, scopes)
    local nodes = setmetatable({}, {__mode="k"})
    local relevant = {
        selector=true, ["selector-start"]=true, ["selector-end"]=true,
        ["selector-offset"]=true, ["selector-smoothness"]=true,
        ["animate-background-radius"]=true, ["animate-background-padding-x"]=true,
        ["animate-background-padding-y"]=true, ["animate-background-color"]=true,
        ["selector-background-transition"]=true, ["selector-background-duration"]=true,
    }
    local generated = setmetatable({}, {__mode="k"})
    local schedules = setmetatable({}, {__mode="k"})
    local fields = {"selector", "selector-start", "selector-end", "selector-offset"}
    local function same(a, b)
        for _, key in ipairs(fields) do if a[key] ~= b[key] then return false end end
        return true
    end
    local function finite(value, name, nonnegative)
        assert(type(value)=="number" and value==value and math.abs(value)<math.huge and
               (not nonnegative or value>=0), name.." must be finite"..
               (nonnegative and " and non-negative" or ""))
        return value
    end
    local function prepare(node, value)
        if type(value)~="table" or reactive.is(value) then
            incremental.write(node,"selector-cycle",nil)
            return value
        end
        local function timestamp(time)
            if type(time)=="table" then time=time.seconds end
            return finite(time,"selector timestamp",true)
        end
        local events, count, maximum, sequential = {}, 0, 0, true
        for unit, times in pairs(value) do
            assert(type(unit)=="number" and unit>=0 and unit<math.huge and unit==math.floor(unit),
                   "selector schedule unit keys must be non-negative integers")
            count=count+1; maximum=math.max(maximum,unit)
            local single=type(times)~="table" or times.seconds~=nil
            sequential=sequential and unit>0 and single
            if single then events[#events+1]={at=timestamp(times),unit=unit}
            else
                local length, last = 0, 0
                for index, time in pairs(times) do
                    assert(type(index)=="number" and index>0 and index<math.huge and index==math.floor(index),
                           "selector timestamp lists must be dense arrays")
                    length=length+1; last=math.max(last,index)
                    events[#events+1]={at=timestamp(time),unit=unit}
                end
                assert(length>0 and length==last,"selector timestamp lists must be non-empty dense arrays")
            end
        end
        sequential=sequential and count>0 and count==maximum
        if sequential then
            for index=2,count do
                assert(timestamp(value[index])>timestamp(value[index-1]),
                       "selector timestamp sequences must increase strictly")
            end
        end
        table.sort(events,function(a,b) return a.at<b.at or a.at==b.at and a.unit<b.unit end)
        local unique={}
        for _,event in ipairs(events) do
            local previous=unique[#unique]
            assert(not previous or previous.at~=event.at or previous.unit==event.unit,
                   "selector schedule cannot select different units at the same timestamp")
            if not previous or previous.at~=event.at then unique[#unique+1]=event end
        end
        local source=reactive.api.derived(function(ctx)
            local low,high=1,#unique
            while low<=high do
                local middle=(low+high)//2
                if unique[middle].at<=ctx.time then low=middle+1 else high=middle-1 end
            end
            return high>0 and unique[high].unit or 0
        end)
        schedules[source]=unique
        incremental.write(node,"selector-cycle",sequential and true or nil)
        return source
    end
    local function clear(node)
        if generated[node] then incremental.write(node,"selector-background-samples",nil) end
        generated[node]=nil
    end
    local function updateNode(node)
        local props, authored = node.props, bindings[node] or {}
        if props.selector~=nil then finite(props.selector, "selector", true) end
        for _, key in ipairs({"selector-start", "selector-end", "selector-offset", "selector-smoothness"}) do
            if props[key]~=nil then finite(props[key], key) end
        end
        for _, key in ipairs({"animate-background-radius", "animate-background-padding-x", "animate-background-padding-y"}) do
            if props[key]~=nil then finite(props[key], key, true) end
        end
        local mode = props["selector-background-transition"] or "fade"
        assert(mode=="fade" or mode=="move", "selector_background_transition must be 'fade' or 'move'")
        local duration = props["selector-background-duration"]
        if type(duration)=="table" then duration=duration.seconds end
        duration=finite(duration or .18, "selector_background_duration", true)
        if props["selector-background-duration"]~=nil then incremental.write(node,"selector-background-duration",duration) end
        local dynamic=false
        for _, key in ipairs(fields) do dynamic=dynamic or reactive.contains(authored[key]) end
        if not dynamic or duration==0 or not props["animate-background-color"] or
           props["animate-background-color"]=="transparent" then clear(node); return end

        local base = bindingContext(node)
        local finish, start = base.time, base.time-duration
        local function sample(time)
            local ctx={}
            for key,value in pairs(base) do ctx[key]=value end
            ctx.time=math.max(0,time)
            ctx.frame=ctx.time*ctx.fps
            ctx.global_time=(base.global_time or base.time)+(ctx.time-base.time)
            ctx.global_frame=ctx.global_time*ctx.fps
            return reactive.with_context(ctx, function()
                local result={}
                for _, key in ipairs(fields) do
                    local source=authored[key]
                    if source==nil then source=props[key] end
                    result[key]=source~=nil and reactive.resolve(source) or nil
                    if result[key]~=nil then finite(result[key], key, key=="selector") end
                end
                return result
            end)
        end
        local function kernel(time)
            local u=math.max(0,math.min(1,(time-start)/duration))
            return u*u*(3-2*u)
        end
        local samples={}
        local function add(selection, a, b)
            local weight=kernel(b)-kernel(a)
            if weight<=1e-10 then return end
            for _, prior in ipairs(samples) do
                if same(prior,selection) then prior.weight=prior.weight+weight; return end
            end
            local entry={weight=weight}
            for _, key in ipairs(fields) do entry[key]=selection[key] end
            samples[#samples+1]=entry
        end
        -- At most one frame per probe, with a bounded cost for long durations.
        -- Refine discrete boundaries so sub-frame scheduled word timestamps
        -- retain their exact easing phase at a rendered frame.
        local steps=math.max(1,math.min(256,math.ceil(duration*base.fps)))
        local probes={}
        for index=1,steps do probes[#probes+1]=start+duration*index/steps end
        for _,time in ipairs(reactive.schedule_boundaries(base,start,finish)) do
            probes[#probes+1]=time
        end
        for _,event in ipairs(schedules[authored.selector] or {}) do
            if event.at>start and event.at<finish then probes[#probes+1]=event.at end
        end
        table.sort(probes)
        local a, left = start, sample(start)
        for _,b in ipairs(probes) do
          if b>a+1e-12 then
            local right=sample(b)
            if same(left,right) then add(left,a,b)
            else
                local low,high=a,b
                for _=1,20 do
                    local middle=(low+high)/2
                    if same(left,sample(middle)) then low=middle else high=middle end
                end
                add(left,a,high)
                add(right,high,b)
            end
            a,left=b,right
          end
        end
        local current=sample(finish)
        incremental.write(node,"selector-background-samples",(#samples==1 and same(samples[1],current)) and {} or samples)
        generated[node]=true
    end
    return {
        prepare=prepare,
        unset=function(node) incremental.write(node,"selector-cycle",nil) end,
        register=function(node)
            if node.type=="Text" then
                if not owners[node] or not owners[node].incremental then nodes[node]=true
                else for key in pairs(node.props) do if relevant[key] then nodes[node]=true;break end end end
            end
        end,
        touch=function(node,key)
            if node.type=="Text" and relevant[key] then nodes[node]=true end
        end,
        update=function(owner)
            for node in pairs(nodes) do
                if owners[node]==owner then
                    if not scopes[node] or scopes[node].active then updateNode(node)
                    else clear(node) end
                end
            end
        end,
    }
end
