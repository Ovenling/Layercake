local M=Layercake
local function find(n,id)
  if n.props and n.props['layer-id']==id then return n.props end
  for _,child in ipairs(n.children or {}) do local p=find(child,id);if p then return p end end
end
local function near(a,b) assert(type(a)=='number' and math.abs(a-b)<1e-5,tostring(a)..' ~= '..tostring(b)) end
local words={{text='NORTH',x=100,y=40},{text='EAST',x=160,y=100},{text='SOUTH',x=100,y=160},{text='WEST',x=40,y=100},{text='CENTER',x=100,y=100}}
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  assert(type(M.components.radar_text)=='function','missing radar_text builder')
  local function make(parent,id,extra)
    local o={width=200,height=200,words=words,font_size=16,period=4,fade_duration=2,max_blur=12,show_scan=false,rings=0}
    for k,v in pairs(extra or {}) do o[k]=v end
    local c=parent:radar_text(o)
    assert(c.root and #c.parts.words==5 and c.parts.beam and c.parts.rings,'radar parts are missing')
    for i,n in ipairs(c.parts.words) do n:set{layer_id=id..'-'..i} end
    c.parts.beam:set{layer_id=id..'-beam'}
  end
  make(scene,'cw');make(scene,'ccw',{clockwise=false});make(scene,'wrap',{start_angle=270});make(scene,'delay',{start=1})
  scene:sequence{start=1,duration=10,setup=function(stage)make(stage:group{},'local')end}
  local before=#scene.children
  local sparse={words[1],words[2],words[3],words[4]};sparse[2]=nil
  for _,patch in ipairs{{period=0},{period=0/0},{fade_duration=5},{fade_duration=0},{max_blur=65},{clockwise=1},
    {show_scan=1},{rings=2.5},{center_x=2},{words={}},{words=sparse},{words={{text='',x=10,y=10}}},{words={{text='A',x=0/0,y=10}}}} do
    local o={width=200,height=200,words=words,period=4,fade_duration=2}
    for k,v in pairs(patch)do o[k]=v end
    assert(not pcall(scene.radar_text,scene,o),'invalid radar option accepted')
    assert(#scene.children==before,'invalid radar option leaked native nodes')
  end
  local deferred=scene.add:group{children={M.add:radar_text{ref='scan',width=200,height=200,words=words,period=4,fade_duration=2}}}
  assert(deferred.children.scan.parts.words[1],'deferred radar constructor lost its component handle')
end}
local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format);local time=frame/(format.fps or 60)
  for _,case in ipairs{{'cw',{0,1,2,3,0},0},{'ccw',{0,3,2,1,0},0},{'wrap',{0,1,2,3,0},0},{'delay',{0,1,2,3,0},1},{'local',{0,1,2,3,0},1}} do
    local id,hits,offset=case[1],case[2],case[3]
    if id~='local' or time>=1 then
      for i,first in ipairs(hits) do
        local p=assert(find(tree,id..'-'..i),'missing radar word')
        local t=time-offset-first
        if t<0 then near(p.opacity,0)
        else
          local age=t%4
          if age==0 then near(p.opacity,1);near(p.blur,0)
          elseif age>=2 then near(p.opacity,0)
          elseif age==1 then near(p.opacity,.25);near(p.blur,6)
          else assert(p.opacity>0 and p.opacity<1 and p.blur>0 and p.blur<12,'radar decay must be gradual after an immediate hit') end
        end
      end
      near(find(tree,id..'-beam').opacity,0)
    end
  end
  return tree
end
return demo
