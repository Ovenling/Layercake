local M,C=Layercake,Layercake.components
local function prop(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b)assert(math.abs(a-b)<1e-5,('%g != %g'):format(a,b))end
return M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 for _,name in ipairs{'gradient_legend','color_wheel'}do
  assert(type(C[name])=='function',name..' missing')
 end
 local layoutProblems={}
 local legend=C.gradient_legend(scene,{x=900,width=400,height=140,min=-10,max=30,value=10,
  stops={{at=0,color='#183a76'},{at=.5,color='#ffffff'},{at=1,color='#bc3348'}}})
 near(prop(legend.parts.marker,'x'),200)
 local before=prop(legend.parts.ramp,'gradient')
 assert(not pcall(function()legend:set_state{stops={{at=0,color='red'},{at=1,color='blue'},{at=.5,color='green'}}}end),'unordered stops reject')
 assert(prop(legend.parts.ramp,'gradient')==before,'invalid stops must roll back')
 for _,value in ipairs{-10,30}do
  legend:set_state{value=value,unit=' °C'}
  local old=prop(legend.parts.value,'text')
  if pcall(function()legend:set_state{unit=string.rep('W',40)}end)then
   layoutProblems[#layoutProblems+1]='unreadable gradient marker accepted at '..value
   legend:set_state{unit=' °C'}
  else assert(prop(legend.parts.value,'text')==old,'unreadable units must roll back')end
  local left=prop(legend.parts.marker,'x')+prop(legend.parts.value,'x')
  assert(left>=0 and left+prop(legend.parts.value,'width')<=400,'endpoint readout box must remain inside the legend')
 end
 assert(#layoutProblems==0,table.concat(layoutProblems,'; '))
 local wheel=C.color_wheel(scene,{width=300,height=320,x=900,hue=0,saturation=0,value=1})
 near(prop(wheel.parts.selector,'x'),150);near(prop(wheel.parts.selector,'y'),140)
 assert(prop(wheel.parts.swatch,'fill')=='#ffffffff','zero saturation must show white at full value')
 wheel:set_state{hue=120,saturation=1,value=1};assert(prop(wheel.parts.swatch,'fill')=='#ff00ff00','HSV hue must produce the authored RGB color')
 for _,name in ipairs{'gradient_legend','color_wheel'}do
  local count=#scene.children
  assert(not pcall(function()C[name](scene,{width=0})end),'invalid dimensions reject before allocation')
  assert(#scene.children==count,'invalid initial control must not attach stray nodes')
 end
 local tick=M.state.derived(function(ctx)return .5+.45*math.sin(ctx.time)end)
 C.gradient_legend(scene,{width=300,height=140,min=0,max=1,value=tick,decimals=2})
 C.color_wheel(scene,{x=330,width=300,height=320,hue=tick*360,saturation=.7,value=1})
end}
