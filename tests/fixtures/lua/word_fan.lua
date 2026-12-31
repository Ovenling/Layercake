local M=Layercake
local function find(n,id)
  if n.props and n.props['layer-id']==id then return n.props end
  for _,c in ipairs(n.children or {})do local p=find(c,id);if p then return p end end
end
local function near(a,b)assert(type(a)=='number' and math.abs(a-b)<1e-5,tostring(a)..' ~= '..tostring(b))end
local hosts={{'direct',0},{'saved',2},{'nested',2.5}}
local text='אב one é'
local shape,rank
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  assert(type(M.text_entrance.word_fan)=='function','missing word_fan')
  for _,o in ipairs{{spread=-1},{spread=86},{radius=-1},{radius=2049},{radius=0/0},{spread=false}}do
    assert(not pcall(M.text_entrance.word_fan,o),'invalid fan descriptor accepted')
  end
  local before=#scene.children
  for _,o in ipairs{{text='one two three',duration=.1,stagger=.1},{text='one',radius=false}}do
    o.style=M.text_entrance.word_fan{}
    assert(not pcall(scene.text_entrance,scene,o),'invalid fan accepted')
    assert(#scene.children==before,'invalid fan allocated nodes')
  end
  shape=M.text.shapes(text,{font_family='DejaVu Sans',font_size=60,font_weight=600})
  local visual={};rank={}
  for i,w in ipairs(shape.words)do visual[i]={i=i,x=w.x+w.width/2}end
  table.sort(visual,function(a,b)return a.x<b.x end)
  for i,w in ipairs(visual)do rank[w.i]=i end
  local saved=scene:sequence{start=2,duration=9}
  local parents={scene,saved:group{},saved:sequence{start=.5,duration=8.5}:group{}}
  for n,host in ipairs(hosts)do for _,mode in ipairs{'opposite','reverse'}do for _,bound in ipairs{false,true}do
    local o={text=text,font_family='DejaVu Sans',font_size=60,font_weight=600,width=600,
      start=.5,duration=1,stagger=0,exit_at=3,exit_duration=1,exit_mode=mode,
      style=M.text_entrance.word_fan{}}
    local c=bound and parents[n].add:text_entrance(o) or parents[n]:text_entrance(o)
    assert(#c.parts.words==#shape.words and #c.parts.settled==1,'fan must retain shaped words and a whole line')
    local id=host[1]..mode..tostring(bound)
    c.parts.settled[1]:set{layer_id=id..'settled'}
    for i,p in ipairs(c.parts.words)do p:set{layer_id=id..i}end
  end end end
  local single=scene:text_entrance{text='SOLO',font_size=30,width=300,style=M.text_entrance.word_fan{},duration=1,stagger=0}
  single.parts.words[1]:set{layer_id='single'}
end}
local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format);local time=frame/(format.fps or 60)
  for _,host in ipairs(hosts)do
    local dt=time-host[2]
    if dt>=0 then for _,mode in ipairs{'opposite','reverse'}do for _,bound in ipairs{false,true}do
      local id=host[1]..mode..tostring(bound)
      local settled=assert(find(tree,id..'settled'))
      for i,word in ipairs(shape.words)do
        local p=assert(find(tree,id..i))
        for _,key in ipairs{'x','y','scale','rotation','opacity'}do assert(p[key]==p[key] and math.abs(p[key])<1e6)end
        if dt<=.5 or dt>=4 then near(p.opacity,0);near(settled.opacity,0)end
        if dt>=1.5 and dt<=3 then near(p.opacity,0);near(settled.opacity,1)end
        if dt==1 or dt==3.5 then
          assert(p.opacity>0 and settled.opacity==0)
          local side=rank[i]-(#shape.words+1)/2
          if side~=0 then
            local sign=dt==3.5 and mode=='opposite' and -1 or 1
            assert((p.x-word.x)*side*sign>0,'fan must spread in physical word order')
            assert(p.y*sign>0,'fan exit vertical direction ignored')
          end
          if dt==3.5 then assert(mode=='opposite' and p.scale>1 or mode=='reverse' and p.scale<1)end
        end
      end
    end end end
  end
  if time==.5 then assert(math.abs(assert(find(tree,'single')).rotation)>1,'a single word should still tilt')end
  return tree
end
return demo
