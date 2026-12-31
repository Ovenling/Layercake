local M,C=Layercake,Layercake.components
return M.composition{width=400,height=320,fps=60,duration_in_frames=180,setup=function(scene)
  local value=M.state(0)
  value:set{1000,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
  local common={font_family='DejaVu Sans Mono',font_size=16,font_weight=500,offset=0,
    extension_lines=false,stroke_width=2,label_color='#ffffff'}
  local function dimension(options)
    for key,v in pairs(common) do if options[key]==nil then options[key]=v end end
    return C.measurement_overlay(scene,options)
  end
  dimension{from={20,50},to={380,50},scale=value/360,color='#00ff00'}
  dimension{from={60,100},to={60,300},label='Height',color='#0000ff'}
  dimension{from={160,100},to={360,300},label='Diagonal',color='#ff0000'}
end}
