local M=Layercake
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b,message)assert(math.abs(a-b)<1e-5,(message or 'values differ')..': '..tostring(a)..' / '..tostring(b))end
local function reject(scene,fn)
 local count=#scene.children;assert(not pcall(fn),'invalid input accepted');assert(#scene.children==count,'invalid input attached nodes')
end
local function area(data)
 local numbers={};for x in (data or ''):gmatch('[%-%.%d]+')do numbers[#numbers+1]=tonumber(x)end
 local sum=0;for i=1,#numbers,2 do local j=i+2;if j>#numbers then j=1 end;sum=sum+numbers[i]*numbers[j+1]-numbers[j]*numbers[i+1]end
 return math.abs(sum)/2
end
local component,live,nested,reference
local snapshots={}
local demo=M.composition{width=704,height=464,fps=60,duration_in_frames=480,
 inputs={component=M.inputs.enum{choices={'speed_gauge','hourglass','dashed_outline'},default='speed_gauge'}},
 setup=function(scene,inputs)
  component=inputs.component
  assert(type(M.components[component])=='function','missing '..component)
  local themed=scene.add:with_theme{accent='#84d7c0'}
  assert(type(themed[component])=='function' and type(M.add[component])=='function','missing constructor surface')
  local factory=M.components.with_theme{accent='#84d7c0'}
  assert(type(factory[component])=='function','missing themed component factory')
  if component=='speed_gauge'then
   local c=scene.add:speed_gauge{value=120}
   assert(c.root and c.parts and c.layout and c.add and c.set_state,'incomplete gauge handle')
   near(get(c.parts.needle,'rotation'),270,'default needle angle')
   assert(get(c.parts.value,'text')=='120','gauge readout')
   c:set_state{start_angle=180,sweep_angle=180,value=60,decimals=2,unit='mph'}
   near(get(c.parts.needle,'rotation'),225,'custom dial ignored')
   assert(get(c.parts.value,'text')=='60.00' and get(c.parts.unit,'text')=='mph','precision or unit ignored')
   c:set_state{start_angle=0,sweep_angle=-180,value=120};near(get(c.parts.needle,'rotation'),-90,'reverse dial ignored')
   c:set_state{sweep_angle=360,value=240};near(get(c.parts.needle,'rotation'),360)
   assert(get(c.parts.labels[#c.parts.labels],'opacity')==0,'full circle repeats endpoint label')
   local before=get(c.parts.needle,'rotation')
   reject(scene,function()c:set_state{value=241}end);near(get(c.parts.needle,'rotation'),before,'failed patch changed gauge')
   reject(scene,function()c:set_state{major_ticks=12}end)
   c:set_state{ranges={{from=0,to=80,color='#123456'},{from=80,to=160,color='#654321'},{from=160,to=240,color='#abcdef'}}}
   local oldStroke=get(c.parts.ranges[1],'stroke')
   reject(scene,function()c:set_state{ranges=false}end)
   assert(get(c.parts.ranges[1],'stroke')==oldStroke,'invalid ranges patch replaced custom styling')
   for _,bad in ipairs{{value=0/0},{min=10,max=10},{value=-1},{sweep_angle=0},{sweep_angle=361},
    {start_angle=math.huge},{major_ticks=1},{minor_ticks=-1},{decimals=3},{ranges={{from=100,to=40,color='#ff0000'}}},
    {ranges={{from=0,to=300,color='#ff0000'}}},{ranges={{from=0,to=20,colour='#ff0000'}}},{ranges=false},{unknown=true}}do
    reject(scene,function()scene.add:speed_gauge(bad)end)
   end
   for _,domain in ipairs{{min=0,max=1e308,value=1e307,angle=162},{min=-8e307,max=8e307,value=0,angle=270}}do
    local large=scene.add:speed_gauge{min=domain.min,max=domain.max,value=domain.value,x=10000}
    near(get(large.parts.needle,'rotation'),domain.angle,'large finite domain produced a wrong angle')
    for _,range in ipairs(large.parts.ranges)do
     local data=get(range,'data');assert(not data:find('inf')and not data:find('nan'),'nonfinite gauge arc')
    end
   end
   live=scene.add:speed_gauge{value=M.state.derived(function(ctx)return (math.sin(ctx.time)+1)*100 end)}
  elseif component=='hourglass'then
   local c=scene.add:hourglass{progress=0}
   local total=area(get(c.parts.upper_sand,'data'));assert(total>100,'upper reservoir missing')
   near(get(c.parts.stream,'opacity'),0,'stream before start')
   for _,p in ipairs{.1,.25,.5,.75,.9,1}do
    c:set_state{progress=p};local upper,lower=area(get(c.parts.upper_sand,'data')),area(get(c.parts.lower_sand,'data'))
    assert(math.abs(upper+lower-total)<total*.015,'hourglass does not conserve sand')
    assert(math.abs(upper/total-(1-p))<.015,'upper reservoir does not follow progress')
   end
   near(get(c.parts.stream,'opacity'),0,'stream after completion')
   for _,size in ipairs{{400,120},{4096,120},{80,4096}}do
    local shaped=scene.add:hourglass{width=size[1],height=size[2],progress=0,x=10000}
    local capacity=area(get(shaped.parts.upper_sand,'data'))
    for _,p in ipairs{.25,.5,.75,1}do
     shaped:set_state{progress=p}
     local present=area(get(shaped.parts.upper_sand,'data'))+area(get(shaped.parts.lower_sand,'data'))
     assert(math.abs(present-capacity)<capacity*.015,'wide/tall hourglass lost sand')
    end
   end
   local before=get(c.parts.lower_sand,'data')
   reject(scene,function()c:set_state{progress=.2,sand_color='invalid'}end)
   assert(get(c.parts.lower_sand,'data')==before,'failed patch changed sand')
   for _,bad in ipairs{{progress=-.1},{progress=1.1},{duration=0},{duration=math.huge},{at=-1},{unknown=true}}do
    reject(scene,function()scene.add:hourglass(bad)end)
   end
   live=scene.add:hourglass{at=.5,duration=4}
   reference=scene.add:hourglass{progress=M.state.derived(function(ctx)return math.max(0,math.min(1,(ctx.time-.5)/4))end)}
   scene.add:sequence{start=1,duration=7,setup=function(stage)nested=stage.add:hourglass{at=.5,duration=4}end}
  else
   local wrapper=scene.add:dashed_outline{width=400,height=240,children={
    M.add:rectangle{ref='box',x=20,y=20,width=140,height=100,fill='#377fa4'},
    M.add:group{ref='nested',children={M.add:ellipse{ref='disc',x=90,y=50,width=140,height=140,fill='#377fa4'}}}}}
   assert(wrapper.children.box and wrapper.children.nested.children.disc,'wrapper lost nested child refs')
   assert(wrapper.parts.content.children.box==wrapper.children.box,'children not mounted into content')
   assert(wrapper.add and wrapper.set_state and wrapper.layout,'incomplete outline handle')
   wrapper.add:ellipse{ref='appended',x=250,y=30,width=30,height=30,fill='#377fa4'}
   assert(wrapper.children.appended,'appended child bypassed outline content')
   wrapper:set_state{speed=-40,stroke_width=5,color='#ff6633',dash_length=8,gap_length=4,dash_offset=3}
   local before=get(wrapper.root,'effects')[1].params
   reject(scene,function()wrapper:set_state{color='#ffffff',dash_width=5}end)
   local after=get(wrapper.root,'effects')[1].params.color
   assert(after==before.color,'invalid dash width changed the band styling')
   wrapper:set_state{dash_width=1.5,dash_color='#101827'}
   near(get(wrapper.root,'effects')[1].params.dash_width,1.5,'dash width ignored')
   for _,bad in ipairs{{stroke_width=0},{stroke_width=33},{dash_width=-1},{dash_width=.1},{stroke_width=4,dash_width=4},
    {dash_color='invalid'},{dash_length=0},{gap_length=-1},{speed=math.huge},
    {color='invalid'},{unknown=true}}do reject(scene,function()scene.add:dashed_outline(bad)end)end
   reject(scene,function()wrapper:set_state{width=500}end)
   reject(scene,function()scene.add:dashed_outline{children={'text'}}end)
   assert(pcall(function()scene.add:dashed_outline{}end),'empty outline must be supported')
   assert(pcall(function()M.components.dashed_outline(scene,{children={M.add:ellipse{ref='dot',width=20,height=20}}})end),
    'direct component factory lost child support')
   scene.add:sequence{start=1,duration=7,setup=function(stage)
    nested=stage.add:dashed_outline{width=400,height=240,speed=-40,stroke_width=5,color='#ff6633',dash_width=1.5,dash_color='#101827',dash_length=8,gap_length=4,dash_offset=3}
   end}
   live=wrapper
  end
 end}
local render=demo.render
local function pose(c)
 if component=='speed_gauge'then return{get(c.parts.needle,'rotation'),get(c.parts.value,'text')}
 elseif component=='hourglass'then return{get(c.parts.upper_sand,'data'),get(c.parts.lower_sand,'data'),get(c.parts.stream,'opacity')}
 else
  local p=get(c.root,'effects')[1].params
  return{p.dash_offset,p.speed,p.stroke_width,p.dash_width,p.dash_length,p.gap_length,
   p.color,p.dash_color}
 end
end
local function equal(a,b)for i,v in ipairs(a)do if type(v)=='number'then near(v,b[i])else assert(v==b[i],'pose differs on seeking')end end end
function demo.render(frame,...)
 local result=render(frame,...);local current=pose(live)
 if snapshots[frame]then equal(current,snapshots[frame])else snapshots[frame]=current end
 if reference and frame>30 then equal(current,pose(reference))end
 if nested and snapshots[frame-60]then equal(pose(nested),snapshots[frame-60])end
 return result
end
return demo
