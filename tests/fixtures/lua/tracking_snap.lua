local M=Layercake
local function find(n,id)
  if n.props and n.props['layer-id']==id then return n.props end
  for _,c in ipairs(n.children or {})do local p=find(c,id);if p then return p end end
end
local function near(a,b)assert(type(a)=='number' and math.abs(a-b)<1e-5,tostring(a)..' ~= '..tostring(b))end
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  assert(type(M.text_entrance.tracking_snap)=='function','missing tracking_snap')
  for _,value in ipairs{-1,5,0/0}do assert(not pcall(M.text_entrance.tracking_snap,{tracking=value}))end
  local shaped=M.text.shapes('AéV',{font_family='DejaVu Sans',font_size=60,font_weight=600})
  for _,case in ipairs{{scene,'direct',0},{scene:sequence{start=2,duration=9}:group{},'saved',2}}do
    for _,mode in ipairs{'opposite','reverse'}do
      local c=case[1]:text_entrance{text='AéV',font_family='DejaVu Sans',font_weight=600,font_size=60,
        width=600,style=M.text_entrance.tracking_snap{tracking=1},start=.5,duration=1,stagger=0,
        exit_at=3,exit_duration=1,exit_mode=mode}
      assert(#c.parts.glyphs==#shaped.glyphs,'tracking must preserve shaped graphemes')
      for i,p in ipairs(c.parts.glyphs)do p:set{layer_id=case[2]..mode..i}end
    end
  end
end}
local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format);local time=frame/(format.fps or 60)
  local shaped=M.text.shapes('AéV',{font_family='DejaVu Sans',font_size=60,font_weight=600})
  for _,case in ipairs{{'direct',0},{'saved',2}}do
    local dt=time-case[2]
    if dt>=0 then for _,mode in ipairs{'opposite','reverse'}do
      for i,g in ipairs(shaped.glyphs)do
        local p=assert(find(tree,case[1]..mode..i))
        if dt<=.5 or dt>=4 then near(p.opacity,0)end
        if dt>=1.5 and dt<3 then near(p.x,g.x);near(p.opacity,1)end
        if dt==1 then
          if i==1 then assert(p.x<g.x,'entry did not spread glyphs')end
          if i==#shaped.glyphs then assert(p.x>g.x,'entry did not spread glyphs')end
        end
        if dt==3.5 and i==1 then
          assert((mode=='opposite' and p.x>g.x) or (mode=='reverse' and p.x<g.x),'tracking exit direction ignored')
        end
      end
    end end
  end
  return tree
end
return demo
