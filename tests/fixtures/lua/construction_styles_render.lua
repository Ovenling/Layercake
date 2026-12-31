local M=Layercake
local source=M.geometry.polyline({0,0,60,0,60,60,0,60},true)
local target=M.geometry.polyline({30,0,60,30,30,60,0,30},true)
return M.composition {width=400,height=240,fps=60,duration_in_frames=240,setup=function(scene)
  scene:path {x=20,y=20,width=60,height=60,data=source,fill='#FF0000'}
    :motion {duration=M.seconds(1),easing='linear',style=M.motion.morph.path {to=target}}
  local logo=scene:group {x=120,y=20,width=80,height=60}
  logo:rectangle {width=20,height=60,fill='#00FF00'}
  logo:rectangle {x=30,width=20,height=60,fill='#0000FF'}
  logo:motion {duration=M.seconds(1),easing='linear',style=M.motion.assembly.cascade {direction='bottom',distance=20,stagger=.1}}
  scene:path {x=20,y=130,data=M.path():move_to(0,0):line_to(150,0),fill='#00000000',stroke='#FFFFFF',stroke_width=4}
    :motion {duration=M.seconds(1),easing='linear',style=M.motion.assembly.connect {}}
  scene:particles {x=230,y=10,width=150,height=180,at=M.seconds(.25),duration=M.seconds(1),
    style=M.particles.burst {count=8,size=12,speed=0,lifetime=1,colors={'#00FF00'}}}
  scene:particles {x=370,y=200,width=12,height=12,capacity=1}
    :motion {duration=M.seconds(1),style=M.particles.burst {count=1,size=40,speed=0,lifetime=1,colors={'#00FF00'}}}
  local svgFrom='<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 60 60"><path fill="#FF0000" fill-rule="evenodd" d="M10 10H50V50H10Z M20 20H40V40H20Z"/><rect width="6" height="6" fill="#00FF00"/></svg>'
  local svgTo='<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 60 60"><rect x="10" y="10" width="40" height="40" fill="#0000FF"/></svg>'
  scene:vector {x=20,y=170,width=60,height=60,src=svgFrom,capacity=2}
    :motion {duration=M.seconds(1),easing='linear',style=M.motion.morph.svg {to=svgTo}}
  scene:particles {x=110,y=165,width=100,height=70,
    duration=M.seconds(1.5),style=M.particles.smoke {
      count=1,size=50,speed=0,spread=0,turbulence=0,density=.8,lifetime=1,colors={'lime'},
    },
  }
  scene:particles {x=220,y=200,width=50,height=35,capacity=1}:motion {
    {duration=M.seconds(.5),style=M.particles.smoke {count=1,size=20,lifetime=2}},
    {at=M.seconds(.5),duration=M.seconds(1),style=M.particles.burst {count=1,size=20,speed=0,lifetime=1,colors={'#FF0000'}}},
  }
end}
