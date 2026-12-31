
local R, API, Value = {}, {}, {}
local storage = setmetatable({}, {__mode="k"})
local sampled
local scheduledSample, compileSchedule
local context = {}
local busy = setmetatable({}, {__mode="k"})
local function finite(v, name)
    assert(type(v)=="number" and v==v and math.abs(v)<math.huge,
           (name or "value").." must be finite")
    return v
end
function R.is(value) return getmetatable(value)==Value end
function R.with_context(ctx, fn)
    local previous = context
    context = ctx
    local result = table.pack(pcall(fn))
    context = previous
    if not result[1] then error(result[2], 0) end
    return table.unpack(result, 2, result.n)
end
-- Each composition owns its timeline values. Global cells are adopted
-- on first use; they cannot leak into another composition in the same Lua VM.
local function clone(value, seen)
    if type(value)~="table" or R.is(value) or (R.is_cue and R.is_cue(value)) then return value end
    seen=seen or {}; if seen[value] then return seen[value] end
    local result={}; seen[value]=result
    for k,v in pairs(value) do result[k]=clone(v,seen) end
    return result
end
local function register(value, data, owner)
    if not owner then return end
    owner.state_cells=owner.state_cells or setmetatable({}, {__mode="k"})
    owner.state_cells[value]=data
end
local function access(self)
    local data=storage[self]
    local owner=context.state_owner
    if data.global and owner then
        assert(not data.owner or data.owner==owner, "global state belongs to another composition")
        data.owner=owner; data.scope=owner; register(self,data,owner)
    end
    if data.owner then
        assert(owner==data.owner, "state belongs to another composition or is being read outside scene evaluation")
        if not data.global then
            local scope=context.state_scope
            while scope and scope~=data.scope do
                scope=scope.parent or (scope~=owner and owner or nil)
            end
            assert(scope==data.scope,
                   "state belongs to another scene; use Layercake.state.global for shared values")
        end
    end
    return data
end
local function ownerContext(data)
    if context.state_scope==data.scope then return context end
    local ctx={}; for k,v in pairs(context) do ctx[k]=v end
    local function clock(scope)
        if data.owner.videoSetup then
            return 0,scope==data.owner and data.owner.context.duration or scope.duration
        end
        if scope==data.owner then return ctx.global_time or ctx.time, ctx.duration end
        local parentTime=clock(scope.parent or data.owner)
        local time=parentTime-scope.time_origin
        if scope.hold_start~=nil then time=math.max(scope.hold_start,time) end
        if scope.hold_end~=nil then time=math.min(scope.hold_end,time) end
        return time,scope.duration
    end
    ctx.time,ctx.duration=clock(data.scope)
    if data.scope==data.owner then ctx.duration=data.owner.context.duration end
    ctx.frame=ctx.time*ctx.fps
    ctx.state_scope=data.scope
    return ctx
end
R.copy=clone
local function requireScene()
    assert(context.state_owner,
           "local state requires scene setup or evaluation; use Layercake.state.global outside setup")
end
function Value:get()
    assert(not busy[self], "cyclic Layercake.state dependency")
    busy[self] = true
    local ok, result = pcall(function()
        local value
        local data = access(self)
        if data.sample then
            if data.owner and context.state_scope~=data.scope then
                value=R.with_context(ownerContext(data), function() return data.sample(context) end)
            else value=data.sample(context) end
        elseif data.schedule and not data.owner.videoSetup then
            value=scheduledSample(data,ownerContext(data))
        else value=data.value end
        return R.resolve(value)
    end)
    busy[self] = nil
    if not ok then error(result, 0) end
    return result
end
sampled = function(fn)
    local value = setmetatable({}, Value)
    storage[value] = {sample=fn,owner=context.state_owner,scope=context.state_scope}
    return value
end
Value.__index = function(self, key)
    local method = rawget(Value, key)
    if method ~= nil then return method end
    return sampled(function()
        local value = self:get()
        assert(type(value)=="table", "reactive field access requires a table value")
        return value[key]
    end)
end
Value.__call = function(self, ...)
    local count = select("#", ...)
    assert(count<=1, "Layercake.state call expects zero or one argument")
    if count==0 then return self:get() end
    return self:set(...)
