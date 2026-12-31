local M = Layercake
local function value(a, b, c)
  local v = M.state(a)
  v:set { b, at = M.seconds(.6), duration = M.seconds(2.6), easing = 'in_out_cubic' }
  v:set { c, at = M.seconds(4.4), duration = M.seconds(2.2), easing = 'in_out_cubic' }
  return v
end

return M.composition {
  width = 1040, height = 322, fps = 60, duration_in_frames = 480,
  setup = function(scene)
    scene:rectangle { width = 1040, height = 322, fill = '#1B2A38' }
    local axes = { {id='speed',label=''}, {id='clarity',label=''}, {id='control',label=''}, {id='reach',label=''}, {id='ease',label=''} }
    -- The showcase crosses two series at identical points. Its round polygon
    -- outlines previously flashed as solid fills at frames 105, 107, 125, etc.
    M.components.radar_chart(scene, {
      width=520, height=322, radius=112, max=100, axes=axes, legend=false,
      series={
        {id='a', color='#79E3BE', values={value(50,90,70),value(70,60,85),85,55,value(80,65,90)}},
        {id='b', color='#8EB6FF', values={75,value(45,85,65),60,90,value(60,80,70)}},
      },
    })
    -- Consecutive zero vertices also coincide, within a single series.
    local collapsed = M.components.radar_chart(scene, {
      x=520, width=520, height=322, radius=112, max=100, axes=axes,
      fill_opacity=0, legend=false,
      series={{color='#8EB6FF', values={value(0,90,0),0,0,value(0,55,0),0}}},
    })
    -- Zoom while the values are settled, exercising retained stroke precision.
    local zoom = M.state(1)
    zoom:set { 1.12, at=M.seconds(3.4), duration=M.seconds(.8), easing='linear' }
    collapsed.root:set { scale=zoom }
  end,
}
