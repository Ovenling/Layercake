local M=Layercake
local function find(n,id)
  if n.props and n.props['layer-id']==id then return n.props end
  for _,child in ipairs(n.children or {})do local p=find(child,id);if p then return p end end
end
local function near(a,b)assert(type(a)=='number' and math.abs(a-b)<1e-5,tostring(a)..' ~= '..tostring(b))end
---@type Layercake.TextEntranceName[]
local styles={'stretch_snap','type_rush'}
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  local seq=scene:sequence{start=2,duration=9}
  local nested=seq:sequence{start=.5,duration=8.5}
  local hosts={{seq,'saved'},{nested:group{},'nested'}}
  for _,case in ipairs(hosts)do
    local parent,id=case[1],case[2]
    local radar=parent:radar_text{width=200,height=200,words={{text='NORTH',x=100,y=40}},
      font_size=20,period=4,fade_duration=2,max_blur=12,show_scan=false,rings=0}
    radar.parts.words[1]:set{layer_id=id..'-radar'}
    for _,style in ipairs(styles)do
      local title=parent:text_entrance{text='ARRIVE',style=M.text_entrance[style]{},font_size=30,width=300,
        start=.5,duration=1,exit_at=4,exit_duration=.5}
      title.parts.words[1]:set{layer_id=id..'-'..style}
      local bound=parent.add:text_entrance({text='ARRIVE',style=M.text_entrance[style]{},font_size=30,width=300,
        start=.5,duration=1,exit_at=4,exit_duration=.5})
      bound.parts.words[1]:set{layer_id=id..'-bound-'..style}
    end
  end
end}
local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format);local time=frame/(format.fps or 60)
  for _,case in ipairs{{'saved',2},{'nested',2.5}}do
    local id,offset=case[1],case[2];local dt=time-offset
    if dt>=0 then
      local radar=assert(find(tree,id..'-radar'))
      if dt%4==0 then near(radar.opacity,1);near(radar.blur,0)
      elseif dt%4==1 then near(radar.opacity,.25);near(radar.blur,6)
      elseif dt%4>=2 then near(radar.opacity,0)end
      for _,style in ipairs{'stretch_snap','type_rush'}do
        for _,prefix in ipairs{'','bound-'}do
          local p=assert(find(tree,id..'-'..prefix..style))
          if dt<=.5 or dt>=4.5 then near(p.opacity,0)
          elseif dt>=1.5 and dt<4 then near(p.opacity,1);near(p.scale or p['scale-x'],1)end
        end
      end
    end
  end
  return tree
end
return demo
