local M=Layercake --[[@as Layercake.FixtureApi]]
local function find(n,id)
  if n.props and n.props['layer-id']==id then return n.props end
  for _,c in ipairs(n.children or {})do local p=find(c,id);if p then return p end end
end
local function near(a,b)assert(type(a)=='number' and math.abs(a-b)<1e-5,tostring(a)..' ~= '..tostring(b))end
local demo=M.composition{width=400,height=200,fps=60,duration_in_frames=660,setup=function(scene)
  for _,case in ipairs{{'bounded',{}},{'extended',{extend_scan=true}},{'no-rings',{rings=0}},
    {'shifted',{center_x=.25,center_y=.4}}}do
    local id,extra=case[1],case[2]
    local cx,cy=(extra.center_x or .5)*200,(extra.center_y or .5)*200
    local o={width=200,height=200,start_angle=0,period=4,fade_duration=2,font_size=12,
      words={{text='IN',x=cx+80,y=cy},{text='EDGE',x=cx+90,y=cy},{text='OUT',x=cx+95,y=cy}}}
    for k,v in pairs(extra)do o[k]=v end
    local c=scene:radar_text(o)
    local expected=extra.extend_scan and math.sqrt(100^2+100^2) or 90
    near(M._path_from_svg(c.parts.beam.props.data):bounds().width,expected)
    for _,p in ipairs(c.parts.trail)do
      local b=M._path_from_svg(p.props.data):bounds()
      assert(b.x+b.width<=expected+1e-5,'radar trail extends beyond its scan radius')
    end
    for i,p in ipairs(c.parts.words)do p:set{layer_id=id..i}end
  end
  local before=#scene.children
  assert(not pcall(scene.radar_text,scene,{words={{text='A',x=20,y=20}},extend_scan=1}),'invalid extend_scan accepted')
  assert(#scene.children==before,'invalid extent allocated nodes')
end}
local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format);local time=frame/(format.fps or 60)
  for _,id in ipairs{'bounded','no-rings','shifted','extended'}do
    local age=time%4
    for i=1,3 do
      local p=assert(find(tree,id..i))
      local enabled=i<3 or id=='extended'
      near(p.opacity,enabled and age<2 and (1-age/2)^2 or 0)
    end
  end
  return tree
end
return demo
