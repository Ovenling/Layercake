local M,C=Layercake,Layercake.components
local boundary
local names={'coin_flip','prize_wheel'}
local selected,live,explicit,nested
local snapshots={}
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b,message)assert(math.abs(a-b)<.001,(message or 'geometry differs')..': '..tostring(a)..' / '..tostring(b))end
local function snapshot(c)
 local out={}
 local function add(n,keys)for _,k in ipairs(keys)do out[#out+1]=tostring(get(n,k))end end
 if selected=='coin_flip'then
  add(c.parts.coin,{'x','y','rotation'});add(c.parts.surface,{'x','scale_x'});add(c.parts.heads.root,{'opacity'});add(c.parts.tails.root,{'opacity'})
 elseif selected=='prize_wheel'then add(c.parts.wheel,{'rotation'});add(c.parts.readout,{'text'})
 end
 return table.concat(out,'|')
end
local function rejectConstruction(scene,name,opts)
 local count=#scene.children
 assert(not pcall(function()C[name](scene,opts)end),name..' accepted invalid construction')
 assert(#scene.children==count,name..' invalid construction allocated nodes')
end
local invalid={
 coin_flip={{result='edge'},{turns=1.5},{coin_size=1000},{arc_height=-1},{heads_content=3},{heads_symbol=4},{tails_symbol=false},
  {heads_icon='not-a-real-icon'},{tails_icon='../bird'},{heads_icon=false}},
 prize_wheel={{segments={}},{result=9},{segments={{id='a'},{id='a'}}},{turns=-1}},
}
local demo=M.composition{width=704,height=464,fps=60,duration_in_frames=480,
 inputs={component=M.inputs.enum{choices=names,default='coin_flip'}},
 setup=function(scene,inputs)
  selected=inputs.component
  assert(type(C[selected])=='function','missing play object: '..selected)
  live=C[selected](scene,{x=32,y=32,width=640,height=400,at=.5,duration=5.5})
  explicit=C[selected](scene,{x=10000,width=640,height=400,progress=0,at=.5,duration=5.5})
  assert(live.root and live.parts and live.layout and live.add and live.set_state,'incomplete play object handle')
  for _,bad in ipairs(invalid[selected])do rejectConstruction(scene,selected,bad)end
  rejectConstruction(scene,selected,{unrecognized=true})
  local before=snapshot(explicit)
  for _,patch in ipairs{{x=123,progress=2},{x=123,duration=0},{x=123,width=650},{x=123,unrecognized=true}}do
   assert(not pcall(function()explicit:set_state(patch)end),'invalid patch accepted')
   near(get(explicit.root,'x'),10000,'invalid patch changed placement')
   assert(snapshot(explicit)==before,'invalid patch changed visible geometry')
  end
  if selected=='coin_flip'then
   assert(live.parts.heads.icon and live.parts.tails.icon,'coin faces need bundled Lucide icons')
   assert(live.parts.heads.icon.type=='Path' and live.parts.tails.icon.type=='Path','coin icons must be editable native paths')
   assert(get(live.parts.heads.icon,'data')~=get(live.parts.tails.icon,'data'),'heads and tails need distinct icons')
   for _,side in ipairs{'heads','tails'}do
    local icon=live.parts[side].icon
    near(get(icon,'x')+12,get(live.parts.coin,'width')/2,'coin icon is not centered')
    near(get(icon,'opacity'),1,'default coin icon must be visible')
    near(get(live.parts[side].symbol,'opacity'),0,'default lettering must be hidden')
    assert(get(icon,'stroke_width')>0 and get(icon,'stroke_cap')=='round','Lucide outlines need rounded strokes')
   end
   local previousIcon=get(explicit.parts.heads.icon,'data')
   explicit:set_state{heads_icon='crown',tails_icon='feather'}
   assert(get(explicit.parts.heads.icon,'data')~=previousIcon,'custom coin icon did not update')
   local validIcon=get(explicit.parts.heads.icon,'data')
   assert(not pcall(function()explicit:set_state{heads_icon='not-a-real-icon',x=321}end),'invalid icon patch accepted')
   assert(get(explicit.parts.heads.icon,'data')==validIcon and get(explicit.root,'x')==10000,'invalid icon patch must stay atomic')
   explicit:set_state{heads_symbol='A',tails_symbol='B'}
   assert(get(explicit.parts.heads.symbol,'text')=='A' and get(explicit.parts.tails.symbol,'text')=='B','custom coin letters did not update')
   near(get(explicit.parts.heads.icon,'opacity'),0,'custom lettering must replace icons')
   near(get(explicit.parts.heads.symbol,'opacity'),1,'custom lettering must be visible')
   explicit:set_state{heads_symbol='',tails_symbol=''}
   near(get(explicit.parts.heads.icon,'opacity'),1,'empty lettering must restore icons')
   local calls=0
   local custom=C.coin_flip(scene,{x=10000,width=240,height=200,progress=1,heads_content=function(n,w,h)calls=calls+1;n:rectangle{width=w*2,height=h*2,fill='#ff0000'}end,
    tails_content=function(n,w,h)calls=calls+1;n:rectangle{width=w*2,height=h*2,fill='#00ff00'}end})
   assert(custom.parts.heads.mask.type=='Mask' and custom.parts.tails.mask.type=='Mask','coin artwork must have circular masks')
   for _,result in ipairs{'heads','tails'}do custom:set_state{result=result};near(get(custom.parts[result].root,'opacity'),1,'chosen coin side is not visible');near(get(custom.parts.surface,'scale_x'),1)end
   for _,side in ipairs{'heads','tails'}do
    near(get(custom.parts[side].symbol,'opacity'),0,'custom artwork did not hide default letter')
    near(get(custom.parts[side].icon,'opacity'),0,'custom artwork did not hide default icon')
    near(get(custom.parts[side].icon_fill,'opacity'),0,'custom artwork did not hide filled icon details')
    near(get(custom.parts[side].label,'opacity'),0,'custom artwork did not hide default label')
   end
   custom:set_state{progress=.23};custom:set_state{progress=.8};assert(calls==2,'coin callbacks ran during seeking')
   assert(not pcall(function()custom:set_state{heads_content=function()end}end),'coin callback changed after setup')
   custom:set_state{heads_label=string.rep('W',500)}
   assert(#get(custom.parts.heads.label,'text')<500,'oversized coin label escaped its fitted box')
   local low=C.coin_flip(scene,{x=10000,width=640,height=400,coin_size=240,arc_height=0,progress=.835})
   assert(get(low.parts.shadow,'width')<=240*1.1,'zero-height toss amplified the landing shadow')
   assert(get(low.parts.shadow,'x')>=0 and get(low.parts.shadow,'x')+get(low.parts.shadow,'width')<=640,'coin shadow left its canvas')
  elseif selected=='prize_wheel'then
   explicit:set_state{progress=1}
   for result=1,8 do
    explicit:set_state{result=result}
    local angle=(result-1)*45+get(explicit.parts.wheel,'rotation')
    near(math.sin(angle*math.pi/180),0,'chosen segment is not centered on pointer')
    near(math.cos(angle*math.pi/180),1,'chosen segment stopped opposite pointer')
    assert(get(explicit.parts.readout,'text')==get(explicit.parts.segments[result].label,'text'),'result readout disagrees with selected segment')
   end
  end
  if selected=='prize_wheel'then
   scene:sequence{start=.3,duration=1.2,setup=function(n)
    boundary=C.prize_wheel(n,{x=10000,at=.1,duration=.3,segments={{id='a',label='A'},{id='b',label='B'}},result=2})
   end}
  end
  explicit:set_state{progress=0}
  -- A nested local clock must produce the same local pose as the top-level one.
  scene:sequence{start=1,duration=7,setup=function(n)nested=C[selected](n,{x=10000,width=640,height=400,at=.5,duration=5.5})end}
 end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition)
 if selected=='prize_wheel'and frame==42 then assert(get(boundary.parts.readout,'text')=='B','exact nested wheel endpoint not complete')end
 local current=snapshot(live)
 if snapshots[frame]then assert(current==snapshots[frame],'reverse/repeated seek changed play object')else snapshots[frame]=current end
 if frame>=60 and snapshots[frame-60]then assert(snapshot(nested)==snapshots[frame-60],'play object lost its nested local clock')end
 return tree
end
return demo
