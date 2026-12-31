local M,C=Layercake,Layercake.components
local function near(a,b,message) assert(math.abs(a-b)<1e-5,message or tostring(a)..' ~= '..tostring(b)) end
local function prop(n,k) return n:_property_value(k) end
local function rectangle(x,y,w,h) return M.path():move_to(x,y):line_to(x+w,y):line_to(x+w,y+h):line_to(x,y+h):close() end
local function rejects(scene,fn,message)
 local before=#scene.children;assert(not pcall(fn),message);assert(#scene.children==before,message..' must not attach native scene nodes')
end
local function names(n,prefix)
 for i,p in ipairs(n.parts.words) do p.root:set{name=prefix..'-'..i} end
end
local function box(p)
 return {x=prop(p.root,'x'),y=prop(p.root,'y'),w=prop(p.root,'width'),h=prop(p.root,'height')}
end
local centers={}
---@type Layercake.PathGeometry?
local animatedMask
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 -- A long full-size line fits the old rectangular grid but its padded envelope
 -- cannot fit the ellipse, even though its center is inside. Test geometry,
 -- rather than only whether the builder accepts an outline option.
 local elliptical=C.word_cloud(scene,{width=200,height=60,shape='ellipse',min_font_size=12,max_font_size=20,padding=2,
  words={{id='word',text='A very wide word',weight=100}}})
 local a=box(elliptical.parts.words[1])
 for _,x in ipairs{a.x-2,a.x+a.w+2} do for _,y in ipairs{a.y-2,a.y+a.h+2} do
  assert(((x-100)/100)^2+((y-30)/30)^2<=1+1e-6,'the full padded word envelope must fit inside the ellipse')
 end end
 names(elliptical,'ellipse')
 -- Helpers below are provided natively; no SVG bounding-box approximation is
 -- acceptable for holes or concave mask segments.
 local mask=rectangle(0,0,300,180):subtracted(rectangle(100,45,100,90))
 local words={{id='a',text='North',weight=100},{id='b',text='South',weight=100},{id='c',text='East',weight=100},{id='d',text='West',weight=100}}
 local cloud=C.word_cloud(scene,{shape=mask,width=300,height=180,words=words,min_font_size=12,max_font_size=28,padding=3,y=400})
 local function contains(component,outline,padding)
  local boxes={}
  for _,p in ipairs(component.parts.words) do
   local b=box(p)
   assert(outline:contains_rect(b.x-padding,b.y-padding,b.w+padding*2,b.h+padding*2),'a complete word envelope must stay inside filled mask geometry')
   for _,q in ipairs(boxes) do assert(b.x+b.w+padding*2<=q.x+1e-5 or q.x+q.w+padding*2<=b.x+1e-5 or b.y+b.h+padding*2<=q.y+1e-5 or q.y+q.h+padding*2<=b.y+1e-5,'padded words must not overlap') end
   boxes[#boxes+1]=b
  end
 end
 contains(cloud,mask,3);names(cloud,'holed')
 local concave=M.path():move_to(0,0):line_to(220,0):line_to(220,55):line_to(75,55):line_to(75,180):line_to(0,180):close()
 local elbow=C.word_cloud(scene,{shape=concave,width=220,height=180,min_font_size=12,max_font_size=24,padding=2,
  words={{id='a',text='One',weight=100},{id='b',text='Two',weight=100},{id='c',text='Three',weight=100}},y=400})
 contains(elbow,concave,2)
 local calls=0
 local function children(s)
  calls=calls+1
  local outer=s:group{x=30,y=10,rotation=90,anchor_x=70,anchor_y=70}
  local inner=outer:group{x=10,y=5,scale_x=.8,scale_y=1.1}
  inner:rectangle{width=160,height=90,radius=12}
  inner:ellipse{x=80,y=40,width=150,height=100}
  s:path{data='M 230 30 L 290 30 L 290 160 L 230 160 Z'}
 end
 local shaped=C.word_cloud(scene,{shape_children=children,width=320,height=200,min_font_size=12,max_font_size=24,padding=2,words=words,y=400})
 assert(calls==1,'shape_children must execute once during setup')
 local shapeOutline=assert(shaped.parts.outline,'shape_children must expose its native immutable outline')
 assert(type(shapeOutline)=='userdata','shape_children must expose its native immutable outline')
 ---@cast shapeOutline Layercake.PathGeometry
 contains(shaped,shapeOutline,2)
 -- Native collector includes rounded corners.
 -- A point in the independent rectangle child must survive the union, while a
 -- point outside every child must remain outside rather than filling its bbox.
 assert(shapeOutline:contains_rect(240,50,10,10),'union must retain the separate SVG child')
 assert(shapeOutline:contains_rect(72,125,6,6),'nested rotation, translation and nonuniform scaling must affect vector children')
 assert(not shapeOutline:contains_rect(0,0,10,10),'union must preserve empty space outside transformed children')
 local s0=box(shaped.parts.words[1])
 shaped:set_state{color='#83dfbf'};assert(calls==1,'patching content must not rebuild the outline')
 near(box(shaped.parts.words[1]).x,s0.x)
 rejects(scene,function() shaped:set_state{shape='ellipse'} end,'changing shape is forbidden')
 near(box(shaped.parts.words[1]).x,s0.x,'invalid shape patch must roll back')
 local gridWords={{id='x',text='A',weight=100},{id='y',text='B',weight=50}}
 local implicit=C.word_cloud(scene,{width=240,height=120,words=gridWords,min_font_size=16,max_font_size=28,padding=4,y=400})
 local explicit=C.word_cloud(scene,{shape='grid',width=240,height=120,words=gridWords,min_font_size=16,max_font_size=28,padding=4,y=400})
 for i,p in ipairs(implicit.parts.words) do
  for _,k in ipairs{'x','y','width','height'} do near(prop(p.root,k),prop(explicit.parts.words[i].root,k),'explicit grid must preserve the original default layout') end
 end
 local preset=C.word_cloud(scene,{shape='cloud',width=300,height=180,min_font_size=12,max_font_size=28,padding=3,words=words,y=400})
 contains(preset,preset.parts.outline,3)
 local denseWords={}
 local labels={'Motion','Native','Shape','Flow','Ideas','Rhythm','Words','Stable','Curves','Clarity','Depth','Timing','Vector','Signal','Frames','Layers','Color','Space','Tempo','Design','Focus','Balance','Light','Scale'}
 for i,value in ipairs(labels)do local ceiling=i<=4 and (105-i*5) or 20+(i*13)%45;denseWords[i]={id=tostring(i),text=value,weight=ceiling,max_weight=ceiling}end
 local dense=C.word_cloud(scene,{shape='cloud',width=640,height=360,min_font_size=10,max_font_size=56,padding=2,words=denseWords,y=400})
 contains(dense,dense.parts.outline,2)
 assert(#dense.root.children==#denseWords,'a cloud must render only its declared words, without an outline or backdrop')
 for i,p in ipairs(dense.parts.words)do assert(dense.root.children[i]==p.root,'the cloud outline must remain non-rendered metadata')end
 local ink=0;for _,p in ipairs(dense.parts.words)do local b=box(p);ink=ink+b.w*b.h end
 local envelope=assert(dense.parts.outline):bounds();local coverage=ink/(envelope.width*envelope.height)
 assert(coverage>=.30,('declared per-word ceilings must fill the cloud with readable weighted text; coverage=%.3f'):format(coverage))
 local denseBefore=box(dense.parts.words[5])
 local overflow={};for i,v in ipairs(denseWords)do overflow[i]={id=v.id,text=v.text,weight=v.weight,max_weight=v.max_weight}end
 overflow[5].weight=overflow[5].max_weight+1
 rejects(scene,function()dense:set_state{words=overflow}end,'weights exceeding a declared per-word ceiling')
 near(box(dense.parts.words[5]).w,denseBefore.w,'invalid ceiling patch must preserve dense cloud geometry')
 overflow[5].weight=denseWords[5].weight;overflow[5].max_weight=overflow[5].max_weight+1
 rejects(scene,function()dense:set_state{words=overflow}end,'per-word maximum envelope changes')
 rejects(scene,function()C.word_cloud(scene,{shape='cloud',words={{id='bad',text='Bad',weight=30,max_weight=20}}})end,'invalid initial per-word weight ceilings')

 local frozen=rectangle(0,0,260,160)
 local copy=C.word_cloud(scene,{shape=frozen,width=260,height=160,min_font_size=12,max_font_size=24,words={{id='a',text='Frozen',weight=100}},y=400})
 local retainedOutline=assert(copy.parts.outline)
 frozen:clear();assert(retainedOutline:contains_rect(110,70,10,10),'source path mutation must not mutate the retained mask')
 rejects(scene,function() C.word_cloud(scene,{shape='triangle',words=words}) end,'unsupported shape names')
 rejects(scene,function() C.word_cloud(scene,{shape='cloud',shape_children=children,words=words}) end,'ambiguous outline sources')
 rejects(scene,function() C.word_cloud(scene,{shape=M.path(),words=words}) end,'empty masks')
 rejects(scene,function() C.word_cloud(scene,{shape=rectangle(700,700,50,50),words=words}) end,'outlines outside component bounds')
 rejects(scene,function() C.word_cloud(scene,{shape_children=function(s)s:image{src='image.png'}end,words=words}) end,'unsupported image outline children')
 rejects(scene,function() C.word_cloud(scene,{shape_children=function(s)s:video{src='video.mp4'}end,words=words}) end,'unsupported video outline children')
 rejects(scene,function() C.word_cloud(scene,{shape_children=function(s)s:path{data='not a path'}end,words=words}) end,'invalid SVG geometry')
 rejects(scene,function() C.word_cloud(scene,{shape_children=function(s)s:group{scale_x=0}:rectangle{width=100,height=100}end,words=words}) end,'singular child transforms')
 rejects(scene,function() C.word_cloud(scene,{shape_children=function(s)s:ellipse{width=100,height=100,x=M.state.time()}end,words=words}) end,'reactive outline children')
 rejects(scene,function() C.word_cloud(scene,{shape=rectangle(0,0,20,20),min_font_size=20,max_font_size=20,words={{id='a',text='Impossible word',weight=1}}}) end,'impossible shaped layout')
 animatedMask=rectangle(0,0,320,180):subtracted(rectangle(125,40,70,100))
 local animated=C.word_cloud(scene,{name='shaped-animated',shape=animatedMask,width=320,height=180,min_font_size=12,max_font_size=26,padding=3,
  words={{id='a',text='Stable',weight=M.state.time()*10},{id='b',text='Center',weight=100},{id='c',text='Hole',weight=70}},x=300,y=180})
 names(animated,'shaped-animated')
 local dynamicWords={{id='a',text='Stable',weight=M.state.time()*10},{id='b',text='Center',weight=100},{id='c',text='Hole',weight=70}}
 animated:set_state{words={{id='a',text='Stable',weight=100},{id='b',text='Center',weight=100},{id='c',text='Hole',weight=100}}}
 contains(animated,animatedMask,3)
 animated:set_state{words=dynamicWords}
 for i,p in ipairs(animated.parts.words) do local b=box(p);centers[i]={b.x+b.w/2,b.y+b.h/2} end
end}
local render=demo.render
local function find(node,name)
 if node.props and node.props['layer-id']==name then return node end
 for _,c in ipairs(node.children or {}) do local v=find(c,name);if v then return v end end
end
function demo.render(frame,props,format)
 local tree=render(frame,props,format);local boxes={}
 local retainedMask=assert(animatedMask)
 for i=1,3 do
  local a=find(tree,'shaped-animated-'..i).props
  near(a.x+a.width/2,centers[i][1],'weight changes must preserve shaped placement centers')
  near(a.y+a.height/2,centers[i][2],'weight changes must preserve shaped placement centers')
  assert(retainedMask:contains_rect(a.x-3,a.y-3,a.width+6,a.height+6),'animated word envelope must avoid the hole')
  for _,b in ipairs(boxes) do assert(a.x+a.width+6<=b.x+1e-5 or b.x+b.width+6<=a.x+1e-5 or a.y+a.height+6<=b.y+1e-5 or b.y+b.height+6<=a.y+1e-5,'animated padded words overlap') end
  boxes[#boxes+1]=a
 end
 return tree
end
return demo
