local M,C=Layercake,Layercake.components
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b)assert(math.abs(a-b)<.000001,tostring(a)..' differs from '..tostring(b))end
local live,nested,styled
local demo=M.composition{width=960,height=540,fps=60,duration_in_frames=480,setup=function(scene)
 live=C.keyboard_visualizer(scene,{x=10000,at=.3,duration=2,presses={
  {at=.2,duration=.3,'Control'},{at=.3,duration=.6,'Control'},{at=.4,'C'},
  {at=1,duration=.2,'RightControl','Right'},{at=1.5,duration=.2,'1','plus','backslash','semicolon'},
  {at=1.6,'NumpadPlus'}},layout='full',
  idle_color='#123456',active_color='#12ab34'})
 scene:sequence{start=.3,duration=2,setup=function(n)
  nested=C.keyboard_visualizer(n,{x=10000,at=.2,duration=1,presses={{at=.1,'C'}},idle_color='#123456',active_color='#12ab34'})
 end}
 styled=C.keyboard_visualizer(scene,{x=10000,font_weight=320,secondary_color='#112233',presses={},
  labels={Control='Control',semicolon='semi',plus='sum'},key_colors={C='#654321',backslash='#456789'}})
 for _,n in ipairs{styled.parts.title,styled.parts.badge,styled.parts.status,styled.parts.keys.Control.label}do
  assert(get(n,'font_weight')==320,'explicit keyboard font_weight ignored')
 end
 assert(get(styled.parts.keys.A.background,'fill')=='#ff112233','secondary_color ignored')
 assert(get(styled.parts.keys.C.background,'fill')=='#ff654321','per-key color lost')
 assert(get(styled.parts.keys.backslash.background,'fill')=='#ff456789','word key color lost')
 assert(get(styled.parts.keys.equals.label,'text')=='sum','plus label did not address the main equals key')
 styled:set_state{secondary_color='#223344'}
 assert(get(styled.parts.keys.A.background,'fill')=='#ff223344','secondary color edit ignored')
 styled:set_state{idle_color='#556677',secondary_color='#334455'}
 assert(get(styled.parts.keys.A.background,'fill')=='#ff556677','idle_color must override secondary_color')
 local count=0
 for key in pairs(styled.parts.keys)do count=count+1;assert(not key:match('^Key[A-Z]$')and key~='ControlLeft'and not key:find('[^%w_]'),'public key map uses physical codes or punctuation')end
 assert(count==87 and styled.parts.keys.Control and styled.parts.keys.C)
 assert(styled.layout.keys.C and styled.parts.keys['1'] and styled.parts.keys.semicolon)
 for _,map in ipairs{live.parts.keys,live.layout.keys}do
  assert(map.plus==map.equals and map.plus~=map.NumpadPlus)
  assert(rawget(map,'plus')==nil)
  assert(not map.ControlLeft and not map.KeyC and not map['+'] and not map['Numpad+'])
  local total=0;for key in pairs(map)do total=total+1;assert(not key:find('[^%w_]'),'punctuation in public key map')end
  assert(total==104,'key count changed')
 end
 local seen={};for _,id in ipairs(styled.layout.key_order)do seen[id]=true end
 assert(seen.C and seen.Control and seen.Left and seen.equals and seen.backslash and not seen.KeyC and not seen.plus,'key_order must use canonical names')
 for _,id in ipairs(live.layout.key_order)do assert(not id:find('[^%w_]'),'punctuation in key_order')end
 local before=#scene.children
 local bad={
  {presses={{at=0,keys={'C'}}}}, {presses={{at=0,'ControlLeft'}}}, {presses={{at=0,'KeyC'}}},
  {presses={{at=0,'+'}}}, {layout='full',presses={{at=0,'Numpad+'}}},
  {labels={KeyQ='Q'}},{key_colors={ControlLeft='#ffffff'}},
  {presses={{at=0}}},{presses={{at=0,'C','C'}}},{presses={{at=0,'Control','ControlLeft'}}},
  {presses={{at=0,[1]='C',[3]='V'}}},{presses={{at=0,[0]='C'}}},
  {presses={{at=0,[1.5]='C'}}},{presses={{at=0,'C',unknown=true}}},
  {presses={{at=0,'C',keys={'V'}}}},{presses={{at=0,42}}},
  {presses={{at=0,'Numpad1'}}},{presses={{at=3.9,'C'}}},
  {presses={{at=0,'NumpadPlus'}}},{layout='compact',presses={{at=0,'backtick'}}},
  {key_colors={NumpadPlus='#123456'}},
  {presses={{at=0,duration=0,'C'}}},{presses={{at=0/0,'C'}}},
  {labels={Control='A',ControlLeft='B'}},{key_colors={C='#123456',KeyC='#654321'}},
  {presses={{at=0,'equals','plus'}}},{presses={{at=0,'plus','='}}},
  {presses={{at=0,'backslash','\\'}}},{presses={{at=0,'semicolon','Semicolon'}}},
  {layout='full',presses={{at=0,'NumpadPlus','Numpad+'}}},
  {labels={equals='A',plus='B'}},{key_colors={backslash='#123456',['\\']='#654321'}},
 }
 for _,o in ipairs(bad)do
  assert(not pcall(function()C.keyboard_visualizer(scene,o)end),'malformed keyboard input accepted')
  assert(#scene.children==before,'rejected keyboard input allocated nodes')
 end
 local text=get(styled.parts.keys.Control.label,'text')
 assert(not pcall(function()styled:set_state{x=20,labels={Control='BAD'},secondary_color='invalid'}end),'invalid keyboard patch accepted')
 assert(get(styled.parts.keys.Control.label,'text')==text,'invalid keyboard patch changed label');near(get(styled.root,'x'),10000)
end}
local render=demo.render
function demo.render(frame,inputs,format)
 local tree=render(frame,inputs,format)
 local function down(c,id,expected)
  assert(get(c.parts.keys[id].background,'fill')==(expected and '#ff12ab34' or '#ff123456'),'wrong hold state for '..id..' at '..frame)
 end
 down(live,'Control',frame>=30 and frame<72)
 down(live,'C',frame>=42 and frame<60)
 down(live,'RightControl',frame>=78 and frame<90)
 down(live,'Right',frame>=78 and frame<90)
 down(live,'1',frame>=108 and frame<120)
 down(live,'semicolon',frame>=108 and frame<120)
 down(live,'backslash',frame>=108 and frame<120)
 down(live,'equals',frame>=108 and frame<120)
 down(live,'NumpadPlus',frame>=114 and frame<132)
 if frame>=18 and frame<138 then down(nested,'C',frame>=36 and frame<54)end
 return tree
end
return demo
