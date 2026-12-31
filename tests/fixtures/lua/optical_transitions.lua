local M,T=Layercake,Layercake.transitions
assert(type(T.lens_focus)=='function','missing lens_focus')
assert(type(T.chrome_sweep)=='function','missing chrome_sweep')
local function shot(color)
  return {duration=3,build=function(scene)
    scene:rectangle{width=320,height=180,fill=color}
    scene:text{text='OPTICAL',x=20,y=40,width=280,height=100,font_size=58,color='#fff2e9'}
  end}
end
return M.edit{width=320,height=180,fps=60,scenes={shot('#241126'),
  T.lens_focus{duration=1,intensity=1.2,center_x=.3,center_y=.6},shot('#e41273'),
  T.chrome_sweep{duration=1,direction='up',roughness=.7,angle=15},shot('#100811')}}
