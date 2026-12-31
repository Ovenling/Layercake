local M=Layercake
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function get(n)return n:_property_value('effects')[1].params end
local node,mode,count,direction
local demo=M.composition{width=640,height=420,fps=60,duration_in_frames=240,setup=function(scene)
 assert(type(M.fx.chains)=='function','chains constructor is missing')
 local fx=M.fx.chains{}
 assert(fx.type=='chains','wrong effect type')
 assert(fx.params.animation==0 and fx.params.chain_count==4 and fx.params.link_size==28,'wrong defaults')
 near(fx.params.duration,3);near(fx.params.rust,.7)
 assert(fx.params.disappear_direction==0,'wrong disappearance direction default')
 assert(M.fx.chains{disappear_direction='forwards'}.params.disappear_direction==1,'forwards not normalized')
 for name,id in pairs{appear=0,disappear=1,static=2}do assert(M.fx.chains{animation=name}.params.animation==id,'mode not normalized')end
 for _,bad in ipairs{{animation='loop'},{animation=3},{animation=false},{duration=0},{duration=-1},
  {chain_count=0},{chain_count=17},{chain_count=2.5},{seed=-1},{seed=65536},{seed=1.1},
  {link_size=0/0},{color='invalid'},{roughnes=.2},{disappear_direction='sideways'},{disappear_direction=2}}do assert(not pcall(M.fx.chains,bad),'bad chains option accepted')end
 mode=M.state.derived(function(ctx)return ctx.time<1 and'appear'or ctx.time<2 and'disappear'or'static'end)
 direction=M.state.derived(function(ctx)return ctx.time<1 and 'backwards' or 'forwards' end)
 count=M.state.derived(function(ctx)return ctx.time<1 and 2 or 4 end)
 node=scene.add:rectangle{width=300,height=200,fill='#447799',effects={M.fx.chains{animation=mode,chain_count=count,disappear_direction=direction}}}
 node:set_effect_params(1,{animation='static',chain_count=5,color='#123456'})
 local before=get(node)
 assert(before.animation==2 and before.chain_count==5 and before.color=='#123456','effect patch ignored')
 assert(not pcall(function()node:set_effect_params(1,{duration=0,color='#ffffff'})end),'invalid effect patch accepted')
 local after=get(node);assert(after.animation==before.animation and after.chain_count==before.chain_count and after.color==before.color,'invalid patch changed effect')
 node:set_effect_params(1,{animation=mode,chain_count=count,disappear_direction=direction})
end}
local render=demo.render
function demo.render(frame,...)
 local result=render(frame,...);local p=get(node)
 assert(p.animation==(frame<60 and 0 or frame<120 and 1 or 2),'reactive mode is stale')
 assert(p.disappear_direction==(frame<60 and 0 or 1),'reactive disappearance direction is stale')
 assert(p.chain_count==(frame<60 and 2 or 4),'reactive count is stale')
 return result
end
return demo
