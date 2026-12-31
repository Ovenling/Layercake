local M=Layercake
local function close(a,b) assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b)) end
local function fails(fn,message)
  local ok,err=pcall(fn);assert(not ok and tostring(err):find(message,1,true),tostring(err))
end
local function find(node,name)
  if node.props['layer-id']==name then return node end
  for _,child in ipairs(node.children or {}) do local match=find(child,name);if match then return match end end
end
local function source(name) return '../presentation/'..name..'.png' end
local demo=M.composition {width=800,height=600,fps=60,duration_in_frames=360,setup=function(scene)
  assert(#M.motion.layout.styles==5 and #M.motion.media.styles==5 and #M.motion.annotation.styles==2)
  local grid=scene:group {name='grid',width=100,height=100}
  for index,name in ipairs{'a','b','c','d'} do
    local child=grid:rectangle {name=name,x=(index-1)*25,width=20,height=20}
    if name=='a' then child:motion {period=M.seconds(2),style=M.motion.loop.float {y=10}} end
  end
  grid:motion {
    {at=M.seconds(1),duration=M.seconds(1),easing='linear',style=M.motion.layout.grid {columns=2,gap=10}},
    {at=M.seconds(3),duration=M.seconds(1),easing='linear',name='sort',style=M.motion.layout.reorder {order={'d','c','b','a'},gap=5}},
  }
  local cueValue=M.state(0);cueValue:set {1,cue=grid:cue('sort:end')}
  scene:rectangle {name='sync',width=cueValue,height=1}
  local item=scene:rectangle {name='interrupted',x=10,y=20,width=100,height=40}
  item:motion {
    {at=M.seconds(1),duration=M.seconds(2),easing='linear',style=M.motion.layout.move {x=110}},
    {at=M.seconds(2),duration=M.seconds(1),easing='linear',style=M.motion.layout.move {x=210}},
    {at=M.seconds(4),duration=M.seconds(1),easing='linear',style=M.motion.layout.expand {width=200,height=80,anchor='center'}},
  }
  local stretched=scene:group {width=100,height=100}
  stretched:rectangle {name='stretch',width=20,height=20}
  stretched:motion {duration=M.seconds(1),easing='linear',style=M.motion.layout.reflow {kind='grid',columns=1,width=100,height=100,align_x='stretch',align_y='stretch'}}
  local screen=scene:media {name='screen',src=source('scroll'),width=40,height=40,fit='width'}
  screen:motion {at=M.seconds(1),duration=M.seconds(1),easing='linear',style=M.motion.media.scroll {}}
  local photo=scene:media {name='photo',src=source('wide'),width=40,height=40,fit='cover'}
  photo:motion {
    {at=M.seconds(1),duration=M.seconds(1),easing='linear',style=M.motion.media.pan_zoom {scale=2,x=10}},
    {at=M.seconds(3),duration=M.seconds(1),easing='linear',style=M.motion.media.frame {x=40,y=0,width=40,height=40}},
  }
  local sequence=scene:media {name='sequence',src=source('red'),width=40,height=40}
  sequence:motion {at=M.seconds(1),style=M.motion.media.sequence {sources={source('red'),source('green'),source('blue')},fps=2,loop=false}}
  fails(function() sequence:cue('media:end') end,'unknown element cue')
  local parallax=scene:group {}
  for i=1,3 do parallax:rectangle {name='layer'..i,x=20,y=30,width=10,height=10} end
  parallax:motion {at=M.seconds(1),duration=M.seconds(1),easing='linear',style=M.motion.media.parallax {x=60,y=30,depths={0,.5,1}}}
  local circle=scene:annotation {name='circle',kind='circle',width=80}
  assert(circle.children[1].type=='Ellipse','precise circles must use native geometry')
  circle:motion {
    {at=M.seconds(1),duration=M.seconds(1),easing='linear',style=M.motion.annotation.draw {}},
    {at=M.seconds(3),duration=M.seconds(1),easing='linear',style=M.motion.annotation.erase {}},
    {at=M.seconds(4),duration=M.seconds(1),easing='linear',style=M.motion.annotation.draw {}},
  }
  local rough=scene:annotation {name='rough',kind='circle',width=80,hand_drawn=true,seed=7}
  local rough2=scene:annotation {kind='circle',width=80,hand_drawn=true,seed=7}
  local rough3=scene:annotation {kind='circle',width=80,hand_drawn=true,seed=8}
  assert(rough.children[1].type=='Path' and rough.children[1].props.data:find('C',1,true),'hand-drawn shapes must use smooth pen curves')
  assert(#rough.children==1 and not rough.children[1].props['stroke-dash-array'] and not rough.children[1].props.opacity,
    'hand-drawn strokes must be solid, without texture layers')
  assert(rough.children[1].props.data==rough2.children[1].props.data,'seeded pen path changed')
  assert(rough.children[1].props.data~=rough3.children[1].props.data,'seed has no effect')
  assert(scene:annotation {kind='circle',width=80,hand_drawn=true,roughness=0}.children[1].type=='Ellipse')
  local arrow=scene:annotation {kind='arrow',name='arrow',width=100,height=0}
  assert(arrow.children[1].props.data:find('M 0 0 L 100 0',1,true),'default shaft is not exact')
  scene:annotation {kind='ellipse',width=100,height=50}
  local highlight=scene:annotation {name='highlight',kind='highlight',width=100,height=50}
  highlight:motion {duration=M.seconds(1),easing='linear',style=M.motion.annotation.draw {}}
  local callout=scene:annotation {name='callout',kind='callout',width=100,height=50,text='Detail'}
  callout:motion {duration=M.seconds(1),easing='linear',style=M.motion.annotation.draw {}}
  local after=scene:annotation {name='after',kind='highlight',width=100,height=50,
    reveal_content_after_draw=true}
  local contents=after:group {name='after-contents',opacity=.4}
  contents:text {name='after-text',width=80,height=30,text='Content',opacity=.6}
  after:motion {
    {duration=M.seconds(1),style=M.motion.annotation.draw {}},
    {at=M.seconds(2),duration=M.seconds(1),style=M.motion.annotation.erase {}},
    {at=M.seconds(4),duration=M.seconds(1),style=M.motion.annotation.draw {}},
    {at=M.seconds(5),duration=M.seconds(1),style=M.motion.annotation.draw {}},
    {at=M.seconds(5.08),duration=M.seconds(1),style=M.motion.annotation.draw {}},
  }
  local overshoot=scene:annotation {name='overshoot',kind='circle',width=80,reveal_content_after_draw=true}
  overshoot:rectangle {width=10,height=10}
  overshoot:motion {at=M.seconds(1),duration=M.seconds(1),easing=function(q) return q*3 end,
    style=M.motion.annotation.draw {}}
  local instant=scene:annotation {name='instant',kind='circle',width=80,reveal_content_after_draw=true}
  instant:text {text='Instant',width=80,height=30}
  instant:motion {at=M.seconds(1),duration=0,style=M.motion.annotation.draw {}}
  local lateLabel=scene:annotation {name='late-label',kind='callout',width=80,height=40,text='After',
    reveal_content_after_draw=true}
  lateLabel:motion {duration=M.seconds(1),easing='linear',style=M.motion.annotation.draw {}}
  local unscheduled=scene:annotation {name='unscheduled',kind='circle',width=80,reveal_content_after_draw=true}
  unscheduled:text {text='Visible',width=80,height=30}
  local interruptedDraw=scene:annotation {name='interrupted-draw',kind='circle',width=80,reveal_content_after_draw=true}
  interruptedDraw:text {text='After',width=80,height=30}
  interruptedDraw:motion {
    {duration=M.seconds(2),style=M.motion.annotation.draw {}},
    {at=M.seconds(1),duration=M.seconds(2),style=M.motion.annotation.draw {}},
  }
  local eraseFirst=scene:annotation {name='erase-first',kind='circle',width=80,reveal_content_after_draw=true}
  eraseFirst:text {text='Visible first',width=80,height=30}
  eraseFirst:motion {at=M.seconds(1),duration=M.seconds(1),style=M.motion.annotation.erase {}}
  local defaultContent=scene:annotation {name='default-content',kind='circle',width=80}
  defaultContent:text {name='default-text',text='Always',width=80,height=30,opacity=.5}
  defaultContent:motion {duration=M.seconds(1),style=M.motion.annotation.draw {}}
  for _,kind in ipairs{'arrow','circle','ellipse','highlight','callout'} do
    local static=scene:annotation {name='static-'..kind,kind=kind,width=80,height=kind=='circle' and 80 or 40,
      text=kind=='callout' and 'Static' or nil,animate=false,reveal_content_after_draw=true,hand_drawn=true}
    static:text {text='Static',width=60,height=25,opacity=.7}
    static:motion {
      {at=M.seconds(1),duration=M.seconds(1),name='static-draw',style=M.motion.annotation.draw {}},
      {at=M.seconds(3),duration=M.seconds(1),style=M.motion.annotation.erase {}},
    }
    assert(static:cue('static-draw:end'),'disabled draw lost its timing cue')
    if kind=='highlight' then static:motion {period=M.seconds(2),style=M.motion.loop.float {y=4}} end
  end
  local empty=scene:group {}
  fails(function() empty:motion {style=M.motion.layout.grid {}} end,'children')
  fails(function() grid:motion {style=M.motion.layout.reorder {order={'a','b'}}} end,'every child')
  fails(function() grid:motion {style=M.motion.layout.reorder {order={'a','b','c','c'}}} end,'duplicate')
  fails(function() parallax:motion {style=M.motion.media.parallax {depths={1}}} end,'match')
  fails(function() photo:motion {style=M.motion.media.frame {x=60,width=40,height=40}} end,'inside the source')
  fails(function() screen:motion {style=M.motion.media.scroll {y=100}} end,'out of range')
  fails(function() screen:motion {style=M.motion.media.sequence {sources={source('wide')}}} end,'matching dimensions')
  fails(function() item:motion {style=M.motion.annotation.draw {}} end,'scene:annotation')
  fails(function() scene:annotation {kind='circle',width=80,height=50} end,'equal')
  fails(function() scene:annotation {reveal_content_after_draw='yes'} end,'must be boolean')
  fails(function() scene:annotation {animate=0} end,'must be boolean')
  fails(function() M.motion.layout.move {x=0/0} end,'finite')
  fails(function() M.motion.media.sequence {sources={[1]='a',[3]='b'}} end,'dense')
  local auto=scene:group {};auto:rectangle {width=10,height=10};auto:layout('grid',{auto=true})
  fails(function() auto:motion {style=M.motion.layout.grid {}} end,'explicit initial layout')
  -- A bad second declaration must not add a layout track to any child.
  local atomic=scene:group {name='atomic'}
  local child=atomic:rectangle {name='atomic-child',x=30,y=40,width=20,height=20}
  local x,y=child.props.x,child.props.y
  fails(function() atomic:motion {
    {style=M.motion.layout.grid {}}, {style=M.motion.media.parallax {depths={1,1}}},
  } end,'match')
  assert(child.props.x==x and child.props.y==y,'failed batch changed child bindings')
  fails(function() atomic:cue('layout:end') end,'unknown element cue')
  local bad=scene:group {};local badChild=bad:rectangle {x='bad',width=10,height=10}
  fails(function() bad:motion {style=M.motion.media.parallax {x=20}} end,'authored x')
  assert(badChild.props.x=='bad','failed child validation changed its binding')
  fails(function() bad:cue('media:end') end,'unknown element cue')
  local holder=scene:group {}
  holder:sequence {name='clock-child',start=2,duration=3,width=20,height=20,setup=function(stage)
    stage:rectangle {width=20,height=20}
  end}
  holder:motion {at=M.seconds(3),duration=M.seconds(1),easing='linear',style=M.motion.media.parallax {x=100}}
  scene:sequence {start=2,duration=3,time_origin=0,setup=function(stage)
    local nested=stage:rectangle {name='nested',x=0,y=0,width=20,height=20}
    nested:motion {cue=scene:cue {at=M.seconds(3)},duration=M.seconds(1),easing='linear',style=M.motion.layout.move {x=100}}
  end}
  scene:sequence {start=2,duration=3,setup=function(stage)
    local nested=stage:annotation {name='nested-content',kind='highlight',width=80,height=40,reveal_content_after_draw=true}
    nested:text {text='Nested',width=80,height=30}
    nested:motion {cue=scene:cue {at=M.seconds(3)},duration=M.seconds(1),style=M.motion.annotation.draw {}}
  end}
end}
local format={width=800,height=600,fps=60,durationInFrames=360}
for _,frame in ipairs{359,0,30,60,90,120,150,180,210,240,270,300,359,90,0,66,72,126,132,186,192,246,252,306,312,306,0,66} do
  local tree=demo.render(frame,{},format);local t=frame/60
  local function prop(name,key) return find(tree,name).props[key:gsub('_','-')] end
  close(prop('atomic-child','x'),30);close(prop('atomic-child','y'),40)
  local function fade(finish) return math.max(0,math.min(1,(t-finish)/.16)) end
  local visible=t>=5 and fade(5) or t<2 and fade(1) or 0
  local after=find(tree,'after')
  close(after.children[#after.children].props.opacity,visible)
  close(after.children[1].props.opacity,.14*visible)
  close(prop('after-contents','opacity'),.4);close(prop('after-text','opacity'),.6)
  close(prop('default-text','opacity'),.5)
  close(find(tree,'overshoot').children[2].props.opacity,fade(2))
  close(find(tree,'instant').children[2].props.opacity,fade(1))
  close(find(tree,'late-label').children[2].props.opacity,fade(1))
  close(find(tree,'unscheduled').children[2].props.opacity,1)
  close(find(tree,'interrupted-draw').children[2].props.opacity,fade(3))
  close(find(tree,'erase-first').children[2].props.opacity,t<1 and 1 or 0)
  for _,kind in ipairs{'arrow','circle','ellipse','highlight','callout'} do
    local static=find(tree,'static-'..kind)
    close(static.props['annotation-progress'],1)
    close(static.children[#static.children].props.opacity,1)
    if kind=='callout' then close(static.children[2].props.opacity,1) end
  end
  if t==.5 then close(prop('static-highlight','y'),4) end
  close(prop('sync','width'),t>=4 and 1 or 0)
  if t==1.5 then
    close(prop('b','x'),27.5);close(prop('c','y'),15);close(prop('a','y'),-10)
    close(prop('interrupted','x'),35)
    close(prop('screen:content','y'),-40)
    close(prop('photo:content','scale'),1.5);close(prop('photo:content','x'),-35)
    close(prop('layer2','x'),35);close(prop('layer3','y'),45)
    close(prop('circle','annotation_progress'),.5)
    assert(prop('sequence:content','src'):find('green.png',1,true))
  end
  if t==2.5 then close(prop('interrupted','x'),135) end
  if t>=5 then close(prop('interrupted','x'),160);close(prop('interrupted','y'),0);close(prop('interrupted','width'),200) end
  if t>=4 then close(prop('a','x'),75);close(prop('d','x'),0);close(prop('photo:content','x'),-40) end
  if t==0 then close(prop('circle','annotation_progress'),0) end
  if t==3.5 then close(prop('circle','annotation_progress'),.5) end
  if t==4 then close(prop('circle','annotation_progress'),0) end
  if t>=5 then close(prop('circle','annotation_progress'),1) end
  if t>=1 then close(prop('stretch','width'),100);close(prop('stretch','height'),100) end
  if t>=2 then assert(prop('sequence:content','src'):find('blue.png',1,true)) end
  if t>=2 and t<5 then close(prop('clock-child','x'),math.max(0,math.min(100,(t-3)*100))) end
  if t>=2 and t<5 then close(prop('nested','x'),math.max(0,math.min(100,(t-3)*100))) end
  if t>=2 and t<5 then close(find(tree,'nested-content').children[3].props.opacity,fade(4)) end
end
return demo
