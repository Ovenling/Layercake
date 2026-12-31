local M,T=Layercake,Layercake.transitions
assert(type(T.whip_pan)=='function','missing whip_pan')
local function shot(color)
  return {duration=3,build=function(scene)
    scene:rectangle{width=320,height=180,fill=color}
    scene:text{text='WHIP',x=30,y=40,width=260,height=100,font_size=64,color='#ffffff'}
  end}
end
return M.edit{width=320,height=180,fps=60,
  scenes={shot('#30182c'),T.whip_pan{duration=1,direction='left',intensity=1.2},shot('#e41273')}}
