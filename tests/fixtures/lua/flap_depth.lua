-- Slab depth, coherent projected glyph halves, lighting and contact/cast shadow.
local M,C=Layercake,Layercake.components
local function prop(n,k)return n:_property_value(k)end
local function near(a,b) return math.abs(a-b)<.001 end
local board,cell
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 for _,options in ipairs{{font_weight=-1},{font_weight=1001},{font_weight=500.5},{font_family=false},{font_family={}}}do
  local before=#scene.children
  assert(not pcall(function()C.split_flap_board(scene,options)end),'invalid flap font must fail')
  assert(#scene.children==before,'font validation must precede native flap allocation')
 end
 board=C.split_flap_board(scene,{x=40,y=44,width=560,height=260,columns=4,from='A097',to='B128',
  padding=18,gap=14,font_size=96,perspective=720,flap_thickness=5,shadow_strength=.7,
  start=1,duration=4,stagger=0,caption='PROJECTED SOLID FLAPS'})
 cell=board.parts.cells[1]
 assert(cell.compartment and cell.compartment.type=='Clip','each moving slab needs a nonoverlapping cell compartment')
 for i=1,#board.parts.cells-1 do
  local a,b=board.parts.cells[i],board.parts.cells[i+1]
  local right=prop(a.root,'x')+prop(a.compartment,'x')+prop(a.compartment,'width')
  local left=prop(b.root,'x')+prop(b.compartment,'x')
  assert(right+7<=left+.001,'adjacent projected slabs must keep half the original14px gap clear')
 end
 assert(cell.front_edge and cell.back_edge and cell.shadow and cell.front_shade and cell.back_shade,
  'moving flaps require retained solid edges, lighting, and cast shadow handles')
 local p=C.split_flap_board(scene,{x=800,width=220,height=230,columns=1,padding=16,font_size=100,
  from='A',to='B',font_family='DejaVu Sans Mono',progress=0,duration=2,stagger=0,perspective=600,flap_thickness=6,shadow_strength=.8})
 local f=p.parts.cells[1]
 assert(f.settled and prop(f.settled,'opacity')==1,'settled source must use one untouched full glyph')
 assert(prop(f.front_edge,'opacity')==0 and prop(f.shadow,'opacity')==0,'settled old face must not cast a floating shadow or expose depth edges')
 local flatLength=prop(f.front_glyph,'data'):length()
 p:set_state{progress=.25}
 assert(prop(f.front_edge,'opacity')>0 and prop(f.shadow,'opacity')>0,'moving solid must expose an extruded edge and cast a shadow')
 assert(prop(f.front_shade,'opacity')>.1,'outgoing leaf must turn away from the key light')
 local edgePoints={};for v in prop(f.front_edge,'data'):gmatch('[-%d.]+')do edgePoints[#edgePoints+1]=tonumber(v)end
 local faceCorner=prop(f.front_surface,'data'):sample(0)
 assert(near(faceCorner.x,edgePoints[1]) and near(faceCorner.y,edgePoints[2]),'native face and solid-edge corners must share the exact perspective transform')
 assert(p.parts.viewport.type=='Clip' and prop(p.parts.viewport,'width')==220 and prop(p.parts.viewport,'height')==204,'outer board viewport must contain depth geometry while bounding raised cell compartments')
 assert(prop(f.front_glyph,'data'):length()<flatLength,'glyphs must foreshorten with their card face')
 local outgoingShade=prop(f.front_shade,'opacity')
 p:set_state{progress=.5}
 assert(prop(f.back_edge,'opacity')>0,'an edge-on slab must retain its finite thickness')
 local edge={};for v in prop(f.back_edge,'data'):gmatch('[-%d.]+')do edge[#edge+1]=tonumber(v)end
 assert(#edge>=8 and math.abs(edge[2]-edge[6])>4,'edge-on free edge must be a projected solid quadrilateral, not a zero-height line')
 assert(prop(f.shadow,'opacity')>.2,'raised edge-on leaf must cast its largest shadow')
 p:set_state{progress=.75}
 assert(prop(f.back_shade,'opacity')<outgoingShade,'incoming and outgoing normals must receive different directional light')
 p:set_state{progress=1}
 local fullTarget=M.text.shapes('B',{font_family='DejaVu Sans Mono',font_size=100,font_weight=600})
 assert(prop(f.settled,'opacity')==1 and near(prop(f.settled,'data'):length(),fullTarget.path:length()),'settled target must match the untouched full native glyph, preserving all contours')
 assert(prop(f.back_glyph,'opacity')==0,'clipped moving glyph halves must not contribute to settled target rendering')
 assert(prop(f.back_edge,'opacity')==0 and prop(f.shadow,'opacity')==0 and prop(f.back_shade,'opacity')==0,'settled target must exactly return to unshaded flat appearance')
 local length=prop(f.back_glyph,'data'):length()
 p:set_state{progress=0};p:set_state{progress=1}
 assert(near(prop(f.back_glyph,'data'):length(),length),'reverse state patches must return identical target geometry')
 for _,patch in ipairs{{flap_thickness=-1},{flap_thickness=0/0},{shadow_strength=-1},{shadow_strength=1.1},{perspective=1},{width=221}} do
  assert(not pcall(function()p:set_state(patch)end),'invalid depth/layout patches must fail')
  assert(prop(f.shadow,'opacity')==0 and near(prop(f.back_glyph,'data'):length(),length),'invalid depth patch must roll back')
 end
 for name,node in pairs{front=cell.front,back=cell.back,edge=cell.back_edge,shadow=cell.shadow,shade=cell.front_shade} do node:set{name='depth-'..name} end
end}
local original=demo.render
local function find(n,name)
 if n.props and n.props['layer-id']==name then return n end
 for _,child in ipairs(n.children or {})do local hit=find(child,name);if hit then return hit end end
end
function demo.render(frame,props,format)
 local tree=original(frame,props,format)
 local t=frame/(format.fps or 30);local p=math.max(0,math.min(1,(t-1)/4))
 local shadow=find(tree,'depth-shadow').props
 if p==0 or p==1 then assert(shadow.opacity==0,'settled frame must have no detached cast shadow')
 else assert(shadow.opacity>0,'every raised frame must retain cast depth shadow') end
 return tree
end
return demo
