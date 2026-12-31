local M=Layercake
local function find(n,id)
  if n.props and n.props['layer-id']==id then return n.props end
  for _,child in ipairs(n.children or {})do local p=find(child,id);if p then return p end end
end
local function near(a,b)assert(type(a)=='number' and math.abs(a-b)<1e-5,tostring(a)..' ~= '..tostring(b))end
local demo=M.composition{width=300,height=240,fps=60,duration_in_frames=660,setup=function(scene)
  for i,clockwise in ipairs{true,false}do
    local c=scene:radar_text{width=200,height=200,
      words={{text='ON THE RAY',x=100+50*math.cos(math.rad(30)),y=100+50*math.sin(math.rad(30))}},
      start_angle=30,clockwise=clockwise,period=4,fade_duration=2,max_blur=12,start=.5,show_scan=false,rings=0}
    c.parts.words[1]:set{layer_id='seam-'..i}
  end
end}
local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format);local time=frame/(format.fps or 60)
  for i=1,2 do local p=assert(find(tree,'seam-'..i))
    if time<.5 then near(p.opacity,0)
    elseif (time-.5)%4==0 then near(p.opacity,1);near(p.blur,0)
    elseif (time-.5)%4>=2 then near(p.opacity,0)end
  end
  return tree
end
return demo
