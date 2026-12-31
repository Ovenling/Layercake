local M=Layercake
return M.composition{width=260,height=210,fps=60,duration_in_frames=120,setup=function(scene)
  scene:type_shuttle{lines={'EDGE','TAIL'},x=34,y=26,width=48,height=20,period=2,visible_rows=2,
    font_size=38,font_family='DejaVu Sans',edge_blur=24,color='#ffffff',lane_color='#00000000'}
end}
