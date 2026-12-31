local M,C=Layercake,Layercake.components
local function prop(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b,message)assert(type(a)=='number' and math.abs(a-b)<1e-4,message or tostring(a)..' ~= '..tostring(b))end
local function numbers(data)local out={};for v in data:gmatch('[-+]?%d*%.?%d+[eE]?[-+]?%d*')do out[#out+1]=tonumber(v)end;return out end
local function reject(scene,fn,message)local count=#scene.children;assert(not pcall(fn),message);assert(#scene.children==count,message..' leaked a root')end
local function measure(n)return M.text.measure_text(prop(n,'text'),{width=100000,font_family=prop(n,'font_family'),font_weight=prop(n,'font_weight'),font_size=prop(n,'font_size'),wrap='none'})end
local function labelsFit(node)
 if node.type=='Text' then local m=measure(node);assert(m.width<=prop(node,'width')+1e-4 and m.height<=prop(node,'height')+1e-4,'statistical label must fit its native slot')end
 for _,child in ipairs(node.children or {})do labelsFit(child)end
end
local names={'correlogram','ternary_plot'}
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=211,setup=function(scene)
 for _,name in ipairs(names)do assert(type(C[name])=='function','missing statistical constructor: '..name)end
 for _,name in ipairs(names)do
  local c=C[name](scene,{});assert(c.parts.content.type=='Clip','statistical components must clip to their bounds');labelsFit(c.root)
  c.root:set{x=2000}
  for _,patch in ipairs{{width=641},{height=361},{font_size=19},{font_family='monospace'},{font_weight=400}}do reject(scene,function()c:set_state(patch)end,'immutable statistical layout')end
 end
 local corr=C.correlogram(scene,{width=300,height=240,variables={{id='a',label='Alpha'},{id='b',label='Beta'}},matrix={{1,.25},{-.25,0}},x=2000})
 local big=prop(corr.parts.cells[1][1].circle,'width');local small=prop(corr.parts.cells[1][2].circle,'width');near(small*small/(big*big),.25,'correlation magnitude must encode circle area')
 assert(prop(corr.parts.cells[2][2].circle,'opacity')==0,'zero correlation must not draw a nonzero circle')
 assert(prop(corr.parts.cells[1][2].circle,'fill')~=prop(corr.parts.cells[2][1].circle,'fill'),'correlation signs need distinct colors')
 local prior=prop(corr.parts.cells[1][2].circle,'width');reject(scene,function()corr:set_state{matrix={{1,1.01},{0,1}}}end,'invalid correlation range');near(prop(corr.parts.cells[1][2].circle,'width'),prior,'correlation rejection must roll back')
 reject(scene,function()corr:set_state{variables={{id='b'},{id='a'}}}end,'correlation variable order')
 reject(scene,function()corr:set_state{matrix={{1},{0}}}end,'correlation matrix topology')
 reject(scene,function()corr:set_state{show_values=false}end,'correlation value-label layout')
 local tern=C.ternary_plot(scene,{width=300,height=240,grid_steps=4,points={{id='a',a=1,b=0,c=0},{id='b',a=0,b=2,c=0},{id='c',a=0,b=0,c=3},{id='mid',a=1,b=1,c=1}},x=2000})
 local tri=numbers(prop(tern.parts.outline,'data'));for i,id in ipairs{'a','b','c'}do local n=tern.parts.by_id[id].point;near(prop(n,'x')+5,tri[(i-1)*2+1]);near(prop(n,'y')+5,tri[(i-1)*2+2],'pure compositions must land on the corresponding vertex')end
 near(prop(tern.parts.by_id.mid.point,'x')+5,150);near(prop(tern.parts.by_id.mid.point,'y')+5,(tri[2]+tri[4]+tri[6])/3,'equal compositions must land on the centroid')
 assert(#tern.parts.grid==9,'three families of ternary grid lines are required')
 local aLine=numbers(prop(tern.parts.grid[1],'data'));near(aLine[2],tri[2]*.25+tri[4]*.75,'constant-A grid line must use barycentric interpolation')
 local bLine=numbers(prop(tern.parts.grid[4],'data'));near(bLine[1],tri[3]*.25+tri[5]*.75,'constant-B grid line must use barycentric interpolation')
 local cLine=numbers(prop(tern.parts.grid[7],'data'));near(cLine[1],tri[5]*.25+tri[1]*.75,'constant-C grid line must use barycentric interpolation')
 local original=prop(tern.parts.by_id.mid.point,'x');reject(scene,function()tern:set_state{points={{id='a',a=1,b=0,c=0},{id='b',a=0,b=1,c=0},{id='c',a=0,b=0,c=1},{id='mid',a=0,b=0,c=0}}}end,'zero ternary composition');near(prop(tern.parts.by_id.mid.point,'x'),original,'ternary rejection must roll back')
 local huge=C.ternary_plot(scene,{points={{id='large',a=1e308,b=1e308,c=1e308}},x=2000});near(prop(huge.parts.by_id.large.point,'x')+5,320,'ternary normalization must avoid finite-input sum overflow')
 reject(scene,function()tern:set_state{vertices={{id='b'},{id='a'},{id='c'}}}end,'ternary vertex topology')
 reject(scene,function()tern:set_state{grid_steps=5}end,'ternary grid topology')
 for _,fn in ipairs{
  function()C.correlogram(scene,{variables={{id='x'}},matrix={{-math.huge}}})end,
  function()C.ternary_plot(scene,{points={{id='bad',a=-1,b=1,c=1}}})end,
  function()C.correlogram(scene,{variables={{id='x'},{id='x'}},matrix={{1,0},{0,1}}})end,
  function()C.correlogram(scene,{negative_color='not-a-color'})end,
  function()C.ternary_plot(scene,{points={{id='bad',a=1,b=1,c=1,color='not-a-color'}}})end,
 }do reject(scene,fn,'invalid statistical construction')end
 local time=M.state.derived(function(ctx)return ctx.time/7 end)
 local animatedC=C.correlogram(scene,{width=300,height=240,variables={{id='a'},{id='b'}},matrix={{1,.25},{.25,1}},progress=time,x=2000});animatedC.parts.cells[1][1].circle:set{name='statistical-correlation'}
 local animatedT=C.ternary_plot(scene,{width=300,height=240,points={{id='a',a=1,b=0,c=0}},progress=time,x=2000});animatedT.parts.by_id.a.point:set{name='statistical-ternary'}
 local title=scene:text{text='Statistical chart contracts',x=24,y=20,width=580,height=40,font_size=24,color='#ffffff'}
end}
local render=demo.render
local function find(node,name)if node.props and node.props['layer-id']==name then return node end;for _,child in ipairs(node.children or {})do local hit=find(child,name);if hit then return hit end end end
function demo.render(frame,props,format)
 local tree=render(frame,props,format);local t=frame/(format.fps or 30)/7
 near(find(tree,'statistical-correlation').props.width,57.4*math.sqrt(t),'correlation reveal must animate area')
 local ternary=find(tree,'statistical-ternary').props;near(ternary.x,145);near(ternary.y,137-100*t,'ternary reveal must move from centroid to vertex')
 return tree
end
return demo
