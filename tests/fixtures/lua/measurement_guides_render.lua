local M,C=Layercake,Layercake.components
return M.composition{width=320,height=300,fps=60,duration_in_frames=1,setup=function(scene)
  local function dimension(options)
    options.label=''
    options.arrows=false
    return C.measurement_overlay(scene,options)
  end
  dimension{from={80,80},to={240,80},offset=-24,color='#00ff00'}
  dimension{from={80,220},to={240,220},offset=24,color='#00ff00'}
  dimension{from={80,80},to={80,220},offset=24,color='#0000ff'}
  dimension{from={240,80},to={240,220},offset=-24,color='#0000ff'}
end}
