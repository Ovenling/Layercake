local M=Layercake
local function close(a,b) assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b)) end
local function fails(fn,message) local ok,err=pcall(fn);assert(not ok and tostring(err):find(message,1,true),tostring(err)) end
local red,blue,green='../particles/red.png','../particles/blue.png','../particles/green.png'
local emit=M.emitter
assert(type(emit)=='table' and M.particles.emitter==nil,'emitters must live at Layercake.emitter')
for _,kind in ipairs{'point','line','box','circle'} do
  assert(emit[kind]().type==kind,'default emitter constructor failed')
  fails(function() emit[kind] {typo=1} end,'unknown')
  fails(function() emit[kind](false) end,'fixed table')
end
fails(function() emit.line {radius=3} end,'unknown line emitter parameter')
fails(function() emit.circle {radius=-1} end,'out of range')
fails(function() emit.circle {edge=1} end,'boolean')
fails(function() emit.point {type='point'} end,'unknown point emitter parameter')
fails(function() emit.path {} end,'native Path')
fails(function() emit.path {path=M.path()} end,'non-empty Path')
local created,sampled=0,0
local function factory(parent,info)
  created=created+1;assert(info.width==1 and info.capacity==4)
  parent:rectangle {x=-.5,y=-.5,width=1,height=1,fill='#65E1C2'}
end
local function sample(p)
  sampled=sampled+1
  return {x=20+p.index*5,y=p.progress*40,opacity=1-p.progress,rotation=p.random('spin',-45,45)}
end
for _,bad in ipairs{{count=0},{count=1.5},{rate=0},{emission='invalid'},{emission='burst',rate=1},
  {speed={4,2}},{speed={1}},{images={}},{images={{src=red,probability=-1}}},{images={{src=red,probability=0}}},
  {images={{src=red,probability=2}}},{images={{src=red,typo=1}}},{images={12}},
  {emitter={type='sphere'}},{emitter={type='line',radius=3}},{emitter={type='circle',radius=-1}},
  {emitter={type='path'}},{emitter={type='path',path=M.path()}},{create=1},{sample=1},
  {emitter=emit.point},{emitter={__layercake_type='particle-emitter',type='sphere',params={}}},
  {create=factory,images={red}},{typo=1}} do
  assert(not pcall(M.particles.custom,bad),'invalid custom particle options accepted')
