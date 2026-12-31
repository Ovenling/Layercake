local M = Layercake
return M.composition {
  width=824, height=486, fps=60, duration_in_frames=480,
  setup=function(scene)
    local x,y=M.state(.65),M.state(2.25)
    for _,change in ipairs{{3.3,2,1.2,1.65},{5.8,1.8,.85,2.5}} do
      x:set {change[3],at=M.seconds(change[1]),duration=M.seconds(change[2]),easing='in_out_cubic'}
      y:set {change[4],at=M.seconds(change[1]),duration=M.seconds(change[2]),easing='in_out_cubic'}
    end
    local geometry=M.state.derived(function()
      local px,py=x:get(),y:get()
      local a,b=math.sqrt((1.6-px)^2+py^2),math.sqrt((1.6+px)^2+py^2)
      local oy=(px^2+py^2-1.6^2)/(2*py)
      local hy=(1.6^2-px^2)/py
      local perimeter=a+b+3.2
      return {A={-1.6,0},O={0,oy},N={px/2,(oy+hy)/2},
        I={(-1.6*a+1.6*b+3.2*px)/perimeter,3.2*py/perimeter},
        R=math.sqrt(1.6^2+oy^2),r=3.2*py/perimeter}
    end)
    local points={}
    for _,id in ipairs{'A','O','N','I'} do
      points[#points+1]={id=id,visible=false,label='',
        x=geometry:map(function(g)return g[id][1] end),
        y=geometry:map(function(g)return g[id][2] end)}
    end
    -- Retain the showcase's local circle coordinates and SVG rounding. Its
    -- circumcircle used to flash as a filled disk at 259, 391, 439, etc.
    M.components.geometry_board(scene,{
      width=824,height=486,padding=22,x_min=-2.2,x_max=2.6,y_min=-1.4,y_max=3.1,
      points=points,circles={
        {center='O',through='A',color='#ff0000',line_width=2.5,at=1.35,duration=1.4},
        {center='N',radius=geometry:map(function(g)return g.R/2 end),color='#0000ff',line_width=2.5,at=2.2,duration=1},
        {center='I',radius=geometry:map(function(g)return g.r end),color='#00ff00',line_width=2.5,at=1.8,duration=1.2},
      },
    })
  end,
}
