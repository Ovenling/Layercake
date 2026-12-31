local M=Layercake
local function find(n,id)
  if n.props and n.props['layer-id']==id then return n.props end
  for _,c in ipairs(n.children or {})do local p=find(c,id);if p then return p end end
end
local function near(a,b)assert(type(a)=='number' and math.abs(a-b)<1e-5,tostring(a)..' ~= '..tostring(b))end
local hosts={{'direct',0},{'saved',2},{'nested',2.5}}
local text='O é אב'
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  assert(type(M.text_entrance.center_fold)=='function','missing center_fold')
  assert(type(M.text_entrance.glyph_swirl)=='function','missing glyph_swirl')
  for _,case in ipairs{{'center_fold',{fold_angle=0}},{'center_fold',{fold_angle=86}},
    {'center_fold',{perspective=.9}},{'center_fold',{perspective=9}},
    {'glyph_swirl',{radius=-1}},{'glyph_swirl',{radius=2049}},{'glyph_swirl',{turns=4}},
    {'glyph_swirl',{tilt=181}},{'glyph_swirl',{radius=0/0}}}do
    assert(not pcall(M.text_entrance[case[1]],case[2]),'invalid folded style accepted')
  end
  local before=#scene.children
  for _,style in ipairs{'center_fold','glyph_swirl'}do
    assert(not pcall(scene.text_entrance,scene,{text='one\ntwo\nthree',duration=.1,stagger=.1,
      style=M.text_entrance[style]{}}),'impossible stagger accepted')
    assert(#scene.children==before,'invalid stagger allocated nodes')
    local bad={[style=='center_fold' and 'fold_angle' or 'radius']=false}
    assert(not pcall(M.text_entrance[style],bad),'style accepted a boolean numeric control')
    assert(#scene.children==before,'invalid control allocated nodes')
  end
  local saved=scene:sequence{start=2,duration=9}
  local parents={scene,saved:group{},saved:sequence{start=.5,duration=8.5}:group{}}
  local shape=M.text.shapes(text,{font_family='DejaVu Sans',font_size=60,font_weight=600})
  for n,host in ipairs(hosts)do
    for _,style in ipairs{'center_fold','glyph_swirl'}do
      for _,mode in ipairs{'opposite','reverse'}do
        for _,bound in ipairs{false,true}do
          local id=host[1]..style..mode..tostring(bound)
          local o={text=text,font_family='DejaVu Sans',font_weight=600,font_size=60,width=600,
            start=.5,duration=1,stagger=0,exit_at=3,exit_duration=1,exit_mode=mode}
          o.style=M.text_entrance[style]{}
          local c=bound and parents[n].add:text_entrance(o) or parents[n]:text_entrance(o)
          local moving=style=='center_fold' and c.parts.folds or c.parts.glyphs
          assert(#moving==(style=='center_fold' and 2 or #shape.glyphs),'shaped topology changed')
          assert(#c.parts.settled==1,'missing whole shaped endpoint')
          c.parts.settled[1]:set{layer_id=id..'settled'}
          for i,p in ipairs(moving)do p:set{layer_id=id..i}end
        end
      end
    end
  end
  -- Multiline line stagger and both minimum/maximum projection controls.
  local c=scene:text_entrance{text='O\né',font_size=60,width=600,start=.5,duration=1,stagger=.2,
    style=M.text_entrance.center_fold{fold_angle=85,perspective=1}}
  assert(#c.parts.folds==4 and #c.parts.settled==2)
  c.parts.folds[3]:set{layer_id='staggered-fold'}
end}
local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format);local time=frame/(format.fps or 60)
  for _,host in ipairs(hosts)do
    local dt=time-host[2]
    if dt>=0 then for _,style in ipairs{'center_fold','glyph_swirl'}do
      for _,mode in ipairs{'opposite','reverse'}do for _,bound in ipairs{false,true}do
        local id=host[1]..style..mode..tostring(bound)
        local rest=assert(find(tree,id..'settled'))
        local p=assert(find(tree,id..1))
        for _,key in ipairs{'x','y','scale','rotation','opacity'}do
          if p[key]~=nil then assert(p[key]==p[key] and math.abs(p[key])<1e6,'nonfinite folded geometry')end
        end
        if dt<=.5 or dt>=4 then near(p.opacity,0);near(rest.opacity,0)end
        if dt>=1.5 and dt<=3 then near(rest.opacity,1);near(p.opacity,0)end
        if dt==1 or dt==3.5 then
          assert(p.opacity>0 and rest.opacity==0,'moving paths must replace the settled line')
          if style=='glyph_swirl' and dt==3.5 then
            assert((mode=='opposite' and p.scale>1) or (mode=='reverse' and p.scale<1),'swirl exit direction ignored')
          end
        end
      end end
    end end
  end
  if time<=.7 then near(assert(find(tree,'staggered-fold')).opacity,0)end
  return tree
end
return demo