end
local demo=M.composition {width=800,height=600,fps=60,duration_in_frames=360,setup=function(scene)
  assert(#M.particles.styles==8)
  assert(type(M.particles.particle_emitter)=='function','native emitter was removed')
  for _,name in ipairs{'weighted-a','weighted-b'} do
    scene:particles {name=name,width=200,height=100,duration=M.seconds(4),style=M.particles.custom {
      seed='weighted',count=128,emission='burst',lifetime=10,speed=0,fade_in=0,fade_out=0,
      images={{src=red,probability=.85},{src=blue,probability=.15},{src=green,probability=0}},
    }}
  end
  local choices={{src=red,probability=1},{src=blue,probability=0}}
  local copied=M.particles.custom {count=1,emission='burst',lifetime=10,speed=0,images=choices}
  choices[1].probability=0;choices[2].probability=1
  scene:particles {name='copied-images',width=100,height=80,style=copied}
  scene:particles {name='optional-probability',width=100,height=80,style=M.particles.custom {
    count=1,emission='burst',lifetime=10,images={{src=red,probability=0},blue},
  }}
  local mixed={red,{src=blue,probability=1}}
  scene:particles {name='mixed-images',width=100,height=80,style=M.particles.custom {
    count=16,seed='mixed',emission='burst',lifetime=10,speed=0,images=mixed,
  }}
  mixed[1]=green;mixed[2].src=green;mixed[2].probability=0
  scene:particles {name='record-images',width=100,height=80,style=M.particles.custom {
    count=16,seed='mixed',emission='burst',lifetime=10,speed=0,images={{src=red},{src=blue,probability=1}},
  }}
  local authored=scene:particles {name='authored',width=100,height=80,capacity=4,at=M.seconds(1),duration=M.seconds(2),
    style=M.particles.custom {count=3,lifetime=2,emission='burst',create=factory,sample=sample}}
  assert(created==4,'factory was not called once per reserved slot')
  authored:motion {
    {at=M.seconds(3),duration=M.seconds(1),style=M.particles.custom {count=3,lifetime=2,emission='burst',images={red}}},
    {at=M.seconds(4),duration=M.seconds(1),style=M.particles.burst {count=3,lifetime=2}},
  }
  local endValue=M.state(0);endValue:set {1,cue=authored:cue('particles:1:end')}
  scene:rectangle {name='authored-end',width=endValue,height=1}
  local path=M.path():move_to(0,30):line_to(100,30)
  local pathEmitter=emit.path {path=path}
  path:clear()
  local pathStyle=M.particles.custom {count=4,lifetime=10,emission='burst',speed=0,emitter=pathEmitter}
  pathEmitter.params.path:clear()
  scene:particles {name='origin-path',width=100,height=80,style=pathStyle}
  local pointOptions={x=10,y=12};local point=emit.point(pointOptions);pointOptions.x=999
  local emitters={point=point,line=emit.line {x=0,y=20,x2=100,y2=20},
    box=emit.box {x=20,y=25,width=50,height=30},circle=emit.circle {x=40,y=40,radius=20,edge=true},
    disk=emit.circle {x=40,y=40,radius=20}}
  for name,emitter in pairs(emitters) do
    scene:particles {name='origin-'..name,width=100,height=80,style=M.particles.custom {
      count=4,lifetime=10,emission='burst',speed=0,emitter=emitter,
    }}
  end
  point.params.x=999
  scene:particles {name='rate',width=100,height=80,duration=M.seconds(5),style=M.particles.custom {
    count=2,lifetime=1,rate=1,speed=0,fade_in=0,fade_out=0,
    sample=function(p) return {x=p.id,y=p.age} end,
  }}
  scene:particles {name='decimal-rate',width=100,height=80,duration=M.seconds(5),style=M.particles.custom {
    count=1,lifetime=1,rate=10,speed=0,fade_in=0,fade_out=0,
    sample=function(p) return {x=p.id,y=p.age} end,
  }}
  scene:particles {name='delayed-rate',width=100,height=80,at=M.seconds(4),duration=M.seconds(1),
    style=M.particles.custom {count=1,lifetime=1,rate=10,fade_in=0,fade_out=0,
      sample=function(p) return {x=p.id,y=p.age} end}}
  scene:particles {name='exclusive-end',width=100,height=80,at=M.seconds(.1),duration=M.seconds(.2),
    style=M.particles.custom {count=1,emission='burst',lifetime=1,
      sample=function(p) return {x=42} end}}
  local speed=M.state(10);speed:set {20,at=M.seconds(1)}
  scene:particles {name='reactive-custom',width=100,height=80,style=M.particles.custom {
    count=1,lifetime=10,emission='burst',speed=speed,direction=0,gravity_x=2,
    emitter=emit.point {x=5,y=6},
  }}
  local originX=M.state(5);originX:set {10,at=M.seconds(1)}
  scene:particles {name='reactive-emitter',width=100,height=80,style=M.particles.custom {
    count=1,lifetime=10,emission='burst',speed=0,emitter=emit.point {x=originX,y=6},
  }}
  scene:particles {name='force-image',width=100,height=80,style=M.particles.custom {
    count=1,lifetime=10,emission='burst',images={red,blue},sample=function(p) return {image_index=2} end,
  }}
  scene:particles {name='later-images',width=100,height=80,capacity=1}:motion {
    style=M.particles.custom {count=1,lifetime=10,emission='burst',images={blue}},
  }
  scene:particles {name='unsorted-images',width=100,height=80,capacity=1}:motion {
    {at=M.seconds(3),duration=M.seconds(2),style=M.particles.burst {count=1,lifetime=2}},
    {at=M.seconds(1),duration=M.seconds(2),style=M.particles.custom {count=1,lifetime=2,emission='burst',images={red}}},
  }
  scene:particles {name='earlier-images',width=100,height=80,at=M.seconds(3),duration=M.seconds(2),
    style=M.particles.burst {count=1,lifetime=2}}:motion {
    at=M.seconds(1),duration=M.seconds(4),style=M.particles.custom {count=1,lifetime=4,emission='burst',images={red}},
  }
  local before=#scene.children
  fails(function() authored:motion {style=M.particles.custom {count=3,create=function(parent) parent:ellipse {width=1,height=1} end}} end,'initial style')
  fails(function() scene:particles {width=100,height=80,style=M.particles.custom {
    count=1,create=function(parent) parent:rectangle {width=1,height=1};error('bad factory') end,
  }} end,'bad factory')
  fails(function() scene:particles {width=100,height=80,style=M.particles.custom {count=1,create=function() end}} end,'must add particle content')
  fails(function() scene:particles {width=100,height=80}:motion {style=M.particles.custom {create=factory}} end,'initial style')
  -- The explicitly created bare field remains; the failed factories do not.
  assert(#scene.children==before+1,'bad factory left children in the scene')
  assert(created==4)
end}
local render=demo.render
demo.render=function(frame,props,format)
  local before=sampled;local tree=render(frame,props,format);local t=frame/60;local nodes={}
  local function visit(node)
    local name=node.props['layer-id'];if name then nodes[name]=node end
    for _,child in ipairs(node.children) do visit(child) end
  end
  visit(tree)
  local function particle(name,i) return nodes[name..':particle:'..(i or 1)] end
  if frame==18 then
    close(particle('decimal-rate').props.x,4)
    close(particle('decimal-rate').props.y,0)
    close(particle('exclusive-end').props.x,0)
  elseif frame==246 then
    close(particle('delayed-rate').props.x,2)
    close(particle('delayed-rate').props.y,0)
  end
  if t>0 and t<4 then
    local favored=0
    for i=1,128 do
      local a,b=particle('weighted-a',i).children[2].props,particle('weighted-b',i).children[2].props
      assert(a.src==b.src and a.opacity==b.opacity,'weighted images changed for equal seeds')
      assert(a.src==red or a.src==blue,'zero-probability image was selected')
      if a.src==red then favored=favored+1 end
      close(particle('weighted-a',i).children[1].props.opacity,0)
    end
    assert(favored>85 and favored<127,'weighted probability did not affect image selection')
    assert(particle('copied-images').children[2].props.src==red,'image probabilities were not copied')
    assert(particle('optional-probability').children[2].props.src==blue,'omitted image probability failed')
    assert(particle('force-image').children[2].props.src==blue,'custom image_index was ignored')
    assert(particle('later-images').children[2].props.src==blue,'images require an inline declaration')
    local redCount=0
    for i=1,16 do
      local mixed,record=particle('mixed-images',i).children[2].props,particle('record-images',i).children[2].props
      assert(mixed.src==record.src,'mixed image strings and records changed seeded selection')
      assert(mixed.src==red or mixed.src==blue,'mixed image inputs were not copied')
      if mixed.src==red then redCount=redCount+1 end
    end
    assert(redCount>0 and redCount<16,'mixed image selection never used both forms')
    for i=1,4 do
      local point,line,box,circle,disk,path=particle('origin-point',i).props,particle('origin-line',i).props,
        particle('origin-box',i).props,particle('origin-circle',i).props,particle('origin-disk',i).props,particle('origin-path',i).props
      close(point.x,10);close(point.y,12);close(line.y,20);assert(line.x>=0 and line.x<=100)
      assert(box.x>=20 and box.x<=70 and box.y>=25 and box.y<=55)
      close((circle.x-40)^2+(circle.y-40)^2,400);assert((disk.x-40)^2+(disk.y-40)^2<=400)
      close(path.y,30);assert(path.x>=0 and path.x<=100,'path emitter was not copied')
    end
    close(particle('reactive-custom').props.x,5+(t>=1 and 20 or 10)*t+t*t)
    close(particle('reactive-emitter').props.x,t>=1 and 10 or 5)
  end
  if t>1 and t<3 then close(particle('earlier-images').children[2].props.opacity,1) end
  if t>=3 then
    close(particle('unsorted-images').children[2].props.opacity,0)
    close(particle('earlier-images').children[2].props.opacity,0)
  end
  close(nodes['authored-end'].props.width,t>=3 and 1 or 0)
  local active=t>1 and t<3
  assert(sampled-before==(active and 3 or 0),'custom sample ran more than once per particle per render')
  if active then
    for i=1,3 do
      local node=particle('authored',i);close(node.props.x,20+i*5);close(node.props.y,(t-1)/2*40)
      close(node.props.opacity,(1-(t-1)/2)*math.min(1,(t-1)/.12,(3-t)/.2))
      close(node.children[1].props.opacity,0);close(node.children[3].props.opacity,1)
    end
  elseif t>3 and t<4 then
    close(particle('authored').children[3].props.opacity,0);close(particle('authored').children[2].props.opacity,1)
  elseif t>=4 and t<5 then
    close(particle('authored').children[3].props.opacity,0);close(particle('authored').children[2].props.opacity,0)
    close(particle('authored').children[1].props.opacity,1)
  end
  local age=t%2;local expected=t>0 and t<5 and age<1
  close(particle('rate').props.opacity,expected and math.min(1,t/.12,(5-t)/.2) or 0)
  if expected then close(particle('rate').props.x,math.floor(t/2)*2+1);close(particle('rate').props.y,age) end
  assert(created==4,'factory ran while seeking')
  return tree
end
return demo
