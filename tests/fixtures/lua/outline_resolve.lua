local M=Layercake
local records={}
local quick
local function near(a,b)assert(type(a)=='number' and math.abs(a-b)<1e-5,tostring(a)..' ~= '..tostring(b))end
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  assert(type(M.text_entrance.outline_resolve)=='function','missing outline_resolve')
  for _,o in ipairs{{stretch_x=.9},{stretch_x=9},{stretch_y=13},{travel=-1},{travel=4},
    {stroke_width=0},{stroke_width=13},{settle_at=.1},{settle_at=1.1},{fill_start=1},
    {fill_start=-1},{stretch_x=false},{travel=0/0},{outline_color=false}}do
    assert(not pcall(M.text_entrance.outline_resolve,o),'invalid outline resolve descriptor accepted')
  end
  local before=#scene.children
  for _,patch in ipairs{{duration=1,stagger=.2,settle_at=.5},{outline_color='not a color'},
    {stretch_x=false},{fill_start=1},{stroke_width=0/0}}do
    assert(not pcall(function()
      local duration,stagger=patch.duration,patch.stagger
      patch.duration,patch.stagger=nil,nil
      scene:text_entrance{text='FIVE',style=M.text_entrance.outline_resolve(patch),duration=duration,stagger=stagger}
    end),'invalid outline resolve accepted')
    assert(#scene.children==before,'invalid outline resolve allocated nodes')
  end
  local saved=scene:sequence{start=2,duration=9}
  local hosts={{scene,0},{saved:group{},2},{saved:sequence{start=.5,duration=8.5}:group{},2.5}}
  local function title(parent,offset,mode,bound,text)
    local style={stretch_x=4,stretch_y=6,travel=.5,stroke_width=2,settle_at=.75,fill_start=.8}
    local o={text=text,font_family='DejaVu Sans',font_weight=700,font_size=60,font_stretch=100,width=600,
      text_align='center',start=.5,duration=2,stagger=0,exit_at=4,exit_duration=1,exit_mode=mode}
    o.style=M.text_entrance.outline_resolve(style)
    local c=bound and parent.add:text_entrance(o) or parent:text_entrance(o)
    local shape=M.text.shapes(text,{font_family='DejaVu Sans',font_size=60,font_weight=700,font_stretch=100})
    assert(#c.parts.glyphs==#shape.glyphs and #c.parts.outlines==#shape.glyphs and
      #c.parts.fills==#shape.glyphs and #c.parts.settled==1,'outline resolve lost shaped graphemes or paths')
    records[#records+1]={c=c,shape=shape,offset=offset,mode=mode,ascii=text=='DIAMONDS'}
  end
  for _,host in ipairs(hosts)do for _,mode in ipairs{'opposite','reverse'}do for _,bound in ipairs{false,true}do
    title(host[1],host[2],mode,bound,'DIAMONDS')
  end end end
  title(scene,0,'opposite',false,'אב لا é')
  local multiline=scene:text_entrance{text='ONE\nTWO',width=600,font_size=40,
    style=M.text_entrance.outline_resolve{},duration=2,stagger=.05}
  assert(#multiline.parts.lines==2 and #multiline.parts.settled==2)
  quick=scene:text_entrance{text='MOTION',width=600,font_size=40,
    style=M.text_entrance.outline_resolve{}}
end}
local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format);local time=frame/(format.fps or 60)
  if time==.25 then
    for _,glyph in ipairs(quick.parts.glyphs)do near(glyph:_property_value('opacity'),1)end
  end
  if time>=.5 then
    near(quick.parts.settled[1]:_property_value('opacity'),1)
    for _,glyph in ipairs(quick.parts.glyphs)do near(glyph:_property_value('opacity'),0)end
  end
  for _,r in ipairs(records)do
    local dt=time-r.offset
    if dt>=0 then
      local rest=r.c.parts.settled[1]:_property_value('opacity')
      local fill=r.c.parts.fills[1]:_property_value('opacity')
      local outline=r.c.parts.outlines[1]:_property_value('opacity')
      assert(fill>=0 and fill<=1 and outline>=0 and outline<=1)
      near(fill+outline,1)
      if dt<=.5 or dt>=5 then near(rest,0)end
      if dt>=2.5 and dt<=4 then near(rest,1)end
      if dt==2 then near(fill,0);near(outline,1);near(rest,0)end
      if dt==2.25 then assert(fill>0 and fill<1 and outline>0 and outline<1,'late fill phase missing')end
      for i,glyph in ipairs(r.shape.glyphs)do
        local holder=r.c.parts.glyphs[i]
        local visible=holder:_property_value('opacity')
        if dt<=.5 or dt>=5 or dt>=2.5 and dt<=4 then near(visible,0)end
        near(r.c.parts.outlines[i]:_property_value('stroke-width'),2)
        near(holder:_property_value('y'),0)
        local x=holder:_property_value('x')
        assert(x==x and math.abs(x)<1e6,'nonfinite dynamic glyph advance')
        if dt==2 then near(x,glyph.x)end
      end
      if dt==1 and r.ascii then
        local first=r.c.parts.outlines[1]:_property_value('data'):bounds()
        local wide=r.c.parts.outlines[4]:_property_value('data'):bounds()
        local last=r.c.parts.outlines[7]:_property_value('data'):bounds()
        local a,b,c=r.shape.glyphs[1].path:bounds(),r.shape.glyphs[4].path:bounds(),r.shape.glyphs[7].path:bounds()
        assert(first.height>a.height*1.4 and wide.width>b.width*1.5 and last.height>c.height*2,
          'individual vertical and horizontal letter distortion missing')
        local bar=r.c.parts.outlines[2]:_property_value('data'):bounds()
        local original=r.shape.glyphs[2].path:bounds()
        assert(bar.y+bar.height>r.shape.line_ascent+original.height*.3,
          'the stretched bar should extend below the baseline before settling')
      end
      if dt==1.5 and r.ascii then
        local wide=r.c.parts.outlines[4]:_property_value('data'):bounds()
        local tall=r.c.parts.outlines[7]:_property_value('data'):bounds()
        assert(wide.width>r.shape.glyphs[4].path:bounds().width*2 and
          tall.height<r.shape.glyphs[7].path:bounds().height*1.3,
          'horizontal tightening must follow the earlier vertical collapse')
        near(wide.x,r.shape.glyphs[4].path:bounds().x)
      end
    end
  end
  if time==4.75 then
    local out,back=records[1].c.parts.lines[1],records[3].c.parts.lines[1]
    assert(out:_property_value('x')>back:_property_value('x'),'default exit must travel right, reverse left')
  end
  return tree
end
return demo
