-- Layout contracts use native nodes: misplaced function keys, rectangular ISO
-- Enter keys, missing numpad targets, overlapping voice regions, and mutable
-- fixed layouts must all fail here.
local M,C=Layercake,Layercake.components
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b)assert(math.abs(a-b)<.00001,tostring(a)..' differs from '..tostring(b))end
local function count(value)local n=0;for _ in pairs(value)do n=n+1 end;return n end
local function overlap(a,b)
 return a.x+a.width>b.x+.01 and b.x+b.width>a.x+.01 and a.y+a.height>b.y+.01 and b.y+b.height>a.y+.01
end
local function polygonsOverlap(a,b)
 for _,polygon in ipairs{a,b}do
  for i,p in ipairs(polygon)do
   local next=polygon[i%#polygon+1];local nx,ny=next[2]-p[2],p[1]-next[1]
   local amin,amax,bmin,bmax=math.huge,-math.huge,math.huge,-math.huge
   for _,v in ipairs(a)do local d=v[1]*nx+v[2]*ny;amin,amax=math.min(amin,d),math.max(amax,d)end
   for _,v in ipairs(b)do local d=v[1]*nx+v[2]*ny;bmin,bmax=math.min(bmin,d),math.max(bmax,d)end
   if amax<=bmin+.01 or bmax<=amin+.01 then return false end
  end
 end
 return true
end
local keyboards,voices,stable={},{},{}
local keyboardSizes={tkl={880,390,480,220,87},full={1080,390,600,220,104},
 iso_tkl={880,390,480,220,87},iso={1080,390,600,220,104},compact={720,320,360,190,61},split={920,430,540,260,62}}
local voiceSizes={card={640,280,320,180},compact={520,180,300,150},
 vertical={300,440,220,320},minimal={560,150,300,120}}
local function expectedKeys(kind)
 local keys={'backtick','minus','equals','Backspace','Tab','left_bracket','right_bracket','backslash',
  'CapsLock','semicolon','apostrophe','Enter','Shift','comma','period','slash','RightShift',
  'Control','Meta','Alt','Space','RightAlt','RightMeta','Menu','RightControl'}
 for letter in ('ABCDEFGHIJKLMNOPQRSTUVWXYZ'):gmatch('.')do keys[#keys+1]=letter end
 for digit=0,9 do keys[#keys+1]=tostring(digit) end
 if kind=='compact'then keys[1]='Escape'
 elseif kind=='split'then keys[#keys+1]='Escape'
 else
  for _,id in ipairs{'Escape','PrintScreen','ScrollLock','Pause','Insert','Home','PageUp','Delete','End','PageDown','Up','Left','Down','Right'}do keys[#keys+1]=id end
  for i=1,12 do keys[#keys+1]='F'..i end
 end
 if kind=='iso' or kind=='full'then
  for _,id in ipairs{'NumLock','NumpadDivide','NumpadMultiply','NumpadMinus','NumpadPlus','NumpadEnter','NumpadDecimal'}do keys[#keys+1]=id end
  for digit=0,9 do keys[#keys+1]='Numpad'..digit end
 end
 return keys
end
local demo=M.composition{width=960,height=540,fps=60,duration_in_frames=360,
 inputs={keyboard=M.inputs.enum{choices={'tkl','full','iso_tkl','iso','compact','split'},default='tkl'},
  voice=M.inputs.enum{choices={'card','compact','vertical','minimal'},default='card'}},setup=function(scene,inputs)
 local default=C.keyboard_visualizer(scene,{x=10000,presses={}})
 near(default.layout.keys.F12.x+default.layout.keys.F12.width,
  default.layout.keys.Backspace.x+default.layout.keys.Backspace.width)
 for _,name in ipairs{inputs.keyboard}do
  local size=keyboardSizes[name]
  local events={{at=1,duration=1,name=='full' and 'NumpadEnter' or name=='iso' and 'Shift' or 'A'}}
  local ids=expectedKeys(name)
  for i=1,#ids,16 do local keys={};for j=i,math.min(#ids,i+15)do keys[#keys+1]=ids[j]end;events[#events+1]={at=2.5,duration=.5,table.unpack(keys)}end
  local c=C.keyboard_visualizer(scene,{x=10000,layout=name,at=0,duration=4,
   presses=events,
   labels={Q='CUSTOM'},key_colors={Q='#123456'},idle_color='#1f2937',active_color='#12ab34'})
  keyboards[name]=c;stable[#stable+1]={c=c,count=#c.parts.content.children}
  assert(c.layout.kind==name,'layout identity missing');near(c.layout.width,size[1]);near(c.layout.height,size[2])
  assert(count(c.parts.keys)==size[5],'layout has missing or duplicate keys: '..name)
  assert(get(c.parts.keys.Q.label,'text')~='Q','custom key label lost')
  assert(get(c.parts.keys.Q.background,'fill')=='#ff123456','custom key color lost')
  for id,b in pairs(c.layout.keys)do
   assert(c.parts.keys[id] and b.bounds and b.points,'key bounds/geometry missing')
   assert(b.bounds.x>=0 and b.bounds.y>=0 and b.bounds.x+b.bounds.width<=c.layout.width and b.bounds.y+b.bounds.height<=c.layout.height,'key escapes canvas: '..id)
  end
  if name=='tkl' or name=='full' or name=='iso_tkl' or name=='iso'then
   near(c.layout.keys.F12.x+c.layout.keys.F12.width,c.layout.keys.Backspace.x+c.layout.keys.Backspace.width)
  end
  if name=='iso_tkl' or name=='iso'then
   local enter=c.layout.keys.Enter
   assert(c.parts.keys.Enter.background.type=='Path' and #enter.points==6,'ISO Enter must be a six-sided native path')
   assert(enter.height>c.layout.keys.A.height*1.8,'ISO Enter must span two rows')
   assert(not c.parts.keys.IntlBackslash,'extra key remains beside left Shift')
   near(c.layout.keys.Shift.width,c.layout.keys.A.width+1.25*(c.layout.keys.S.x-c.layout.keys.A.x))
  end
  if name=='full' or name=='iso'then
   for _,id in ipairs{'NumLock','NumpadDivide','NumpadMultiply','NumpadMinus','NumpadPlus','NumpadEnter','NumpadDecimal',
    'Numpad0','Numpad1','Numpad2','Numpad3','Numpad4','Numpad5','Numpad6','Numpad7','Numpad8','Numpad9'}do
    assert(c.parts.keys[id],'numpad key missing: '..id)
   end
   assert(c.layout.keys.NumpadEnter.height>c.layout.keys.Numpad1.height*1.8,'numpad Enter must span two rows')
   assert(c.layout.keys.NumpadPlus.height>c.layout.keys.Numpad9.height*1.8,'numpad plus must span two rows')
   assert(c.layout.keys.Numpad0.width>c.layout.keys.Numpad1.width*1.8,'numpad zero must span two columns')
  end
  if name=='split'then
   assert(get(c.parts.keys.A.root,'rotation')<0 and get(c.parts.keys.L.root,'rotation')>0,'split halves are not angled')
   assert(c.layout.keys.Space.bounds.y>c.layout.keys.B.bounds.y+c.layout.keys.B.bounds.height,'split thumb cluster missing')
   assert(c.layout.keys.Y.bounds.x-c.layout.keys.T.bounds.x>c.layout.keys.T.width*2,'split center gap missing')
   local ids=c.layout.key_order
   for i=1,#ids do for j=i+1,#ids do
    assert(not polygonsOverlap(c.layout.keys[ids[i]].corners,c.layout.keys[ids[j]].corners),'split keycaps overlap: '..ids[i]..'/'..ids[j])
   end end
  end
  local small=C.keyboard_visualizer(scene,{x=10000,layout=name,width=size[3],height=size[4],presses={}})
  for id,b in pairs(small.layout.keys)do
   assert(b.bounds.x>=0 and b.bounds.y>=0 and b.bounds.x+b.bounds.width<=size[3] and b.bounds.y+b.bounds.height<=size[4],'minimum key bounds escaped: '..name..'/'..id)
  end
  local before=#scene.children
  for _,bad in ipairs{{width=size[3]-1},{height=size[4]-1},{layout='unknown'}}do
   bad.layout=bad.layout or name
   assert(not pcall(function()C.keyboard_visualizer(scene,bad)end),'invalid keyboard layout accepted')
   assert(#scene.children==before,'invalid keyboard allocated nodes')
  end
  assert(not pcall(function()c:set_state{x=1,labels={Q='BAD'},layout=name=='tkl' and 'full' or 'tkl'}end),'fixed keyboard layout changed')
  near(get(c.root,'x'),10000);assert(get(c.parts.keys.Q.background,'fill')=='#ff123456','invalid layout patch changed state')
 end
 local before=#scene.children
 for _,options in ipairs{{layout='tkl',presses={{at=0,duration=1,'Numpad0'}}},
  {layout='full',labels={IntlBackslash='wrong'}},{layout='compact',key_colors={F1='#fff'}},
  {layout='split',presses={{at=0,duration=1,'Up'}}},
  {presses={{at=0,duration=1,'A',typo=true}}}}do
  assert(not pcall(function()C.keyboard_visualizer(scene,options)end),'key from another layout or unsupported record field accepted')
  assert(#scene.children==before,'invalid key allocated nodes')
 end
 for _,name in ipairs{inputs.voice}do
  local size=voiceSizes[name]
  local c=C.voice_note(scene,{x=10000,layout=name,at=0,duration=4,total_seconds=20,count=8,samples={0,.25,.5,1,0,.25,.5,1}})
  voices[name]=c;stable[#stable+1]={c=c,count=#c.parts.content.children}
  assert(c.layout.kind==name,'voice layout identity missing');near(c.layout.width,size[1]);near(c.layout.height,size[2])
  local small=C.voice_note(scene,{x=10000,layout=name,width=size[3],height=size[4],count=256,show_transcript=true,
   speaker=string.rep('Long speaker ',20),title=string.rep('A long title ',20),transcript=string.rep('A long transcript. ',100),total_seconds=86400})
  local wave=small.layout.waveform
  local textBoxes={}
  for _,key in ipairs{'title','speaker','initials','elapsed','total','transcript'}do
   local n=small.parts[key]
   local box={x=get(n,'x'),y=get(n,'y'),width=get(n,'width'),height=get(n,'height')}
   if get(n,'opacity')~=0 then
    assert(box.x>=0 and box.y>=0 and box.x+box.width<=size[3] and box.y+box.height<=size[4],'minimum voice text escapes canvas: '..name..'/'..key)
    assert(not overlap(box,wave),'voice text overlaps waveform: '..name..'/'..key)
    for _,other in ipairs(textBoxes)do assert(not overlap(box,other),'voice text regions overlap: '..name..'/'..key)end
    textBoxes[#textBoxes+1]=box
   end
  end
  for _,bar in ipairs(small.parts.bars)do
   assert(get(bar,'x')>=wave.x and get(bar,'x')+get(bar,'width')<=wave.x+wave.width,'maximum bar count escapes waveform')
  end
  for _,initials in ipairs{'MC','gy','Åj',''}do
   c:set_state{initials=initials}
   local n=c.parts.initials
   local shape=M.text.shapes(get(n,'text'),{font_size=get(n,'font_size'),font_family=get(n,'font_family'),font_weight=get(n,'font_weight')})
   local ink=shape.ink_bounds
   near(get(n,'y')+ink.y+shape.ascent-shape.line_ascent+ink.height/2,c.layout.avatar.y+c.layout.avatar.height/2)
  end
  c:set_state{initials='MC'}
  assert(not overlap(small.layout.button,wave),'voice controls overlap waveform')
  local beforeVoice=#scene.children
  for _,bad in ipairs{{width=size[3]-1},{height=size[4]-1},{layout='unknown'}}do
   bad.layout=bad.layout or name
   assert(not pcall(function()C.voice_note(scene,bad)end),'invalid voice layout accepted')
   assert(#scene.children==beforeVoice,'invalid voice allocated nodes')
  end
  assert(not pcall(function()c:set_state{x=1,speaker='BAD',layout=name=='card' and 'vertical' or 'card'}end),'fixed voice layout changed')
  near(get(c.root,'x'),10000)
 end
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition)
 for _,entry in ipairs(stable)do assert(#entry.c.parts.content.children==entry.count,'layout sampling allocated nodes')end
 local down=(frame>=60 and frame<120)or(frame>=150 and frame<180)
 for name,c in pairs(keyboards)do
  local key=name=='full' and 'NumpadEnter' or name=='iso' and 'Shift' or 'A'
  assert(get(c.parts.keys[key].background,'fill')==(down and '#ff12ab34' or '#ff1f2937'),'layout press/release failed: '..name)
  if frame>=150 and frame<180 then
   for _,id in ipairs(expectedKeys(name))do assert(get(c.parts.keys[id].background,'fill')=='#ff12ab34','valid key did not press: '..name..'/'..id)end
  end
 end
 for name,c in pairs(voices)do
  if frame==120 then assert(get(c.parts.elapsed,'text')=='0:10','voice clock failed: '..name)end
  near(get(c.parts.playhead,'x'),c.layout.waveform.x+c.layout.waveform.width*math.min(1,frame/240))
  assert(get(c.parts.bars[4],'height')>get(c.parts.bars[3],'height'),'voice source samples lost: '..name)
 end
 return tree
end
return demo
