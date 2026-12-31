
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local P=setmetatable({},{__index=U})
function P.smooth(p)p=U.clamp(p);return p*p*(3-2*p)end
function P.elapsed(s,ctx,defaultDuration,defaultAt)
 local duration=U.number(s.duration,'duration',defaultDuration or 4,.001,86400)
 local at=U.number(s.at,'at',defaultAt or .5,0,86400)
 if s.progress~=nil then return U.number(s.progress,'progress',0,0,1)*duration,duration end
 local time=ctx.time or 0;local delta=time-at
 local tolerance=8*2^-52*math.max(math.abs(time),math.abs(ctx.global_time or time),math.abs(at))
 if math.abs(delta)<=tolerance then delta=0 end
 if math.abs(delta-duration)<=tolerance then delta=duration end
 return U.clamp(delta,0,duration),duration
end
function P.progress(s,ctx,defaultDuration,defaultAt)
 local elapsed,duration=P.elapsed(s,ctx,defaultDuration,defaultAt)
 return elapsed/duration
end
function P.random(seed,index)
 local value=(seed*48271+index*69621+12345)%2147483647
 return ((value*48271)%2147483647)/2147483647
end
function P.build(parent,o,t,...)
 local args=table.pack(...)
 return M._component_in_context(parent,function()
  local c=U.build(parent,o,t,table.unpack(args,1,args.n))
  local setState=c.set_state
  function c:set_state(patch)
   return M._component_in_context(self.root,function()return setState(self,patch)end)
  end
  return c
 end)
end
return P
end
