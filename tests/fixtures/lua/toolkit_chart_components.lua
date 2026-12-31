local M,C=Layercake,Layercake.components
local function prop(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b,message)assert(type(a)=='number' and math.abs(a-b)<1e-5,message or tostring(a)..' ~= '..tostring(b))end
local function numbers(data)local out={};for v in data:gmatch('[-+]?%d*%.?%d+[eE]?[-+]?%d*')do out[#out+1]=tonumber(v)end;return out end
local function reject(scene,fn,message)local count=#scene.children;assert(not pcall(fn),message);assert(#scene.children==count,message..' leaked a root')end
local function labelsFit(node)
 if node.type=='Text' then
  local m=M.text.measure_text(prop(node,'text'),{width=100000,font_family=prop(node,'font_family'),font_weight=prop(node,'font_weight'),font_size=prop(node,'font_size'),wrap='none'})
  assert(m.width<=prop(node,'width')+1e-4 and m.height<=prop(node,'height')+1e-4,'toolkit chart text must fit its native slot')
  assert(prop(node,'font_size')>=8,'toolkit chart text must remain readable')
 end
 for _,child in ipairs(node.children or {})do labelsFit(child)end
end
local names={'radial_bar_chart','stacked_area_chart','marimekko_chart','quadrant_chart'}
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=211,setup=function(scene)
 for _,name in ipairs(names)do assert(type(C[name])=='function','missing toolkit chart constructor: '..name)end
 for _,name in ipairs(names)do
  local c=C[name](scene,{});assert(c.parts.content.type=='Clip','toolkit charts must clip their bounds');labelsFit(c.root);c.root:set{x=2000}
  local small=C[name](scene,{width=320,height=240,x=2000});labelsFit(small.root)
  for _,patch in ipairs{{width=641},{height=361},{font_size=19},{font_family='monospace'},{font_weight=400}}do reject(scene,function()c:set_state(patch)end,'immutable chart layout')end
 end
 local radial=C.radial_bar_chart(scene,{width=400,height=300,sweep_angle=360,items={{id='a',label='Half',value=50}},x=2000})
 local arc=numbers(prop(radial.parts.by_id.a.bar,'data'))
 near(arc[1],116);near(arc[2],56.5);near(arc[3],98.5);near(arc[8],116);near(arc[9],253.5,'half of a360-degree domain must sweep180degrees')
 radial:set_state{items={{id='a',value=0}}};assert(prop(radial.parts.by_id.a.bar,'data')=='','minimum value has zero sweep')
 radial:set_state{items={{id='a',value=100}}};assert(select(2,prop(radial.parts.by_id.a.bar,'data'):gsub('A',''))==4,'full annulus needs two outer and two inner arcs')
 local prior=prop(radial.parts.by_id.a.bar,'data')
 reject(scene,function()radial:set_state{items={{id='a',value=101}}}end,'radial out-of-domain value');assert(prop(radial.parts.by_id.a.bar,'data')==prior,'radial rejection must roll back')
 reject(scene,function()radial:set_state{items={{id='b',value=50}}}end,'radial item topology')
 reject(scene,function()radial:set_state{sweep_angle=270}end,'radial sweep layout')
 reject(scene,function()radial:set_state{items=false}end,'false must not substitute default records')
 reject(scene,function()radial:set_state{progress=0/0}end,'NaN reveal must roll back')
 local huge=C.radial_bar_chart(scene,{width=400,height=300,max=1e308,sweep_angle=360,items={{id='huge',value=1e308}},x=2000})
 assert(select(2,prop(huge.parts.by_id.huge.bar,'data'):gsub('A',''))==4,'finite huge domains must normalize before multiplying sweep')
 local stacked=C.stacked_area_chart(scene,{width=400,height=300,max=8,series={{id='a',label='A',values={2,4}},{id='b',label='B',values={6,4}}},x=2000})
 local first=numbers(prop(stacked.parts.by_id.a.area,'data'));local second=numbers(prop(stacked.parts.by_id.b.area,'data'))
 near(first[1],54);near(first[2],184.5);near(first[3],384);near(first[4],139);near(first[6],230,'first stack must start at zero')
 near(second[2],48);near(second[4],48);near(second[6],139);near(second[8],184.5,'second stack must share the first stack boundary')
 prior=prop(stacked.parts.by_id.b.area,'data')
 reject(scene,function()stacked:set_state{max=7}end,'stacked domain must include total');assert(prop(stacked.parts.by_id.b.area,'data')==prior,'stacked rejection must roll back')
 reject(scene,function()stacked:set_state{series={{id='a',values={2,4,5}},{id='b',values={6,4,5}}}}end,'stacked sample count is fixed')
 stacked:set_state{series={{id='a',values={0,0}},{id='b',values={0,0}}}}
 local flat=numbers(prop(stacked.parts.by_id.b.area,'data'));for i=2,#flat,2 do near(flat[i],230,'zero stacks remain on baseline')end
 local mekko=C.marimekko_chart(scene,{width=400,height=300,segments={{id='s1',label='First'},{id='s2',label='Second'}},columns={{id='a',label='A',values={1,3}},{id='b',label='B',values={2,2}}},x=2000})
 local a,b=mekko.parts.by_id.a.segments,mekko.parts.by_id.b.segments
 near(prop(a[1],'width'),184);near(prop(b[1],'x'),200);near(prop(a[1],'height'),40.5);near(prop(a[2],'height'),121.5)
 near(prop(a[1],'width')*prop(a[1],'height')/(368*162),1/8,'Marimekko area must equal value/overall total')
 mekko:set_state{columns={{id='a',values={0,0}},{id='b',values={0,0}}}}
 near(prop(a[1],'width'),0);near(prop(a[1],'height'),0);near(prop(mekko.parts.empty,'opacity'),1,'zero total gets an explicit empty state')
 prior=prop(a[1],'width');reject(scene,function()mekko:set_state{columns={{id='a',values={-1,2}},{id='b',values={2,2}}}}end,'negative Marimekko values');near(prop(a[1],'width'),prior)
 reject(scene,function()mekko:set_state{segments={{id='s2'},{id='s1'}}}end,'Marimekko segment topology')
 local quadrant=C.quadrant_chart(scene,{width=400,height=300,x_min=-10,x_max=30,y_min=-20,y_max=20,split_x=0,split_y=10,points={{id='a',label='Origin',x=0,y=0},{id='b',label='Maximum',x=30,y=20}},x=2000})
 near(prop(quadrant.parts.by_id.a.point,'x')+5,138);near(prop(quadrant.parts.by_id.a.point,'y')+5,138)
 near(prop(quadrant.parts.by_id.b.point,'x')+5,384);near(prop(quadrant.parts.by_id.b.point,'y')+5,44)
 near(prop(quadrant.parts.regions[1].shape,'width'),82);near(prop(quadrant.parts.regions[1].shape,'height'),47)
 near(prop(quadrant.parts.regions[4].shape,'x'),138);near(prop(quadrant.parts.regions[4].shape,'y'),91)
 prior=prop(quadrant.parts.by_id.a.point,'x');reject(scene,function()quadrant:set_state{split_x=40}end,'quadrant split outside domain');near(prop(quadrant.parts.by_id.a.point,'x'),prior)
 reject(scene,function()quadrant:set_state{points={{id='a',x=0/0,y=0},{id='b',x=30,y=20}}}end,'quadrant NaN coordinates')
 local manyItems,manySeries,manySegments,manyColumns={},{},{},{}
 for i=1,6 do
  manyItems[i]={id='item'..i,label='Длинная категория '..i,value=i*12}
  manySeries[i]={id='series'..i,label='Длинная серия '..i,values={i,i+2}}
  manySegments[i]={id='segment'..i,label='Большой сегмент '..i}
 end
 for i=1,8 do manyColumns[i]={id='column'..i,label='Большой рынок '..i,values={1,2,3,4,5,6}}end
 for _,test in ipairs{
  {'radial_bar_chart',{items=manyItems}}, {'stacked_area_chart',{series=manySeries}},
  {'marimekko_chart',{segments=manySegments,columns=manyColumns}},
  {'quadrant_chart',{points={},regions={{id='nw',label='Длинная категория'},{id='ne',label='Новая категория'},{id='sw',label='Ещё одна категория'},{id='se',label='Последняя категория'}}}},
 }do test[2].width=320;test[2].height=240;test[2].title=string.rep('Длинный заголовок ',8);test[2].x=2000;labelsFit(C[test[1]](scene,test[2]).root)end
 local original={{id='original',value=25}};local retained=C.radial_bar_chart(scene,{items=original,x=2000});original[1].id='mutated'
 reject(scene,function()retained:set_state{items=original}end,'caller mutation must not replace initial topology')
 for _,fn in ipairs{
  function()C.radial_bar_chart(scene,{items={{id='a',value=1},{id='a',value=2}}})end,
  function()C.stacked_area_chart(scene,{series={{id='a',values={[1]=1,[3]=2}}}})end,
  function()C.marimekko_chart(scene,{columns={{id='a',values={math.huge,0,0}}}})end,
  function()C.quadrant_chart(scene,{points={{id='a',x=5,y=5,color='invalid'}}})end,
  function()C.radial_bar_chart(scene,{title='\255'})end,
 }do reject(scene,fn,'invalid chart construction')end
 local p=M.state.derived(function(ctx)return math.min(1,ctx.time/7)end)
 local ra=C.radial_bar_chart(scene,{width=400,height=300,sweep_angle=360,items={{id='a',value=100}},progress=p,x=2000});ra.parts.by_id.a.bar:set{name='toolkit-radial'}
 local sa=C.stacked_area_chart(scene,{width=400,height=300,max=8,series={{id='a',values={2,4}},{id='b',values={6,4}}},progress=p,x=2000});sa.parts.by_id.b.area:set{name='toolkit-stack'}
 local ma=C.marimekko_chart(scene,{width=400,height=300,segments={{id='s'}},columns={{id='a',values={4}}},progress=p,x=2000});ma.parts.by_id.a.segments[1]:set{name='toolkit-mekko'}
 local qa=C.quadrant_chart(scene,{width=400,height=300,points={{id='a',x=100,y=100}},progress=p,x=2000});qa.parts.by_id.a.point:set{name='toolkit-quadrant'}
 scene:text{text='Toolkit chart contracts',x=24,y=20,width=580,height=40,font_size=24,color='#ffffff'}
end}
local render=demo.render
local function find(node,name)if node.props and node.props['layer-id']==name then return node end;for _,child in ipairs(node.children or {})do local hit=find(child,name);if hit then return hit end end end
function demo.render(frame,props,format)
 local tree=render(frame,props,format);local p=math.min(1,frame/(format.fps or 30)/7)
 local radial=find(tree,'toolkit-radial').props.data
 if p==0 then assert(radial=='','zero reveal must have zero annular sweep')else
  local arc=numbers(radial);local steps=math.ceil(p*2);local angle=-math.pi/2+p*math.pi*2
  near(arc[steps*7+1],116+98.5*math.cos(angle));near(arc[steps*7+2],155+98.5*math.sin(angle),'radial reveal must use the exact domain sweep')
 end
 local stack=numbers(find(tree,'toolkit-stack').props.data);near(stack[2],230-182*p,'stacked reveal must grow from zero')
 near(find(tree,'toolkit-mekko').props.height,162*p,'Marimekko reveal preserves proportional height')
 near(find(tree,'toolkit-quadrant').props.x+5,220+164*p);near(find(tree,'toolkit-quadrant').props.y+5,138-94*p,'quadrant reveal follows authored split')
 return tree
end
return demo
