local M,C=Layercake,Layercake.components
local function prop(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b,message)assert(math.abs(a-b)<1e-4,message or tostring(a)..' ~= '..tostring(b))end
local function numbers(path)local out={};for v in path:gmatch('[-+]?%d*%.?%d+[eE]?[-+]?%d*')do out[#out+1]=tonumber(v)end;return out end
local function reject(scene,fn,message)local count=#scene.children;assert(not pcall(fn),message);assert(#scene.children==count,message..' leaked a native root')end
local function measured(node)return M.text.measure_text(prop(node,'text'),{width=1000,font_family=prop(node,'font_family'),font_weight=prop(node,'font_weight'),font_size=prop(node,'font_size'),wrap='none'})end
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 local failures={};local function review(name,fn)local ok,err=pcall(fn);if not ok then failures[#failures+1]=name..': '..tostring(err)end end
 review('parallel direct labels',function()
  local items={};for i=1,8 do items[i]={id=tostring(i),label='Line '..i,values={a=i*10,b=50}}end
  local chart=C.parallel_coordinates(scene,{show_labels=true,axes={{id='a',min=0,max=100},{id='b',min=0,max=100}},items=items,x=700})
  local boxes={}
  for _,p in ipairs(chart.parts.items)do
   assert(type(p.label)=='table' and type(p.leader)=='table','visible parallel lines must expose editable direct label and leader parts')
   local measure=measured(p.label);local x,y,w,h=prop(p.label,'x'),prop(p.label,'y'),prop(p.label,'width'),prop(p.label,'height')
   assert(prop(p.label,'text')~='' and prop(p.label,'opacity')>0 and measure.width<=w+1e-5 and measure.height<=h+1e-5,'direct labels must be visible and fit their native slots')
   assert(x>=0 and y>=0 and x+w<=640 and y+h<=360,'direct labels must remain inside component bounds')
   for _,b in ipairs(boxes)do assert(y+h<=b.y or b.y+b.h<=y,'ordinary eight-line labels must not overlap even at coincident endpoints')end
   boxes[#boxes+1]={y=y,h=h}
  end
  local before=prop(chart.parts.items[1].label,'text')
  reject(scene,function()chart:set_state{show_labels=false}end,'direct-label layout changes')
  assert(prop(chart.parts.items[1].label,'text')==before,'rejected label patch must preserve labels')
 end)
 review('parallel native paint order',function()
  local chart=C.parallel_coordinates(scene,{axes={{id='a',min=0,max=100},{id='b',min=0,max=100}},items={{id='one',values={a=50,b=50}}},x=700})
  local order={};for i,node in ipairs(chart.parts.content.children)do order[node]=i end
  for _,axis in ipairs(chart.parts.axes)do assert(order[axis.line]<order[chart.parts.plot],'native axis lines must paint before the data layer and its intersection circles')end
 end)
 review('gapless polar default',function()
  local chart=C.polar_area_chart(scene,{start_angle=0,items={{id='a',value=100},{id='b',value=100}},x=700})
  local first=numbers(prop(chart.parts.items[1].sector,'data'));local second=numbers(prop(chart.parts.items[2].sector,'data'))
  near(first[#first-1],second[3],'default neighboring polar sector edges must coincide without a gap')
  near(first[#first],second[4],'default neighboring polar sector edges must coincide without a gap')
  chart.parts.items[1].sector:set{name='gapless-polar-a'}
 end)
 assert(#failures==0,table.concat(failures,'; '))
 local progress=M.state.derived(function()return math.min(1,M.state.time():get()/7)end)
 for _,ceiling in ipairs{1000000,.0001}do
  local chart=C.area_chart(scene,{y_min=0,y_max=ceiling,series={{id='range',values={0,ceiling}}},x=700});local seen={}
  for i,tick in ipairs(chart.parts.ticks)do
   local caption=prop(tick,'text');assert(not seen[caption],'distinct ticks must not be conflated');seen[caption]=true
   local value=tonumber((caption:gsub(',','')));assert(value and math.abs(value-ceiling*(i-1)/4)<=ceiling*1e-8,'numeric ticks must preserve their values')
   local measure=measured(tick);assert(measure.width<=prop(tick,'width')+1e-5,'numeric ticks must fit without clipping leading digits')
  end
 end
 local area=C.area_chart(scene,{width=300,height=200,y_min=-10,y_max=10,x_min=0,x_max=2,series={{id='a',label='Signed',values={-10,0,10}}},x=700})
 local base=numbers(prop(area.parts.baseline,'data'));near(base[2],92,'signed area zero baseline must lie halfway through a symmetric domain')
 local line=numbers(prop(area.parts.by_id.a.line,'data'));near(line[1],48);near(line[2],160);near(line[3],162);near(line[4],92);near(line[5],276);near(line[6],24)
 local before=prop(area.parts.by_id.a.line,'data');local handle=area.parts.by_id.a.line
 reject(scene,function()area:set_state{series={{id='a',values={-10,0,20}}}}end,'out of domain area samples')
 assert(prop(handle,'data')==before and area.parts.by_id.a.line==handle,'area rollback must preserve geometry and handles')
 local stream=C.streamgraph(scene,{width=300,height=200,max=10,series={{id='a',label='A',values={2,2}},{id='b',label='B',values={4,4}}},x=700})
 local band=numbers(prop(stream.parts.by_id.a.area,'data'));near(band[2],105.6,'streamgraph top edge must reflect centered stacking');near(band[6],132.8,'streamgraph lower edge must center total thickness around midline')
 local parallel=C.parallel_coordinates(scene,{width=300,height=200,axes={{id='a',label='Percent',min=0,max=100},{id='b',label='Hours',min=10,max=20}},items={{id='one',label='One',values={a=50,b=20}}},x=700})
 local points=numbers(prop(parallel.parts.by_id.one.line,'data'));near(points[2],92);near(points[4],24,'parallel coordinates must normalize each axis independently')
 local previous=prop(parallel.parts.by_id.one.line,'data')
 reject(scene,function()parallel:set_state{items={{id='one',values={a=50,b=21}}}}end,'out of domain parallel values');assert(prop(parallel.parts.by_id.one.line,'data')==previous,'parallel patch must roll back')
 local large=C.parallel_coordinates(scene,{axes={{id='a',min=-1000000,max=1000000},{id='b',min=0,max=1000000}},items={},x=700})
 for _,axis in ipairs(large.parts.axes)do for _,key in ipairs{'minimum','maximum'}do assert(measured(axis[key]).width<=prop(axis[key],'width')+1e-5,'parallel endpoint captions must fit')end end
 local polar=C.polar_area_chart(scene,{width=300,height=200,radius=60,max=100,start_angle=0,gap_angle=0,items={{id='a',label='A',value=25},{id='b',label='B',value=100}},x=700})
 local sector=numbers(prop(polar.parts.by_id.a.sector,'data'));near(sector[3],180);near(sector[4],100,'quarter value must produce half radius')
 local p=polar.parts.by_id.a.sector;polar:set_state{items={{id='a',label='A',value=0},{id='b',label='B',value=0}}};assert(prop(p,'data')=='','zero polar values must produce no filled sector')
 reject(scene,function()polar:set_state{items={{id='a',value=-1},{id='b',value=0}}}end,'negative polar values');assert(prop(p,'data')=='','polar rollback must preserve zero geometry')
 local gapped=C.polar_area_chart(scene,{start_angle=0,gap_angle=8,items={{id='a',value=100},{id='b',value=100}},x=700})
 local gapA=numbers(prop(gapped.parts.items[1].sector,'data'));local gapB=numbers(prop(gapped.parts.items[2].sector,'data'));assert(math.abs(gapA[#gapA]-gapB[4])>1,'positive configurable polar gaps must remain supported')
 local zero=C.streamgraph(scene,{max=10,series={{id='zero',values={0,0}}},x=700});assert(prop(zero.parts.by_id.zero.area,'data')=='','zero stream must have zero area')
 local empty=C.area_chart(scene,{series={},x=700});assert(#empty.parts.series==0,'empty series must not invent data')
 local animated=C.area_chart(scene,{name='animated-area',width=300,height=200,y_min=-10,y_max=10,progress=progress,series={{id='signal',label='Signal',values={-8,4,10,-2}}},x=310,y=150})
 animated.parts.by_id.signal.line:set{name='animated-area-line'}
 local crowded={};for i=1,16 do crowded[i]={id=tostring(i),values={a=50,b=50}}end
 for _,fn in ipairs{
  function()C.area_chart(scene,{y_min=1,y_max=10})end,
  function()C.streamgraph(scene,{max=2,series={{id='x',values={2,2}},{id='y',values={1,1}}}})end,
  function()C.parallel_coordinates(scene,{axes={{id='x',min=0,max=0},{id='y',min=0,max=1}}})end,
  function()C.parallel_coordinates(scene,{height=180,show_labels=true,axes={{id='a',min=0,max=100},{id='b',min=0,max=100}},items=crowded})end,
  function()C.polar_area_chart(scene,{items={{id='x',value=0/0}}})end,
  function()C.area_chart(scene,{series={{id='x',values={0,1}},{id='y',values={0,1,2}}}})end,
 }do reject(scene,fn,'invalid infographic construction')end
end}
local render=demo.render
local function find(node,name)if node.props and node.props['layer-id']==name then return node end;for _,child in ipairs(node.children or {})do local hit=find(child,name);if hit then return hit end end end
function demo.render(frame,props,format)
 local tree=render(frame,props,format);local values=numbers(find(tree,'animated-area-line').props.data)
 local p=math.min(1,frame/(format.fps or 30)/7);near(values[2],92+8*6.8*p,'area progress must sample signed values using absolute time')
 return tree
end
return demo
