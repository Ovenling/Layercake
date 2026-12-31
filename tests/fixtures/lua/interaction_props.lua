-- Native contracts: timed contacts and chords, source-backed waveform amplitude,
-- rejected late input, and parent-local clocks.
local M,C=Layercake,Layercake.components
for _,name in ipairs{'gesture_demonstrator','keyboard_visualizer','voice_note'}do
 assert(type(C[name])=='function','missing interaction prop '..name)
end
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b)assert(math.abs(a-b)<.00001,tostring(a)..' differs from '..tostring(b))end
local gesture,keyboard,voice,empty,reactive,late
local stable={}
local delayedKeyboard,progressKeyboard,fractionalKeyboard
local demo=M.composition{width=960,height=540,fps=60,duration_in_frames=600,setup=function(scene)
 gesture=C.gesture_demonstrator(scene,{x=10000,at=0,duration=2,kind='swipe',from={.2,.5},to={.8,.5}})
 keyboard=C.keyboard_visualizer(scene,{x=10000,at=0,duration=4,presses={
  {at=.5,duration=1.5,'Control'},{at=1,duration=.5,'C'},
  {at=2.5,duration=.25,'Shift','A'}},labels={Control='Ctrl'},idle_color='#1f2937',active_color='#12ab34'})
 delayedKeyboard=C.keyboard_visualizer(scene,{x=10000,at=3,duration=2,presses={{at=0,duration=1,'A'}},idle_color='#1f2937',active_color='#12ab34'})
 progressKeyboard=C.keyboard_visualizer(scene,{x=10000,at=3,duration=2,progress=0,presses={{at=0,duration=1,'A'}},active_color='#12ab34'})
 local fractionalParent=scene:sequence{start=.3,duration=1.2}:group{}
 fractionalKeyboard=C.keyboard_visualizer(fractionalParent,{x=10000,at=.2,duration=.8,presses={{at=.1,duration=.1,'A'}},idle_color='#1f2937',active_color='#12ab34'})
 voice=C.voice_note(scene,{x=10000,at=0,duration=4,total_seconds=20,count=8,samples={0,.25,-.5,1,0,.25,-.5,1},speaker='Maya',transcript='A measured waveform.'})
 empty={C.gesture_demonstrator(scene,{x=10000,gestures={}}),
  C.keyboard_visualizer(scene,{x=10000,presses={}}),C.voice_note(scene,{x=10000,samples={}})}
 for _,c in ipairs{gesture,keyboard,voice}do
  assert(c.root.type=='Group' and c.parts.content.type=='Clip' and c.add==c.root.add,'public component contract lost')
  stable[#stable+1]={c=c,count=#c.parts.content.children}
 end
 assert(keyboard.parts.keys.Q and keyboard.parts.keys['1'] and keyboard.parts.keys.F12 and keyboard.parts.keys.Left,'keyboard is not a conventional alphanumeric layout')
 local keyCount=0;for _ in pairs(keyboard.parts.keys)do keyCount=keyCount+1 end
 assert(keyCount==87,'TKL layout has missing or duplicate keys')
 -- Pinch artwork tracks the authored contact separation in both directions.
 for _,case in ipairs{{.2,.3,1,1.5},{.4,.4,1,1},{.8,.2,1,.25},{.2,.3,.45,1.25}}do
  local pinch=C.gesture_demonstrator(scene,{x=10000,kind='pinch',distance=case[1],to_distance=case[2],progress=case[3]})
  assert(math.abs(get(pinch.parts.target,'scale')-case[4])<.00001,'pinch target scale disagrees with finger separation')
 end
 local boundedPinch=C.gesture_demonstrator(scene,{x=10000,kind='pinch',distance=.02,to_distance=1,progress=1})
 local targetScale=get(boundedPinch.parts.target,'scale')
 assert(targetScale>1,'an extreme expanding pinch must enlarge the target')
 assert(get(boundedPinch.parts.target,'width')*targetScale<=get(boundedPinch.parts.board,'width'),'pinch target escapes board width')
 assert(get(boundedPinch.parts.target,'height')*targetScale<=get(boundedPinch.parts.board,'height'),'pinch target escapes board height')
 -- Maximum supported canvases must retain valid default geometry.
 C.gesture_demonstrator(scene,{x=10000,width=4096,height=4096})
 local before=#scene.children
 local bad={
  {'gesture_demonstrator',{kind='swipe',from=false}},
  {'keyboard_visualizer',{presses=false}}, {'keyboard_visualizer',{labels=false}},
  {'keyboard_visualizer',{key_colors=false}},
  {'gesture_demonstrator',{gestures={{kind='swipe',at=0,duration=1},{kind='bogus',at=1,duration=1}}}},
  {'gesture_demonstrator',{kind='swipe',from={0/0,.5}}},
  {'gesture_demonstrator',{gestures={{kind='pinch',at=0,duration=0}}}},
  {'gesture_demonstrator',{gestures={{kind='swipe',at=1,duration=1},{kind='rotate',at=.5,duration=1}}}},
  {'gesture_demonstrator',{contact_radius=0}},
  {'keyboard_visualizer',{presses={{at=0,duration=1,'A'},{at=1,duration=1,'Bogus'}}}},
  {'keyboard_visualizer',{presses={{at=0,duration=1,'A','A'}}}},
  {'keyboard_visualizer',{labels={A='A',Bogus='B'}}},
  {'keyboard_visualizer',{key_colors={A='#ffffff',B='bad'}}},
  {'voice_note',{samples={0,.5,math.huge}}},
  {'voice_note',{samples={[1]=.5,[3]=.5}}},
  {'voice_note',{count=7}}, {'voice_note',{count=257}}, {'voice_note',{total_seconds=-1}},
  {'voice_note',{samples={0},analysis={duration=1,frames={{time=0,rms=0}}}}},
  {'voice_note',{analysis={duration=2,frames={{time=0,rms=.2},{time=1,rms=0/0}}}}},
  {'voice_note',{analysis={duration=2,frames={{time=1,rms=.2},{time=0,rms=.3}}}}},
 }
 for _,a in ipairs(bad)do
  assert(not pcall(function()C[a[1]](scene,a[2])end),'invalid '..a[1]..' accepted')
  assert(#scene.children==before,'invalid late input allocated native nodes')
 end
 for _,name in ipairs{'gesture_demonstrator','keyboard_visualizer','voice_note'}do
  for _,options in ipairs{{typo_option=true},{duration=0},{progress=2},{opacity=2},{font_family=false},{accent='bad'}}do
   assert(not pcall(function()C[name](scene,options)end),'invalid common option accepted')
   assert(#scene.children==before,'invalid common option allocated native nodes')
  end
 end
 local oldLabel=get(keyboard.parts.keys.Q.label,'text')
 assert(not pcall(function()keyboard:set_state{x=12,labels={Q='changed'},key_colors={Q='bad'}}end),'invalid patch accepted')
 near(get(keyboard.root,'x'),10000);assert(get(keyboard.parts.keys.Q.label,'text')==oldLabel,'invalid style patch mutated labels')
 assert(not pcall(function()voice:set_state{count=9}end),'structural waveform patch accepted')
 assert(not pcall(function()gesture:set_state{gestures={}}end),'structural gesture patch accepted')
 local sourceSamples,lateLabels
 local saved=scene:sequence{start=3,duration=5,setup=function()
  sourceSamples=M.state.derived(function(ctx)return{ctx.time/10,0,0,0,0,0,0,0}end)
  lateLabels=M.state.derived(function(ctx)return{A=ctx.time<1 and 'Before' or 'After'}end)
 end}:group{}
 reactive=C.voice_note(saved,{x=10000,at=0,duration=4,count=8,samples=sourceSamples})
 late=C.keyboard_visualizer(saved,{x=10000,at=0,duration=4,presses={{at=1,duration=1,'A'}}})
 late:set_state{labels=lateLabels}
 local analysis=C.voice_note(scene,{x=10000,count=8,analysis={duration=8,frames={{time=0,rms=0},{time=4,rms=1},{time=8,rms=0}}}})
 assert(get(analysis.parts.bars[4],'height')>get(analysis.parts.bars[1],'height'),'analysis did not create a meaningful envelope')
 -- Native analyzer frames describe intervals starting at time; the final
 -- interval extends to duration, including recordings shorter than one frame.
 local shortNote=C.voice_note(scene,{x=10000,count=8,analysis={duration=.01,frames={{time=0,rms=1}}}})
 for _,bar in ipairs(shortNote.parts.bars)do
  assert(math.abs(get(bar,'height')-78.4)<.00001,'single-frame analyzed audio became silent')
 end
 local tailNote=C.voice_note(scene,{x=10000,count=8,analysis={duration=2,frames={{time=0,rms=.25},{time=1,rms=1}}}})
 assert(get(tailNote.parts.bars[1],'height')<get(tailNote.parts.bars[5],'height'),'analysis interpolation was lost')
 for i=5,8 do assert(math.abs(get(tailNote.parts.bars[i],'height')-78.4)<.00001,'final analysis interval was discarded')end
 local peakNote=C.voice_note(scene,{x=10000,count=8,channel='peak',analysis={duration=.01,frames={{time=0,rms=.2,peak=.75}}}})
 for _,bar in ipairs(peakNote.parts.bars)do near(get(bar,'height'),58.8)end
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition)
 for _,a in ipairs(stable)do assert(#a.c.parts.content.children==a.count,'sampling allocated native children')end
 local seconds=frame/60
 local delayedDown=frame>=180 and frame<240
 assert(get(delayedKeyboard.parts.keys.A.background,'fill')==(delayedDown and '#ff12ab34' or '#ff1f2937'),'zero-time press escaped component start boundary')
 assert(get(progressKeyboard.parts.keys.A.background,'fill')=='#ff12ab34','explicit progress must override component start time')
 if frame>=18 and frame<90 then
  local down=frame>=36 and frame<42
  assert(get(fractionalKeyboard.parts.keys.A.background,'fill')==(down and '#ff12ab34' or '#ff1f2937'),'fractional nested press start/release boundary drifted')
 end
 if frame==0 then
  near(get(gesture.parts.contacts[1],'opacity'),0)
  assert(get(voice.parts.elapsed,'text')=='0:00','voice elapsed starts incorrectly')
 end
 if frame==30 then near(get(gesture.parts.contacts[1],'opacity'),1);near(get(gesture.parts.contacts[2],'opacity'),0)end
 if frame==120 then near(get(gesture.parts.contacts[1],'opacity'),0);near(get(gesture.parts.trails[1],'trim_end'),1)end
 local ctrl=seconds>=.5 and seconds<2
 local copy=seconds>=1 and seconds<1.5
 assert(get(keyboard.parts.keys.Control.background,'fill')==(ctrl and '#ff12ab34' or '#ff1f2937'),'modifier hold/release failed')
 assert(get(keyboard.parts.keys.C.background,'fill')==(copy and '#ff12ab34' or '#ff1f2937'),'timed chord failed')
 if frame==60 then assert(get(keyboard.parts.status,'text')=='Ctrl  +  C','chord labels should put modifiers first')end
 if frame==120 then assert(get(voice.parts.elapsed,'text')=='0:10','voice elapsed ignores source duration')end
 if frame>=240 then assert(get(voice.parts.elapsed,'text')=='0:20','voice elapsed does not persist at completion')end
 near(get(voice.parts.bars[3],'height'),get(voice.parts.bars[7],'height'))
 assert(get(voice.parts.bars[4],'height')>get(voice.parts.bars[3],'height'),'signed sample amplitudes lost')
 near(get(empty[1].parts.contacts[1],'opacity'),0)
 near(get(empty[2].parts.keys.A.root,'y'),empty[2].layout.keys.A.y)
 if frame>=180 and frame<480 then
  if frame==180 then near(get(reactive.parts.bars[1],'height'),2)end
  if frame==240 then near(get(reactive.parts.bars[1],'height'),7.84)end
  assert(get(late.parts.keys.A.label,'text')==(frame<240 and 'Before' or 'After'),'late state lost parent clock')
 end
 return tree
end
return demo