end
Value.__tostring = function(self) return tostring(self:get()) end
Value.__len = function(self) return sampled(function() return #self:get() end) end
function R.resolve(value, seen)
    if R.is(value) then return value:get() end
    if type(value)=="number" then return finite(value) end
    if type(value)~="table" then return value end
    seen = seen or {}
    assert(not seen[value], "cyclic table in reactive property")
    seen[value] = true
    local result = {}
    for k,v in pairs(value) do result[k]=R.resolve(v, seen) end
    seen[value] = nil
    return result
end
function R.contains(value, seen)
    if R.is(value) then return true end
    if type(value)~="table" then return false end
    seen = seen or {}
    if seen[value] then return false end
    seen[value] = true
    for _,v in pairs(value) do if R.contains(v,seen) then return true end end
    return false
end
local function cell(value, global)
    if context.state_owner then
        assert(context.state_owner.videoSetup, "state must be created during setup or at module scope (global only)")
    end
    if not global then
        requireScene()
    end
    assert(value~=nil, "Layercake.state requires an initial value")
    assert(not R.contains(value), "Layercake.state requires a concrete initial value")
    R.resolve(value)
    local result=setmetatable({},Value)
    local data={value=clone(value),global=global,
                owner=context.state_owner,scope=context.state_scope}
    storage[result]=data; register(result,data,data.owner)
    return result
end
setmetatable(API, {__call=function(_,value) return cell(value,false) end})
function API.global(value) return cell(value,true) end
function API.derived(fn)
    requireScene()
    assert(type(fn)=="function", "Layercake.state.derived requires a function")
    return sampled(fn)
end
function Value:map(fn)
    assert(type(fn)=="function", "Layercake.state:map requires a function")
    return sampled(function(ctx) return fn(self:get(), ctx) end)
end
local function binary(fn)
    return function(a,b)
        return sampled(function() return fn(R.resolve(a), R.resolve(b)) end)
    end
end
Value.__add=binary(function(a,b) return a+b end)
Value.__sub=binary(function(a,b) return a-b end)
Value.__mul=binary(function(a,b) return a*b end)
Value.__div=binary(function(a,b) return a/b end)
Value.__concat=binary(function(a,b) return a..b end)
Value.__pow=binary(function(a,b) return a^b end)
Value.__mod=binary(function(a,b) return a%b end)
Value.__idiv=binary(function(a,b) return a//b end)
Value.__unm=function(a) return sampled(function() return -a:get() end) end

function R.seconds(n) return {seconds=finite(n, "seconds")} end
local Cue = {}
local cues = setmetatable({}, {__mode="k"})
function R.is_cue(value) return getmetatable(value)==Cue end
local function seconds(value, ctx, fallback)
    if value==nil then value=fallback end
    if R.is_cue(value) then return R.cue_time(value,ctx) end
    if type(value)=="table" then
        assert(value.seconds~=nil, "timing expects a scene fraction or Layercake.seconds(n)")
        return finite(value.seconds, "seconds")
    end
    value=finite(value, "scene fraction")
    if value==0 then return 0 end
    assert(ctx.duration and ctx.duration>0,
           "relative Layercake.state timing needs a scene duration; set duration_in_frames or use Layercake.seconds")
    return value*ctx.duration
end
R.timing=seconds
local function scopeOffset(scope, owner)
    local offset=0
    while scope and scope~=owner do
        offset=offset+scope.time_origin
        scope=scope.parent
    end
    return offset
end
-- Cue references retain their scene clock. Resolving into another scene uses
-- timeline offsets, rather than changing the cue's local time or duration.
function R.cue_time(cue, ctx)
    local data=assert(cues[cue], "expected a Layercake cue")
    assert(data.owner==ctx.state_owner, "cue belongs to another composition")
    assert(not busy[cue], "cyclic cue dependency")
    busy[cue]=true
    local ok,result=pcall(function()
        local source={}
        for k,v in pairs(ctx) do source[k]=v end
        source.state_scope=data.scope
        source.duration=data.scope==data.owner and data.owner.context.duration or data.scope.duration
        local at=type(data.at)=="function" and data.at(source) or seconds(data.at,source,0)
        return finite(at,"cue time")+scopeOffset(data.scope,data.owner)-scopeOffset(ctx.state_scope,data.owner)
    end)
    busy[cue]=nil
    if not ok then error(result,0) end
    return result
end
function R.cue(owner, scope, at)
    local cue=setmetatable({},Cue)
    cues[cue]={owner=owner,scope=scope or owner,at=at}
    return cue
end
function R.setup_only(owner, label)
    assert(owner and owner.videoSetup, label.." must be declared during scene setup")
end
local function ease(p, name)
    if not name or name=="linear" then return p end
    local fn=type(name)=="function" and name or Layercake.animation.easing[name]
    assert(type(fn)=="function", "unknown Layercake.state easing")
    return fn(p)
end
-- Nonzero-duration changes interpolate numeric values with matching shapes.
-- Instant changes may replace any concrete value, including its type/shape.
local function numeric(value)
    if type(value)=="number" then return finite(value,"animated state value") end
    assert(type(value)=="table" and next(value)~=nil,
           "animated state values must be finite numbers or nonempty numeric tables")
    for _,component in pairs(value) do numeric(component) end
end
local function sameShape(a,b)
    assert(type(a)==type(b), "animated state target must preserve the value's shape")
    if type(a)=="table" then
        for key,value in pairs(a) do
            assert(b[key]~=nil, "animated state target must preserve the value's shape")
            sameShape(value,b[key])
        end
        for key in pairs(b) do
            assert(a[key]~=nil, "animated state target must preserve the value's shape")
        end
    end
end
local function mixValues(a,b,p)
    if type(a)=="number" then return a+(b-a)*p end
    local result={}
    for key,value in pairs(a) do result[key]=mixValues(value,b[key],p) end
    return result
end
-- Scheduled setters compile interruption points once per timing format. No
-- previous frame is needed: a seek finds the last segment by binary search.
local function segmentSample(segment,time)
    if segment.duration==0 or time>=segment.at+segment.duration then return segment.to end
    if time<=segment.at then return segment.from end
    return mixValues(segment.from,segment.to,ease((time-segment.at)/segment.duration,segment.easing))
end
compileSchedule=function(data,ctx)
    local schedule=data.schedule
    if schedule.compiled and schedule.duration==ctx.duration and schedule.fps==ctx.fps and schedule.root_duration==data.owner.context.duration then
        return schedule.compiled
    end
    local segments={}
    for index,event in ipairs(schedule.events) do
        local at=seconds(event.cue or event.at,ctx,0)
        local duration=seconds(event.duration,ctx,0)
        assert(at>=0, "scheduled state start must be non-negative in its owning scene")
        assert(duration>=0, "scheduled state duration must be non-negative")
        segments[index]={at=at,duration=duration,to=event.to,easing=event.easing,order=index}
    end
    table.sort(segments,function(a,b) return a.at<b.at or a.at==b.at and a.order<b.order end)
    for index,segment in ipairs(segments) do
        if index==1 then segment.from=schedule.base
        else segment.from=segmentSample(segments[index-1],segment.at) end
        if segment.duration>0 then
            numeric(segment.from);numeric(segment.to);sameShape(segment.from,segment.to)
        end
    end
    schedule.compiled,schedule.duration,schedule.fps,schedule.root_duration=segments,ctx.duration,ctx.fps,data.owner.context.duration
    return segments
end
scheduledSample=function(data,ctx)
    local segments=compileSchedule(data,ctx)
    local lo,hi=1,#segments
    while lo<=hi do
        local middle=(lo+hi)//2
        if segments[middle].at<=ctx.time then lo=middle+1 else hi=middle-1 end
    end
    if hi==0 then return data.schedule.base end
    return segmentSample(segments[hi],ctx.time)
end
function Value:set(options, ...)
    local data=access(self)
    assert(not data.sample, "derived Layercake.state values are read-only")
    R.setup_only(data.owner,"state :set")
    assert(select("#",...)==0 and type(options)=="table" and not R.is(options),
           "state :set requires one change table with a value and at or cue")
    for key in pairs(options) do
        assert(key==1 or key=="value" or key=="at" or key=="cue" or key=="duration" or key=="easing",
               "unknown state change option: "..tostring(key))
    end
    local positional,named=rawget(options,1),rawget(options,"value")
    assert((positional~=nil)~=(named~=nil), "state :set requires one positional value or value, not both")
    local value=positional
    if value==nil then value=named end
    assert((options.at~=nil)~=(options.cue~=nil), "state :set requires exactly one of at or cue")
    if options.cue~=nil then assert(R.is_cue(options.cue), "cue must be a Layercake cue") end
    assert(not R.contains(value), "state change value must be concrete; use a derived value for reactive calculations")
    R.resolve(value)
    local easing=options.easing
    if easing==nil then easing="out_cubic" end
    assert(type(easing)=="function" or
           (type(easing)=="string" and type(Layercake.animation.easing[easing])=="function"),
           "unknown state change easing")
    local event={at=clone(options.at),cue=options.cue,to=clone(value),
                 duration=clone(options.duration==nil and 0 or options.duration),easing=easing}
    local ctx=ownerContext(data)
    assert(seconds(event.cue or event.at,ctx,0)>=0, "state change start must be non-negative in its owning scene")
    local duration=seconds(event.duration,ctx,0)
    assert(duration>=0, "state change duration must be non-negative")
    if duration>0 then numeric(value) end
    data.schedule=data.schedule or {base=data.value,events={}}
    data.schedule.events[#data.schedule.events+1]=event
    data.schedule.compiled=nil
    return self
end
function R.finish_setup(owner)
    R.with_context(owner.context,function()
        for _,data in pairs(owner.state_cells or {}) do
            if data.schedule then compileSchedule(data,ownerContext(data)) end
        end
    end)
end
-- Internal timeline consumers can split their sampling window at every
-- scheduled boundary, including changes too short to appear at a frame probe.
function R.schedule_boundaries(ctx, first, last)
    return R.with_context(ctx, function()
        local result={}
        for _,data in pairs(ctx.state_owner.state_cells or {}) do
            if data.schedule then
                local localContext=ownerContext(data)
                local offset=ctx.time-localContext.time
                for _,segment in ipairs(compileSchedule(data,localContext)) do
                    for _,time in ipairs({segment.at+offset,segment.at+segment.duration+offset}) do
                        if time>first and time<last then result[#result+1]=time end
                    end
                end
            end
        end
        return result
    end)
end
local function options(from, to, duration)
    if type(from)=="table" and not R.is(from) then return from end
    return {from=from, to=to, duration=duration}
end
local function interpolate(o, p)
    local a,b=R.resolve(o.from or 0), R.resolve(o.to or 1)
    return a+(b-a)*p
end
local function progress(ctx, o)
    local duration=seconds(o.duration, ctx, 0.2)
    assert(duration>=0, "Layercake.state duration must be non-negative")
    local elapsed=ctx.time-seconds(o.at,ctx,0)
    if duration==0 then return elapsed>=0 and 1 or 0 end
    return math.max(0,math.min(1,elapsed/duration))
end
local function cycle(ctx,o)
    local period=seconds(o.period or o.duration,ctx,0.2)
    assert(period>0, "Layercake.state period must be positive")
    return (math.max(0,ctx.time-seconds(o.at,ctx,0))/period + finite(o.phase or 0,"phase"))%1
end
function API.time() requireScene(); return sampled(function(ctx) return ctx.time end) end
function API.progress(o) requireScene();
    o=o or {}
    if o.duration==nil then
        local copy={}; for k,v in pairs(o) do copy[k]=v end
        copy.duration=1; o=copy
    end
    return sampled(function(ctx) return ease(progress(ctx,o),o.easing) end)
end
function API.tween(from,to,duration) requireScene();
    local o=options(from,to,duration)
    return sampled(function(ctx) return interpolate(o,ease(progress(ctx,o),o.easing)) end)
end
function API.ping_pong(from,to,period) requireScene();
    local o=options(from,to,period)
    return sampled(function(ctx)
        local p=cycle(ctx,o)
        return interpolate(o,ease(1-math.abs(p*2-1),o.easing))
    end)
end
API.bounce=API.ping_pong
function API.bump(from,to,duration) requireScene();
    local o=options(from,to,duration)
    return sampled(function(ctx)
        local p=progress(ctx,o)
        local amount=o.easing and ease(1-math.abs(p*2-1),o.easing) or math.sin(p*math.pi)
        return interpolate(o,amount)
    end)
end
function API.noise(o) requireScene();
    o=o or {}
    return sampled(function(ctx)
        return R.resolve(o.center or 0)+R.resolve(o.amplitude or 1)*
               Layercake.math.noise(ctx.time, {seed=o.seed or "state",
                   frequency=o.frequency or 1,octaves=o.octaves or 2})
    end)
end
function API.oscillate(o) requireScene();
    o=o or {}
    return sampled(function(ctx)
        local p=math.sin(cycle(ctx,o)*math.pi*2)
        if o.center~=nil or o.amplitude~=nil then
            return R.resolve(o.center or 0)+R.resolve(o.amplitude or 1)*p
        end
        return interpolate(o,(p+1)*0.5)
    end)
end
function API.ramp(o) requireScene();
    o=o or {}
    return sampled(function(ctx)
        return R.resolve(o.from or 0)+
               math.max(0,ctx.time-seconds(o.at,ctx,0))*R.resolve(o.rate or 1)
    end)
end
function API.pulse(o) requireScene();
    o=o or {}
    local duty=finite(o.duty or 0.5,"duty")
    assert(duty>=0 and duty<=1,"duty must be between 0 and 1")
    return sampled(function(ctx) return interpolate(o,cycle(ctx,o)<duty and 1 or 0) end)
end
R.api=API
return R
