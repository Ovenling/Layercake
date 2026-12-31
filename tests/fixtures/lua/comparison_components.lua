local M,C=Layercake,Layercake.components
local function mark(n,name) n:set{name=name};return n end
local function invalid(c,p) assert(not pcall(function() c:set_state(p) end),'invalid patch accepted') end
return M.composition{width=960,height=720,fps=30,duration_in_frames=150,setup=function(scene)
  for _,name in ipairs{'lollipop_chart','slope_chart','dumbbell_chart','population_pyramid','bump_chart'} do assert(type(C[name])=='function','missing constructor: '..name) end
  local v=M.state(0);v:set{1,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
  local l=C.lollipop_chart(scene,{width=300,height=210,min=-10,max=10,items={{id='a',label='Alpha',value=-8+v*16},{id='b',label='Beta',value=0}}})
  mark(l.parts.by_id.a.dot,'lollipop-dot');mark(l.parts.by_id.a.stem,'lollipop-stem')
  local handle=l.parts.by_id.a.dot;l:set_state{show_values=false};assert(l.parts.by_id.a.value:_property_value('opacity')==0);l:set_state{show_values=true};assert(l.parts.by_id.a.value:_property_value('opacity')==1);local lx=handle:_property_value('x');invalid(l,{items={{id='new',value=2}}});invalid(l,{min=1,max=1});invalid(l,{items={{id='a',value=0/0}}});assert(l.parts.by_id.a.dot==handle and handle:_property_value('x')==lx)
  local d=C.dumbbell_chart(scene,{x=320,width=300,height=210,min=-10,max=10,items={{id='a',label='Change',from=-7,to=-3+v*12},{id='b',from=0,to=0}}})
  mark(d.parts.by_id.a.to_dot,'dumbbell-dot');invalid(d,{items={{id='a',from=0,to=math.huge}}})
  local s=C.slope_chart(scene,{x=640,width=300,height=210,min=-10,max=10,items={{id='a',label='North',start=-6,finish=-6+v*14},{id='b',label='South',start=7,finish=2}}})
  mark(s.parts.by_id.a.line,'slope-line');s:set_state{start_label='Baseline'};assert(s.parts.start_label:_property_value('text')=='Baseline');invalid(s,{items={{id='a',start=1,finish=0/0}}});invalid(s,{selected_id='missing'})
  local p=C.population_pyramid(scene,{y=230,width=440,height=210,max=12,items={{id='young',label='18–34',left=3+v*7,right=8},{id='old',label='35–54',left=0,right=5}}})
  mark(p.parts.by_id.young.left,'pyramid-left');invalid(p,{items={{id='young',left=-1,right=2}}});invalid(p,{max=0})
  local b=C.bump_chart(scene,{x=460,y=230,width=480,height=210,columns={'One','Two','Three'},series={{id='a',label='A',values={1,3-v*2,2}},{id='b',label='B',values={2,1+v*2,1}},{id='c',label='C',values={3,2,3}}}})
  mark(b.parts.by_id.a.line,'bump-line');mark(b.parts.by_id.a.points[2],'bump-point');invalid(b,{series={{id='a',values={0,1,2}}}});invalid(b,{columns={'One'}})
  invalid(l,{items={[1]={id='a',value=1},[3]={id='b',value=2}}})
  invalid(l,{items={{id='a',value=1},nil,{id='b',value=2}}})
  assert(not pcall(function() C.lollipop_chart(scene,{items={{id='a',value=1},nil,{id='b',value=2}}}) end),'literal item hole accepted')
  invalid(b,{series={{id='a',values={1,nil,2}}}})
end}
