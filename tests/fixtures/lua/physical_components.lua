local M,C=Layercake,Layercake.components
local function prop(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b)return math.abs(a-b)<.001 end
local animated={}
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 local names={'camera_aperture'}
 for _,name in ipairs(names)do assert(type(C[name])=='function',name..' physical component is missing')end
 for _,name in ipairs(names)do
  local c=C[name](scene,{x=1000});assert(c.root.type=='Group' and type(c.set_state)=='function',name..' defaults must work')
  for _,patch in ipairs{{width=0},{height=0},{width=0/0}}do assert(not pcall(function()c:set_state(patch)end),'fixed dimensions must reject patches')end
 end
 local function fitted(node)
  local measured=M.text.measure_text(prop(node,'text'),{width=100000,font_family=prop(node,'font_family'),font_size=prop(node,'font_size'),font_weight=prop(node,'font_weight'),line_height=prop(node,'line_height'),wrap='none'})
  assert(measured.width<=prop(node,'width')+.01,'physical text must be measured to fit its assigned width')
  assert(measured.height<=prop(node,'height')+.01,'physical text must fit its assigned height')
 end
 local long=string.rep('W',100)..' / 日本語 КИРИЛЛИЦА'
 for _,name in ipairs(names)do
  local fittedComponent=C[name](scene,{x=1000,width=180,height=180,label=long})
  fitted(fittedComponent.parts.label)
  assert(fittedComponent.parts.label_clip and prop(fittedComponent.parts.label_clip,'x')>=0 and prop(fittedComponent.parts.label_clip,'x')+prop(fittedComponent.parts.label_clip,'width')<=180,'caption clip must remain within the fixed component')
  local oldText=prop(fittedComponent.parts.label,'text')
  for _,bad in ipairs{'\255',string.rep('a',65537)}do
   local before=#scene.children
   assert(not pcall(function()C[name](scene,{label=bad})end),'invalid text must reject before allocation')
   assert(#scene.children==before,'invalid text must not allocate a component')
   assert(not pcall(function()fittedComponent:set_state{label=bad}end),'invalid text patch must fail atomically')
   assert(prop(fittedComponent.parts.label,'text')==oldText,'invalid text must preserve previous fitted text')
  end
 end
 local options={x=1000,blades=8}
 local fixed=C.camera_aperture(scene,options);options.blades=9
 assert(not pcall(function()fixed:set_state{blades=9}end),'caller option mutation must not bypass fixed blade count')
 fixed:set_state{label='STILL VALID'}
 assert(prop(fixed.parts.label,'text')=='STILL VALID','caller mutation must not poison later valid updates')
 local iris=C.camera_aperture(scene,{x=1000,opening=0,blades=8,show_outline=true})
 assert(prop(iris.parts.aperture_outline,'data')=='','closed iris must have zero aperture')
 iris:set_state{opening=1};local full=prop(iris.parts.aperture_outline,'data');assert(full~='','open iris must expose polygonal aperture')
 local points={};for value in full:gmatch('[-%d.]+')do points[#points+1]=tonumber(value)end
 assert(#points==16,'eight iris blades must bound an eight-sided opening')
 iris:set_state{opening=.5};assert(prop(iris.parts.aperture_outline,'data')~=full,'iris opening must affect actual blade geometry')
 for _,args in ipairs{{name='camera_aperture',blades=2},{name='camera_aperture',opening=0/0},{name='camera_aperture',blade_color=false}}do
  local before=#scene.children;assert(not pcall(function()C[args.name](scene,args)end),'invalid mechanics must reject');assert(#scene.children==before,'invalid mechanics must not attach stray nodes')
 end
 for _,name in ipairs(names)do
  local o={x=M.state.time()*2+1000,opacity=.7}
  o.opening=M.state.derived(function(ctx)return .5+.45*math.sin(ctx.time)end)
  animated[#animated+1]=C[name](scene,o)
 end
end}
local original=demo.render
function demo.render(frame,props,format)
 local tree=original(frame,props,format);local time=frame/(format.fps or 30)
 for _,c in ipairs(animated)do assert(near(c.root.props.x,1000+time*2) and c.root.props.opacity==.7,'physical component root must remain reactive')end
 return tree
end
return demo
