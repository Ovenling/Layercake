local M,C=Layercake,Layercake.components
local props,calls={},0
local nested,folder
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b,k)assert(math.abs(a-b)<.001,k..': '..tostring(a)..' / '..tostring(b))end
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 local progress=M.state.derived(function(ctx)return math.max(0,math.min(1,ctx.time/3))end)
 local name='folder_files'
 assert(type(C[name])=='function','missing paper prop: '..name)
 local default=C[name](scene,{})
 default.root:set{x=8000}
 assert(default.root.type=='Group','default builder must construct native retained content')
 local large=C[name](scene,{x=20000,width=4096,height=4096})
 assert(large.layout.width==4096 and large.layout.height==4096,'legal maximum dimensions rejected the derived default font')
 props[name]=C[name](scene,{x=1000,width=600,height=340,progress=progress})
 props[name].root:set{name='paper-'..name}
 folder=C.folder_files(scene,{x=20,y=10,width=500,height=320,progress=progress,files={{id='one',label='A retained file',content=function(slot,w,h)
  calls=calls+1;assert(slot.add.charts and slot.add.diagrams,'bound callback namespaces missing')
  slot:rectangle{x=-20,y=-20,width=w+40,height=h+40,fill='#88bbdd'}
  nested=slot.add:number_display{width=w,height=60,value=progress*100,font_size=26}
 end}}})
 assert(calls==1,'callbacks must run once')
 local before=#scene.children
 for _,o in ipairs{{width=-1},{progress=2},{duration=0},{color='bad color'},{font_size=12.5},{font_family=5}}do
  assert(not pcall(function()C[name](scene,o)end),name..' accepted invalid options')
  assert(#scene.children==before,'invalid builder attached a root')
 end
 for _,patch in ipairs{{width=601},{progress=-1},{duration=0},{color='bad color'}}do
  assert(not pcall(function()props[name]:set_state(patch)end),name..' accepted invalid state')
 end
 assert(not pcall(function()C.folder_files(scene,{files={{id='one',content=4}}})end),'malformed paper content accepted')
 assert(#scene.children==before,'invalid records attached a root')
 for _,bad in ipairs{string.rep('a',65537),string.char(255)}do
  local patch={files={{id='brief',label=bad},{id='notes'},{id='draft'}}}
  assert(not pcall(function()C[name](scene,patch)end),'native-invalid text accepted by construction')
  assert(#scene.children==before,'native-invalid text attached a partial root')
  assert(not pcall(function()props[name]:set_state(patch)end),'native-invalid text patch did not roll back')
 end
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition);local p=math.max(0,math.min(1,frame/90))
 assert(calls==1,'callback ran during playback')
 assert(get(nested.parts.value,'text')==M.text.format_number(p*100,{decimals=0}),'nested component time mismatch')
 near(get(props.folder_files.parts.files.brief.root,'rotation'),-7*p,'file fan rotation')
 near(get(props.folder_files.parts.files.brief.root,'anchor_y'),340*.53,'file fan anchor must use pixels')
 assert(folder.parts.files.one.content.root.type=='Clip','file callback slot is not clipped')
 if p==1 then near(get(props.folder_files.parts.front,'opacity'),1,'folder front disappeared')end
 return tree
end
return demo
