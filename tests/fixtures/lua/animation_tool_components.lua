local M,C=Layercake --[[@as Layercake.FixtureApi]],Layercake.components
local bezier,ease,gapCase
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b,k)assert(math.abs(a-b)<.002,k..': '..tostring(a)..' / '..tostring(b))end
local function path(n)local data=get(n,'data');return type(data)=='string' and M._path_from_svg(data) or data end
local function clearLabels(c)
 local boxes={}
 for _,handle in ipairs(c.parts.handles)do local label=handle.label
  local m=M.text.measure_text(get(label,'text'),{width=100000,font_size=get(label,'font_size'),font_family=get(label,'font_family'),font_weight=get(label,'font_weight'),wrap='none'})
  boxes[#boxes+1]={x=get(label,'x')+(get(label,'width')-m.width)/2,y=get(label,'y')+(get(label,'height')-m.height)/2,width=m.width,height=m.height}
  assert(get(label,'background_color')==nil or get(label,'background_color')=='#00000000','label gap uses an opaque overlay')
 end
 local nodes={c.parts.control,c.parts.curve};for _,n in ipairs(c.parts.grid)do nodes[#nodes+1]=n end
 for _,n in ipairs(nodes)do local source=path(n);near(source:length(),M.geometry._path_rect_gaps(source,boxes):length(),'geometry crosses a measured handle label')end
end
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 local p=M.state.derived(function(ctx)return math.min(1,ctx.time/3)end)
 for _,name in ipairs{'bezier_editor','easing_graph'}do
  assert(type(C[name])=='function','missing animation tool: '..name)
  local c=C[name](scene,{x=8000})
  for _,bad in ipairs{{width=0},{font_size=10.2},{color='bad color'},{progress=2},{x='bad'},{y=false},{opacity=2}}do
   local before=#scene.children;assert(not pcall(function()C[name](scene,bad)end),'accepted malformed '..name)
   assert(#scene.children==before,'invalid builder allocated native root')
  end
  for _,bad in ipairs{{width=601},{font_weight=0},{color='bad color'},{progress=-1}}do assert(not pcall(function()c:set_state(bad)end),'accepted malformed patch '..name)end
 end
 local beforeTheme=#scene.children
 assert(not pcall(function()C.with_theme{font_family=12}.bezier_editor(scene,{font_family='DejaVu Sans'})end),'invalid theme font bypassed prevalidation')
 assert(#scene.children==beforeTheme,'invalid theme attached native root')
 bezier=C.bezier_editor(scene,{width=600,height=340,progress=p,points={{x=0,y=0},{x=0,y=1},{x=1,y=1},{x=1,y=0}}})
 ease=C.easing_graph(scene,{x=8000,width=600,height=340,curve='out_back',progress=p})
 -- The showcase's P1 used to be crossed by its incoming control line.
 gapCase=C.bezier_editor(scene,{x=8000,width=600,height=340,font_size=22,surface_color='#00202e40',progress=p,
  points={{x=0,y=0},{x=M.state.derived(function(ctx)return .1+.25*math.sin(ctx.time)^2 end),y=.92},{x=.8,y=.06},{x=1,y=1}}})
 clearLabels(gapCase)
 local before=#scene.children
 for _,bad in ipairs{{curve='bogus'},{curve=4}}do assert(not pcall(function()C.easing_graph(scene,bad)end))end
 assert(#scene.children==before,'invalid curve allocated root')
 assert(not pcall(function()bezier:set_state{points={{x=0,y=0},{x=0,y=1},{x=1,y=1},{x=0/0,y=0}}}end))
 assert(not pcall(function()C.bezier_editor(scene,{points=false})end),'false points used defaults')
 assert(not pcall(function()C.bezier_editor(scene,{points={[1]={x=0,y=0},[2]={x=0,y=1},[4]={x=1,y=0},[5]={x=1,y=1}}})end),'sparse points accepted')
 local weighted=C.bezier_editor(scene,{x=8000,font_weight=800})
 assert(get(weighted.parts.title,'font_weight')==800 and get(weighted.parts.readout,'font_weight')==800,'font weight was ignored')
 weighted:set_state{x=8100,y=12,opacity=.4}
 near(get(weighted.root,'x'),8100,'root x patch');near(get(weighted.root,'opacity'),.4,'root opacity patch')
 assert(not pcall(function()weighted:set_state{x='bad',opacity=.8}end),'invalid placement patch accepted')
 near(get(weighted.root,'x'),8100,'root x rollback');near(get(weighted.root,'opacity'),.4,'root opacity rollback')
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition);local p=math.min(1,frame/90)
 local bx=3*(1-p)*p*p+p*p*p;local by=3*(1-p)*(1-p)*p+3*(1-p)*p*p
 near(get(bezier.parts.marker,'x')+5,600*.1+600*.6*bx,'cubic x')
 near(get(bezier.parts.marker,'y')+5,340*.84-340*.66*by,'cubic y')
 assert(get(bezier.parts.readout,'text'):find(('%.2f'):format(bx),1,true),'missing evaluated cubic coordinate')
 assert(get(ease.parts.readout,'text'):find(('%.3f'):format(M.animation.easing.out_back(p)),1,true),'wrong easing value')
 clearLabels(gapCase)
 return tree
end
return demo
