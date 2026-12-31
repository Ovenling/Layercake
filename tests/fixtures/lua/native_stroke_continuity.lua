-- Native cubic and sampled line contours exercise both direct-path data routes.
local M=Layercake
local function circle(cx,cy,r)
  local k=r*.5522847498307936
  return M.path():move_to(cx+r,cy):cubic_to(cx+r,cy+k,cx+k,cy+r,cx,cy+r)
    :cubic_to(cx-k,cy+r,cx-r,cy+k,cx-r,cy)
    :cubic_to(cx-r,cy-k,cx-k,cy-r,cx,cy-r)
    :cubic_to(cx+k,cy-r,cx+r,cy-k,cx+r,cy):close()
end
local function sampledCircle(cx,cy,r)
  local path=M.path():move_to(cx+r,cy)
  for i=1,72 do
    local angle=2*math.pi*i/72
    path:line_to(cx+r*math.cos(angle),cy+r*math.sin(angle))
  end
  return path:close()
end
return M.composition{width=600,height=120,setup=function(scene)
  for index,join in ipairs{'round','miter','bevel'} do
    local x=(index-1)*100
    scene:path{data=circle(x+50,55,36),fill='transparent',stroke='white',
      stroke_width=10,stroke_cap='round',stroke_join=join}
    scene:path{data=sampledCircle(x+350,55,36),fill='transparent',stroke='white',
      stroke_width=10,stroke_cap='round',stroke_join=join}
  end
end}
