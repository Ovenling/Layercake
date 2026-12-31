local M,C=Layercake,Layercake.components
local function near(a,b,message) assert(math.abs(a-b)<1e-5,message or (tostring(a)..' ~= '..tostring(b))) end
local function prop(n,k) return n:_property_value(k) end
local function rejects(fn,message) assert(not pcall(fn),message) end
local function rejectsWithoutNodes(scene,fn,message)
 local count=#scene.children
 rejects(fn,message)
 assert(#scene.children==count,message..' must not attach native nodes')
end
local animatedShape,animatedCenter
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=210,setup=function(scene)
 -- A horizontal baseline catches accidental ascent offsets, normalized-distance
 -- offsets, wrong tangent signs, and glyph placement based on byte positions.
 local path=M.path():move_to(10,80):line_to(610,80)
 local shaped=M.text.shapes('Aé',{font_size=30,font_weight=500})
 local text=C.text_on_path(scene,{text='Aé',path=path,width=640,height=160,font_size=30,font_weight=500,offset=20,spacing=5,normal_offset=3})
 assert(#text.parts.glyphs==2,'path text must use Unicode graphemes')
 for i,g in ipairs(text.parts.glyphs) do
  near(prop(g.root,'x'),30+shaped.glyphs[i].x+shaped.glyphs[i].width/2+(i-1)*5,'line glyph distance must be in pixels')
  near(prop(g.root,'y'),83,'normal offset must use the path normal')
  near(prop(g.root,'rotation'),0,'horizontal text must have a horizontal tangent')
  near(prop(g.ink,'y'),-shaped.ascent,'the path must coincide with the text baseline')
  g.root:set{name='path-glyph-'..i}
 end
 local first=text.parts.glyphs[1].root
 text:set_state{offset=45,spacing=8,color='#f2cb77'}
 near(prop(first,'x'),55+shaped.glyphs[1].width/2)
 local before=prop(first,'x')
 rejects(function() text:set_state{offset=0/0} end,'nonfinite offsets must fail')
 near(prop(first,'x'),before,'invalid offset patch must roll back')
 rejects(function() text:set_state{text='different'} end,'path text topology must stay fixed')
 rejects(function() text:set_state{path=M.path():move_to(0,0):line_to(10,10)} end,'path replacement must fail')
 assert(first==text.parts.glyphs[1].root,'patches must retain glyph nodes')
 local unicode=C.text_on_path(scene,{text='é 👩‍👩‍👦',path=path,font_size=30,y=450})
 assert(#unicode.parts.glyphs==3,'combining accents and ZWJ emoji must remain graphemes')
 local vertical=C.text_on_path(scene,{text='A',path=M.path():move_to(50,10):line_to(50,300),font_size=30,normal_offset=4,y=450})
 near(prop(vertical.parts.glyphs[1].root,'x'),46)
 near(prop(vertical.parts.glyphs[1].root,'rotation'),90,'vertical tangent must follow screen coordinates')
 local circle=C.text_on_path(scene,{text='ORBIT',preset='circle',width=240,height=240,radius=80,cx=120,cy=120,font_size=28,offset=M.state.time()*25,x=700})
 circle.parts.glyphs[1].root:set{name='circle-first'}
 rejects(function() C.text_on_path(scene,{text='bad',path=M.path()}) end,'zero length paths must fail')
 rejects(function() C.text_on_path(scene,{text='x',preset='unknown'}) end,'unknown presets must fail')
 rejects(function() C.text_on_path(scene,{text='x',preset='circle',radius=-1}) end,'negative circle radii must fail')
 rejectsWithoutNodes(scene,function() C.text_on_path(scene,{text='x',path=path,spacing=-1}) end,'negative spacing')
 rejectsWithoutNodes(scene,function() C.text_on_path(scene,{text='x',path=path,align='invalid'}) end,'invalid alignment')
 rejectsWithoutNodes(scene,function() C.text_on_path(scene,{text='x',path=path,offset='invalid'}) end,'invalid offset')
 local source={{id='motion',text='Motion',weight=90},{id='native',text='Native',weight=75},{id='retained',text='Retained',weight=55},{id='curves',text='Curves',weight=35},{id='seek',text='Seek',weight=20}}
 local cloud=C.word_cloud(scene,{x=10,y=165,width=610,height=185,words=source,min_font_size=14,max_font_size=38,padding=5})
 local handles,centers={},{}
 for i,p in ipairs(cloud.parts.words) do handles[i]=p.root;p.root:set{name='cloud-'..source[i].id} end
 local function checkCloud()
  local boxes={}
  for i,p in ipairs(cloud.parts.words) do
   assert(cloud.parts.by_id[source[i].id]==p,'IDs must map to their retained parts')
   assert(p.root==handles[i],'weight changes must not recreate nodes')
   local a={x=prop(p.root,'x'),y=prop(p.root,'y'),w=prop(p.root,'width'),h=prop(p.root,'height')}
   assert(a.w>0 and a.h>0,'every cloud word must remain visible')
   assert(a.x>=-1e-5 and a.y>=-1e-5 and a.x+a.w<=610+1e-5 and a.y+a.h<=185+1e-5,'word ink must stay inside the cloud')
   local center={a.x+a.w/2,a.y+a.h/2}
   if centers[i] then near(center[1],centers[i][1],'weight changes must retain horizontal centers');near(center[2],centers[i][2],'weight changes must retain vertical centers') else centers[i]=center end
   for _,b in ipairs(boxes) do assert(a.x+a.w<=b.x+1e-5 or b.x+b.w<=a.x+1e-5 or a.y+a.h<=b.y+1e-5 or b.y+b.h<=a.y+1e-5,'cloud word ink must never overlap') end
   boxes[#boxes+1]=a
  end
 end
 checkCloud()
 local big=prop(cloud.parts.by_id.motion.root,'width')
 for _,weights in ipairs{{0,100,25,50,80},{100,100,100,100,100},{10,20,30,40,50}} do
  local words={};for i,s in ipairs(source) do words[i]={id=s.id,text=s.text,weight=weights[i]} end
  cloud:set_state{words=words};checkCloud()
 end
 assert(prop(cloud.parts.by_id.motion.root,'width')<big,'smaller weights must visibly shrink the word')
 local width=prop(cloud.parts.by_id.motion.root,'width')
 rejects(function() cloud:set_state{words={{id='motion',text='Motion',weight=-1}}} end,'invalid cloud patch must fail')
 near(prop(cloud.parts.by_id.motion.root,'width'),width,'cloud patches must roll back atomically')
 local changed={};for i,s in ipairs(source) do changed[i]={id=s.id,text=s.text,weight=s.weight} end
 changed[2].id='motion';rejects(function() cloud:set_state{words=changed} end,'duplicate IDs must fail')
 changed[2].id='native';changed[2].text='Changed';rejects(function() cloud:set_state{words=changed} end,'word text must stay fixed')
 changed[2].text='Native';changed[2].weight=101;rejects(function() cloud:set_state{words=changed} end,'weights beyond the declared envelope must fail')
 rejects(function() C.word_cloud(scene,{words={{id='a',text='A',weight=1},{id='a',text='B',weight=2}}}) end,'duplicate initial IDs must fail')
 rejects(function() C.word_cloud(scene,{width=10,height=10,min_font_size=20,words={{id='a',text='Impossible',weight=1}}}) end,'impossible layouts must fail instead of dropping words')
 rejects(function() C.word_cloud(scene,{words={[2]={id='a',text='A',weight=1}}}) end,'sparse cloud arrays must fail')
 animatedShape=M.text.shapes('Stable',{font_size=45,font_weight=600})
 rejectsWithoutNodes(scene,function() C.word_cloud(scene,{words={{id='a',text='Visible',weight=-1}}}) end,'negative initial word weight')
 rejectsWithoutNodes(scene,function() C.word_cloud(scene,{words={{id='a',text='Visible',weight=101}}}) end,'excessive initial word weight')
 local animated=C.word_cloud(scene,{name='animated-cloud',x=700+M.state.time()*5,opacity=M.state.derived(function()return .5+M.state.time():get()*.05 end),width=480,height=250,max_font_size=45,words={{id='a',text='Stable',weight=M.state.time()*10},{id='b',text='Seeking',weight=70}}})
 animated.parts.by_id.a.root:set{name='animated-word'}
 animated.parts.by_id.b.root:set{name='animated-other'}
 local ar=animated.parts.by_id.a.root
 animatedCenter={prop(ar,'x')+prop(ar,'width')/2,prop(ar,'y')+prop(ar,'height')/2}
 local identities={}
 for _,parts in ipairs{text.parts.glyphs,unicode.parts.glyphs,vertical.parts.glyphs,circle.parts.glyphs,cloud.parts.words,animated.parts.words} do
  for _,p in ipairs(parts) do
   for _,node in ipairs{p.root,p.ink} do
    assert(not identities[node],'all retained typography nodes need distinct handles');identities[node]=true
   end
  end
 end
end}
local render=demo.render
local function find(node,name)
 if node.props and node.props['layer-id']==name then return node end
 for _,child in ipairs(node.children or {}) do local found=find(child,name);if found then return found end end
end
function demo.render(frame,props,format)
 local tree=render(frame,props,format)
 local wrapper=find(tree,'animated-cloud').props
 local a=find(tree,'animated-word').props
 local b=find(tree,'animated-other').props
 local time=frame/(format.fps or 30)
 near(wrapper.x,700+time*5,'constructor root translation must stay reactive')
 near(wrapper.opacity,.5+time*.05,'constructor root opacity must stay reactive')
 local expectedScale=(16+29*math.sqrt(time/10))/45
 near(a.width,animatedShape.ink_bounds.width*expectedScale,'animated cloud weight must sample absolute time')
 near(a.x+a.width/2,animatedCenter[1],'animated word horizontal center must remain stable')
 near(a.y+a.height/2,animatedCenter[2],'animated word vertical center must remain stable')
 for _,p in ipairs{a,b} do assert(p.x>=0 and p.y>=0 and p.x+p.width<=480+1e-5 and p.y+p.height<=250+1e-5,'animated cloud ink must remain inside bounds') end
 assert(a.x+a.width<=b.x+1e-5 or b.x+b.width<=a.x+1e-5 or a.y+a.height<=b.y+1e-5 or b.y+b.height<=a.y+1e-5,'animated cloud words must not overlap')
 return tree
end
return demo
