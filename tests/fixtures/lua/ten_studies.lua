local M,T=Layercake,Layercake.transitions
for _,name in ipairs{'triangle_tunnel','blink_cut','ribbon_thread','slash_split'} do
  assert(type(T[name])=='function','missing transition '..name)
end
for _,name in ipairs{'type_mosaic','beat_replace','pixel_crash','zipper_title',
  'trace_title','type_shuttle'} do
  assert(type(M.components[name])=='function','missing component '..name)
end

local function find(node,id)
  if node.props and node.props['layer-id']==id then return node.props end
  for _,child in ipairs(node.children or {}) do
    local props=find(child,id)
    if props then return props end
  end
end

local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  local mosaic=scene:type_mosaic{x=165,width=220,height=160,start=.5,duration=1,blocks={
    {text='MOVE',x=4,y=0,width=215,height=80},
    {text='AGAIN',x=4,y=85,width=215,height=75},
  }}
  local beat=scene:beat_replace{y=180,width=165,height=120,font_size=52,period=2,punch=.25,punch_duration=.2,
    beats={{at=.25,text='ONE'},{at=.5,text='TWO'}}}
  local crash=scene:pixel_crash{text='CRASH',x=175,y=180,width=215,height=120,font_size=48,start=.5,duration=1,seed=42}
  local zipper=scene:zipper_title{text='OPEN',x=400,y=180,width=220,height=120,font_size=48,start=.5,duration=1}
  assert(#mosaic.parts.blocks==2 and #beat.parts.beats==2 and #crash.parts.fragments>0 and #zipper.parts.teeth[1]>0)
  mosaic.parts.blocks[1].root:set{layer_id='mosaic'}
  mosaic.parts.blocks[2].root:set{layer_id='mosaic-second'}
  beat.parts.beats[1]:set{layer_id='beat-one'}
  beat.parts.beats[2]:set{layer_id='beat-two'}
  crash.parts.title:set{layer_id='crash-title'}
  crash.parts.fragment_layer:set{layer_id='crash-fragments'}
  zipper.parts.title:set{layer_id='zipper-title'}
  zipper.parts.reveal:set{layer_id='zipper-reveal'}
  zipper.parts.hardware:set{layer_id='zipper-hardware'}

  local trace=scene:trace_title{text='TRACE',width=250,height=160,font_size=64,start=.5,duration=1}
  local shuttle=scene:type_shuttle{lines={'SCAN','READ','HOLD'},width=250,height=140,font_size=45,
    period=3,visible_rows=2}
  trace.parts.trace:set{layer_id='trace'}
  shuttle.parts.rows[1]:set{layer_id='shuttle-first'}
  shuttle.parts.rows[2]:set{layer_id='shuttle-second'}

  local before=#scene.children
  for name,options in pairs{
    type_mosaic={width=200,blocks={{text='OUT',x=190,y=0,width=20,height=20}}},
    beat_replace={beats={{at=1,text='TWO'},{at=0,text='ONE'}}},
    pixel_crash={text='PIXELS',seed=.5},zipper_title={text='OPEN',angle=0/0},
    trace_title={text='TRACE',stroke_width=-1},type_shuttle={lines={'ALONE'}},
  } do
    assert(not pcall(scene[name],scene,options),name..' accepted invalid geometry or timing')
    assert(#scene.children==before,name..' attached nodes after validation failed')
  end
end}

local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format)
  local t=frame/(format.fps or 60)
  local function node(id) return assert(find(tree,id),'missing '..id) end
  local function opacity(id) return node(id).opacity or 1 end
  local trim=node('trace')['trim-end'] or 1
  if t<=.5 then
    assert(node('mosaic').x<0 and node('mosaic-second').y>0)
    assert(trim==0)
  elseif t>=1.5 then
    assert(node('mosaic').x==0 and node('mosaic-second').y==0)
    assert(trim==1)
  end
  if t==0 or t==3 then
    assert(opacity('shuttle-first')>opacity('shuttle-second'),'first row must return to the focus lane after one loop')
  elseif t==1 then
    assert(opacity('shuttle-second')>opacity('shuttle-first'),'next row must pass through the focus lane')
  end
  local phase=t%2
  assert(opacity('beat-one')==(phase>=.25 and phase<.5 and 1 or 0))
  assert(opacity('beat-two')==(phase>=.5 and 1 or 0))
  if t==.5 then assert(node('beat-two')['scale-x']>1,'beat switch did not punch') end
  if t==1 then
    assert(trim>0 and trim<1)
    assert(opacity('crash-fragments')>0 and opacity('crash-title')<1)
    assert(opacity('zipper-hardware')>0 and opacity('zipper-title')==0)
    local partial=node('zipper-reveal').data:bounds()
    local full=node('zipper-title').data:bounds()
    assert(opacity('zipper-reveal')==1 and partial.width>0 and partial.width<full.width,
      'zipper opening must reveal part of the shaped title')
  elseif t>=1.5 then
    assert(opacity('crash-title')==1 and opacity('crash-fragments')==0)
    assert(opacity('zipper-title')==1 and opacity('zipper-hardware')==0)
  end
  return tree
end
return demo
