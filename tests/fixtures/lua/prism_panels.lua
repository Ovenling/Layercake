local M,T=Layercake,Layercake.transitions
assert(type(T.prism_panels)=='function','missing prism_panels')
for _,o in ipairs{{columns=0},{columns=65},{columns=2.5},{intensity=3},{stagger=.81},
  {glow=-1},{direction='sideways'},{columns=0/0}}do
  assert(not pcall(T.prism_panels,o),'invalid prism option accepted')
end
local defaults=T.prism_panels{}
assert(defaults.duration==.8,'prism default duration changed')
local function shot(color)
  return {duration=3,build=function(scene)
    scene:rectangle{width=640,height=360,fill=color}
    scene:text{text='ANOTHER ANGLE',x=30,y=100,width=580,height=120,font_size=60,color='#fff2e9'}
  end}
end
return M.edit{width=640,height=360,fps=60,scenes={shot('#241126'),
  T.prism_panels{duration=1,columns=6,intensity=1.4,direction='left',stagger=.4,glow=1.1},shot('#e41273')}}
