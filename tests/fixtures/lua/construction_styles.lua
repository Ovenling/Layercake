local M=Layercake
local function close(a,b) assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b)) end
local indexedTree,indexed
local function find(node,name)
  if indexedTree~=node then
    indexedTree,indexed=node,{}
    local function visit(current)
      local id=current.props['layer-id'];if id then indexed[id]=current end
      for _,child in ipairs(current.children) do visit(child) end
    end
    visit(node)
  end
  return indexed[name]
end
local function fails(fn,message) local ok,err=pcall(fn);assert(not ok and tostring(err):find(message,1,true),tostring(err)) end
local square=M.geometry.polyline({0,0,80,0,80,80,0,80},true)
local diamond=M.geometry.polyline({40,0,80,40,40,80,0,40},true)
local expected=M.geometry.morph(square,diamond,{samples=96}):sample(.5)[1].data:length()
local red='<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 80 80"><rect x="10" y="10" width="60" height="60" fill="#FF0000"/></svg>'
local blue='<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 80 80"><circle cx="40" cy="40" r="30" fill="#0000FF"/><rect x="0" y="0" width="8" height="8" fill="#00FF00"/></svg>'
local demo=M.composition {width=800,height=600,fps=60,duration_in_frames=360,setup=function(scene)
  assert(#M.motion.morph.styles==2 and #M.motion.assembly.styles==4 and #M.particles.styles==8)
  local shape=scene:path {name='shape',width=80,height=80,data=square,fill='#FF0000'}
  local descriptor=M.motion.morph.path {to=diamond,samples=96}
  local copy=diamond:clone();diamond:clear();diamond=copy
  shape:motion {
    {duration=M.seconds(2),easing='linear',style=descriptor},
    {at=M.seconds(1),duration=M.seconds(1),easing='linear',style=M.motion.morph.path {to=square}},
  }
  local vector=scene:vector {name='vector',src=red,width=80,height=80,capacity=3}
  vector:motion {at=M.seconds(1),duration=M.seconds(1),easing='linear',style=M.motion.morph.svg {to=blue}}
  local assembled=scene:group {name='assembled',width=100,height=80}
  assembled:rectangle {name='piece',x=20,y=30,width=20,height=20,scale=2,opacity=.5}
  assembled:motion {duration=M.seconds(1),easing='linear',style=M.motion.assembly.scatter {stagger=0,distance=40,seed=7}}
  local line=scene:path {name='line',data=M.path():move_to(0,0):line_to(100,0),stroke='#FFFFFF',stroke_width=3,fill='#00000000'}
  line:motion {duration=M.seconds(1),easing='linear',style=M.motion.assembly.connect {}}
  local diagram=scene:group {width=200,height=80}
  for i=1,2 do
    local a=diagram:annotation {name='diagram-'..i,kind='highlight',width=60,height=40,reveal_content_after_draw=true}
    a:text {text='Label',width=60,height=25}
  end
  diagram:motion {duration=M.seconds(1),easing='linear',style=M.motion.assembly.diagram {stagger=.2}}
  local holder=scene:group {}
  holder:sequence {name='nested',start=2,duration=3,width=20,height=20,setup=function(stage)
    stage:rectangle {width=20,height=20}
    stage:particles {name='nested-inline',width=100,height=80,at=M.seconds(1),duration=M.seconds(1),
      style=M.particles.burst {count=1,seed=7,size=10,speed=0,lifetime=1}}
  end}
  holder:motion {cue=scene:cue {at=M.seconds(3)},duration=M.seconds(1),easing='linear',style=M.motion.assembly.cascade {direction='right',distance=100,stagger=0}}
  local burst=scene:particles {name='burst',width=100,height=80,capacity=8}
  burst:motion {at=M.seconds(1),duration=M.seconds(1),name='explode',style=M.particles.burst {count=8,seed=7,size=10,speed=0,lifetime=1,colors={'#FF0000'}}}
  local synced=M.state(0);synced:set {1,cue=burst:cue('explode:end')};scene:rectangle {name='synced',width=synced,height=1}
  local colors={'#FF0000'};local rainStyle=M.particles.snow {count=4,seed=8,colors=colors};colors[1]='#00FF00'
  for _,name in ipairs{'rain-a','rain-b'} do
    scene:particles {name=name,width=100,height=80,capacity=4}:motion {duration=M.seconds(5),style=rainStyle}
  end
  for _,name in ipairs(M.particles.styles) do
    local field=scene:particles {name='preset-'..name,width=200,height=100,capacity=12}
    field:motion {duration=M.seconds(5),style=M.particles[name] {count=12,seed='same'}}
    scene:particles {name='inline-'..name,width=200,height=100,duration=M.seconds(5),
      style=M.particles[name] {count=12,seed='same'}}
  end
  scene:particles {name='inline-large',width=100,height=80,
    style=M.particles.burst {count=200,seed=7}}
  scene:particles {name='inline-default',width=100,height=80,style=M.particles.smoke {seed=7}}
  scene:particles {name='chained-default',width=100,height=80,capacity=32}:motion {style=M.particles.smoke {seed=7}}
  local smoke=M.particles.smoke {count=4,seed=7,size=30,speed=20,spread=0,turbulence=0,density=.5,lifetime=2,colors={'white'}}
  for _,name in ipairs{'smoke-a','smoke-b'} do
    scene:particles {name=name,width=100,height=80,capacity=4}:motion {
      cue=scene:cue {at=M.seconds(1)},duration=M.seconds(4),style=smoke,
    }
  end
  local inlineSmoke=scene:particles {name='inline-cue',width=100,height=80,
    cue=scene:cue {at=M.seconds(1)},duration=M.seconds(4),style=smoke}
  local inlineEnd=M.state(0);inlineEnd:set {1,cue=inlineSmoke:cue('particles:end')}
  scene:rectangle {name='inline-end',width=inlineEnd,height=1}
  scene:particles {name='smoke-c',width=100,height=80,capacity=4}:motion {
    at=M.seconds(1),duration=M.seconds(4),style=M.particles.smoke {count=4,seed=8,lifetime=2},
  }
  local changing=scene:particles {name='smoke-switch',width=100,height=80,
    duration=M.seconds(1),style=M.particles.smoke {count=1,lifetime=2}}
  assert(changing:motion {at=M.seconds(1),duration=M.seconds(2),style=M.particles.burst {count=1}}==changing,
    'inline field cannot schedule another preset')
  local density=M.state(.2);density:set {.7,at=M.seconds(2)}
  scene:particles {name='reactive-smoke',width=100,height=80,
    duration=M.seconds(5),style=M.particles.smoke {count=1,seed=7,lifetime=10,density=density},
  }
  local trailPath=M.path():move_to(0,30):line_to(100,30)
  local trailStyle=M.particles.trails {path=trailPath,count=4,lifetime=1}
  trailPath:clear()
  scene:particles {name='trail-path',width=100,height=80,capacity=4}:motion {duration=M.seconds(4),style=trailStyle}
  local atomic=scene:group {name='atomic'};local child=atomic:rectangle {name='atomic-child',x=10,width=20,height=20}
  fails(function() atomic:motion {{style=M.motion.assembly.scatter {}},{style=M.motion.assembly.connect {}}} end,'stroked Path')
  assert(child.props.x==10 and child.props.opacity==nil and child.props['anchor-x']==nil,'bad batch changed a child')
  fails(function() atomic:cue('assembly:end') end,'unknown element cue')
  fails(function() vector:motion {style=M.motion.morph.svg {to='<svg><linearGradient/></svg>'}} end,'Unsupported SVG')
  fails(function() scene:vector {src=blue,width=80,height=80,capacity=1} end,'capacity')
  fails(function() scene:particles {width=100,height=80,capacity=4}:motion {style=M.particles.burst {count=8}} end,'capacity')
  fails(function() scene:rectangle {width=10,height=10}:motion {style=M.motion.morph.path {to=square}} end,'Path node')
  fails(function() M.geometry.morph(M.path():move_to(0,0):line_to(80,80),square) end,'closed')
  for _,bad in ipairs{{count=0},{count=1.5},{size=0},{lifetime=0},{colors={}},{gravity=0/0},{typo=1}} do
    assert(not pcall(M.particles.burst,bad),'invalid particle style accepted')
  end
  fails(function() M.particles.snow {gravity=20} end,'unknown')
  for _,bad in ipairs{{density=-.1},{density=1.1},{turbulence=-1},{turbulence=129},{colors={'invalid-color'}},{gravity=0},{path=square}} do
    assert(not pcall(M.particles.smoke,bad),'invalid smoke style accepted')
  end
  fails(function() burst:motion {easing='linear',style=M.particles.burst {count=1}} end,'unknown motion option')
  local before=#scene.children
  fails(function() scene:particles {width=100,height=80,capacity=3,style=smoke} end,'capacity')
  fails(function() scene:particles {width=100,height=80,style=M.motion.entrance.fade {}} end,'particles descriptor')
  fails(function() scene:particles {width=100,height=80,style='smoke'} end,'particles descriptor')
  fails(function() scene:particles {width=100,height=80,duration=M.seconds(-1),style=smoke} end,'non-negative')
  fails(function() scene:particles {width=100,height=80,at=M.seconds(-1),style=smoke} end,'non-negative')
  fails(function() scene:particles {width=100,height=80,cue=3,style=smoke} end,'Layercake cue')
  fails(function() scene:particles {width=100,height=80,at=M.seconds(1),cue=scene:cue {at=M.seconds(1)},style=smoke} end,'at or cue')
  fails(function() scene:particles {width=100,height=80,duration=M.seconds(1)} end,'requires a style')
  fails(function() scene:particles {width=100,height=80,style=M.particles.smoke {density=M.state(1.2)}} end,'out of range')
  assert(#scene.children==before,'invalid inline preset left a field behind')
  fails(function() scene:particles {rate=2,lifetime=1,capacity=3} end,'unknown builder option')
  scene.add:particle_emitter({rate=2,lifetime=1,capacity=3},{name='emitter'})
  scene:path {name='zero-shape',data=square,fill='#FF0000'}:motion {
    at=M.seconds(.5),duration=M.seconds(0),style=M.motion.morph.path {to=diamond},
  }
  local instant=scene:group {};instant:rectangle {name='zero-piece',width=20,height=20}
  instant:motion {at=M.seconds(.5),duration=M.seconds(0),style=M.motion.assembly.cascade {}}
  scene:particles {name='zero-field',width=20,height=20,
    duration=M.seconds(0),style=M.particles.burst {count=1},
  }
  local fixed=scene:group {}
  fixed:annotation {name='static-diagram',kind='highlight',width=60,height=40,animate=false,reveal_content_after_draw=true}
  fixed:motion {style=M.motion.assembly.diagram {}}
  local composing=scene:group {}
  local child=composing:rectangle {name='composed-piece',x=20,width=20,height=20}
  child:motion {period=M.seconds(4),style=M.motion.loop.float {x=10,y=0}}
  composing:motion {duration=M.seconds(1),easing='linear',style=M.motion.assembly.cascade {direction='right',distance=40}}
  local particleSize=M.state(10);particleSize:set {20,at=M.seconds(1)}
  scene:particles {name='reactive-field',width=20,height=20,capacity=1}:motion {
    duration=M.seconds(4),style=M.particles.burst {count=1,size=particleSize,lifetime=3,speed=0},
  }
end}
local render=demo.render
demo.render=function(frame,props,format)
  local tree=render(frame,props,format);local t=frame/60
  local function prop(name,key) return find(tree,name).props[key:gsub('_','-')] end
  local length=prop('shape','data'):length()
  if t==0 or t>=2 then close(length,square:length()) end
  if t==1 then close(length,expected) end
  if t<1 then assert(prop('vector:layer:1','fill')=='#ffff0000') end
  if t>=2 then assert(prop('vector:layer:1','fill')=='#ff0000ff' and prop('vector:layer:2','fill')=='#ff00ff00') end
  close(prop('piece','opacity'),.5*math.min(1,t))
  if t>=1 then close(prop('piece','x'),20);close(prop('piece','y'),30);close(prop('piece','scale'),2) end
  close(prop('line','trim_end'),math.min(1,t))
  close(prop('synced','width'),t>=2 and 1 or 0)
  close(prop('burst:particle:1','opacity'),t>1 and t<2 and math.min(1,(t-1)/.035,(2-t)/.3,(t-1)/.12,(2-t)/.2) or 0)
  close(prop('rain-a:particle:1','x'),prop('rain-b:particle:1','x'))
  close(prop('rain-a:particle:1','y'),prop('rain-b:particle:1','y'))
  assert(find(tree,'rain-a:particle:1').children[1].props.fill=='#FF0000')
  assert(#find(tree,'preset-snow').children==12,'particle pool grew')
  for _,name in ipairs(M.particles.styles) do
    assert(#find(tree,'inline-'..name).children==12,'inline pool does not match count')
    for i=1,12 do
      local original='preset-'..name..':particle:'..i;local inline='inline-'..name..':particle:'..i
      for _,key in ipairs{'x','y','rotation','scale','scale_x','opacity'} do close(prop(original,key),prop(inline,key)) end
      local a,b=find(tree,original).children[1].props,find(tree,inline).children[1].props
      assert(a.data==b.data and a.fill==b.fill and a.gradient==b.gradient,'inline particle paint differs')
    end
  end
  assert(#find(tree,'inline-large').children==200,'inline count above the old default capacity failed')
  assert(#find(tree,'inline-default').children==32,'inline pool ignores the preset default count')
  for _,key in ipairs{'x','y','rotation','scale','scale_x','opacity'} do
    close(prop('inline-default:particle:1',key),prop('chained-default:particle:1',key))
    close(prop('inline-cue:particle:1',key),prop('smoke-a:particle:1',key))
  end
  close(prop('inline-end','width'),t>=5 and 1 or 0)
  local elapsed=math.max(0,math.min(3,t-2))-1
  close(prop('nested-inline:particle:1','opacity'),elapsed>0 and elapsed<1 and
    math.min(1,elapsed/.035,(1-elapsed)/.3,elapsed/.12,(1-elapsed)/.2) or 0)
  if t>0 and t<4 then close(prop('trail-path:particle:1','y'),30) end
  close(prop('smoke-a:particle:1','x'),prop('smoke-b:particle:1','x'))
  close(prop('smoke-a:particle:1','y'),prop('smoke-b:particle:1','y'))
  close(prop('smoke-a:particle:1','scale'),prop('smoke-b:particle:1','scale'))
  close(prop('smoke-a:particle:1','opacity'),prop('smoke-b:particle:1','opacity'))
  assert(#find(tree,'smoke-a').children==4,'smoke pool grew')
  local smokeBody=find(tree,'smoke-a:particle:1').children[1].props
  if t>1 and t<5 then
    close(prop('smoke-a:particle:1','x'),50)
    assert(smokeBody.gradient:find('radial-gradient',1,true),'smoke has no soft paint')
    assert(prop('smoke-a:particle:1','rotation')~=prop('smoke-c:particle:1','rotation'),'smoke seeds ignored')
    if t==1.5 then assert(prop('smoke-a:particle:1','y')<72 and prop('smoke-a:particle:1','scale')>30*.55*.8,'smoke did not rise/grow') end
  else close(prop('smoke-a:particle:1','opacity'),0) end
  if t>=1 then assert(find(tree,'smoke-switch:particle:1').children[1].props.gradient=='','smoke paint leaked into burst') end
  if t>0 and t<5 then
    local rise=math.min(1,t/10/.18);local fall=math.min(1,(1-t/10)/.55)
    local alpha=(t>=2 and .7 or .2)*rise*rise*(3-2*rise)*fall*fall*(3-2*fall)*math.min(1,t/.12,(5-t)/.2)
    close(prop('reactive-smoke:particle:1','opacity'),alpha)
  end
  close(prop('atomic-child','x'),10)
  close(prop('zero-shape','data'):length(),t>=.5 and diamond:length() or square:length())
  close(prop('zero-piece','opacity'),t>=.5 and 1 or 0)
  close(prop('zero-field:particle:1','opacity'),0)
  close(prop('static-diagram','annotation_progress'),1)
  close(prop('composed-piece','x'),20+10*math.sin(math.pi*t/2)+40*(1-math.min(1,t)))
  local size=t>=1 and 20 or 10
  close(prop('reactive-field:particle:1','scale'),t>0 and t<3 and size*(1-.65*t/3) or size)
  if t>=2 and t<5 then
    close(prop('nested','x'),100*(1-math.max(0,math.min(1,t-3))))
    close(prop('nested','opacity'),math.max(0,math.min(1,t-3)))
  end
  if t==0 then close(prop('diagram-1','annotation_progress'),0) end
  if t>=1 then close(prop('diagram-1','annotation_progress'),1);close(prop('diagram-2','annotation_progress'),1) end
  return tree
end
return demo
