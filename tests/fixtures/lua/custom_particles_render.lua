local M=Layercake
local red,blue='../particles/red.png','../particles/blue.png'
local function rect(parent) parent:rectangle {x=-.5,y=-.25,width=1,height=.5,fill='#00FF00'} end
return M.composition {width=400,height=240,fps=60,duration_in_frames=240,setup=function(scene)
  scene:particles {x=0,y=0,width=100,height=100,duration=M.seconds(1.5),style=M.particles.custom {
    count=1,size=24,lifetime=2,speed=0,emission='burst',fade_in=0,fade_out=0,
    emitter=M.emitter.point {x=50,y=50},images={red,{src=blue,probability=0}},
  }}
  scene:particles {x=100,y=0,width=100,height=100,duration=M.seconds(1.5),style=M.particles.custom {
    count=1,size=24,lifetime=2,speed=0,emission='burst',fade_in=0,fade_out=0,
    emitter=M.emitter.point {x=50,y=50},create=rect,
  }}
  scene:particles {x=200,y=0,width=100,height=100,duration=M.seconds(1.5),style=M.particles.custom {
    count=1,size=24,lifetime=2,speed=0,emission='burst',images={blue},emitter=M.emitter.point {x=20,y=50},
    sample=function(p) return {x=p.x+40*p.progress,scale=p.size*(1+p.progress),opacity=.5} end,
  }}
  scene:particles {x=230,y=170,width=12,height=12,duration=M.seconds(1.5),style=M.particles.custom {
    count=1,size=40,lifetime=2,speed=0,emission='burst',fade_in=0,fade_out=0,images={blue},
  }}
  scene:particles {x=0,y=110,width=100,height=100,duration=M.seconds(1.5),style=M.particles.custom {
    count=1,size=24,lifetime=2,speed=0,emission='burst',fade_in=0,fade_out=0,images={'../particles/wide.png'},
  }}
  local changing=scene:particles {x=300,y=0,width=80,height=100,duration=M.seconds(.4),style=M.particles.custom {
    count=1,size=24,lifetime=2,speed=0,emission='burst',create=rect,
  }}
  changing:motion {
    {at=M.seconds(.4),duration=M.seconds(.4),style=M.particles.custom {count=1,size=24,lifetime=2,speed=0,emission='burst',images={blue}}},
    {at=M.seconds(.8),duration=M.seconds(.7),style=M.particles.burst {count=1,size=24,lifetime=2,speed=0,colors={'#FF0000'}}},
  }
end}
