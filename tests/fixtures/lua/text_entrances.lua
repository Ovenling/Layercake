local M=Layercake
local function near(a,b) assert(math.abs(a-b)<1e-6, tostring(a)..' ~= '..tostring(b)) end
return M.composition{width=1200,height=900,fps=60,duration_in_frames=240,setup=function(scene)
  assert(#M.text_entrance.styles==21)
  local geometry=M.text.shapes('AV é',{font_family='Inter',font_size=80,font_weight=700})
  assert(#geometry.glyphs==4,'accent must remain one grapheme')
  assert(#geometry.words==2 and geometry.glyphs[4].text=='é')
  assert(geometry.width>0 and geometry.height>0 and geometry.path:length()>0)
  assert(geometry.ink_bounds.width>0 and geometry.ink_bounds.height>0)
  for _,case in ipairs{
    {'bad\nline',{}}, {string.char(255),{}}, {'Hello',{font_size=0}},
    {'Hello',{font_weight=1001}}, {'Hello',{font_style='bad'}},
  } do assert(not pcall(M.text.shapes,case[1],case[2])) end
  assert(not pcall(function() geometry.path:rotate_x(10,0,0,0) end))
  local original=geometry.path:length()
  local projected=geometry.path:rotate_x(-60,geometry.width/2,geometry.height/2)
  assert(projected:length()>0 and math.abs(projected:length()-original)>1)
  near(geometry.path:length(),original)
  local before=#scene.children
  for _,name in ipairs(M.text_entrance.styles) do
    assert(not pcall(M.text_entrance[name],{unknown=1}))
    assert(not pcall(M.text_entrance[name],{text='Text belongs on the node'}))
    assert(not pcall(M.text_entrance[name],false))
  end
  for _,case in ipairs{
    {'ribbon_reveal',{padding=-1}}, {'echo_slide',{echo_color_1=1}},
    {'outline_fill',{stroke_width=0/0}}, {'slice_assemble',{slices=2.5}},
    {'slice_assemble',{slices=33}}, {'line_led_reveal',{mark_width=0}},
    {'sweep_relay',{subtext_delay=-1}}, {'sweep_relay',{subtext_duration=0}},
    {'arc_assembly',{arc_x=-1}}, {'arc_assembly',{arc_angle=math.huge}},
  } do assert(not pcall(M.text_entrance[case[1]],case[2])) end
  for _,options in ipairs{
    {style='missing',text='Hello'}, {style=false,text='Hello'},
    {style={},text='Hello'}, {text=''}, {text='Hello',duration=0},
    {text='Hello',stagger=-1}, {text='Hello',text_align='bad'},
    {text='Hello',exit_at=.1}, {text='Hello',exit_at=2,exit_duration=0},
    {text='Hello',exit_duration=.5}, {text='Hello',exit_at=0/0},
    {text='Hello',exit_mode='bad'}, {text='Hello',mark_width=5},
    {style=M.text_entrance.sweep_relay {subtext_delay=.8,subtext_duration=.4},text='Hello'},
    {style=M.text_entrance.sweep_relay {},text='Hello',subtext_align='bad'},
    {style=M.text_entrance.hinge_duet {header_duration=2},text='Hello'},
    {style=M.text_entrance.cursor_conversation {subtext_delay=1},text='Hello',subtext='Hi'},
    {style=M.text_entrance.arc_assembly {},text='One two three',stagger=1},
    {style=M.text_entrance.arc_assembly {subtext_stagger=1},text='Hello',subtext='One two three'},
    {style=M.text_entrance.hinge_duet {},text='Hello',subtext_align='bad'},
    {style=M.text_entrance.cursor_conversation {},text='Hello',subtext='Hi',subtext_font_stretch=49},
  } do assert(not pcall(scene.text_entrance,scene,options)) end
  assert(#scene.children==before,'invalid options must not create scene nodes')
  local results={}
  for i,style in ipairs(M.text_entrance.styles) do
    results[i]=scene:text_entrance({style=M.text_entrance[style] {},text='AV\ngo',font_size=80,width=400,
      duration=1.2,start=.2,subtext=(i>=10 and i<=14) and 'Below the line' or nil})
    assert(results[i].root and results[i].parts and results[i].duration==1.2)
  end
  local plain=scene:text_entrance({style=M.text_entrance.line_led_reveal {},text='No subtext',font_size=80,width=600,duration=1.2,start=.2})
  assert(plain.parts.subtext==nil and #plain.parts.clips==1)
  local fitting=scene:text_entrance({text='A long headline that should fit',font_size=200,width=300})
  assert(fitting.width<=300 and fitting.font_size<200)
  local title=results[10]
  for i,result in ipairs(results) do
    for kind,list in pairs(result.parts) do if type(list)=='table' and list[1] then
      for j,node in ipairs(list) do node:set{layer_id=i..'-'..kind..'-'..j} end
    end end
  end
  title.parts.line:set{layer_id='rule'}
  title.parts.clips[1]:set{layer_id='headline-clip'}
  title.parts.clips[2]:set{layer_id='subtext-clip'}
  title.parts.clips[1].children[1]:set{layer_id='headline'}
  title.parts.subtext:set{layer_id='subtext'}
  -- Corresponding retained trees let the host test compare every serialized
  -- property, including actual projected paths, on entry and reversed exit.
  local function tag(node,prefix)
    node:set{layer_id=prefix}
    for j,child in ipairs(node.children) do tag(child,prefix..'/'..j) end
  end
  for i,style in ipairs(M.text_entrance.styles) do
    for _,mode in ipairs{'entry','exit','fast','opposite','opposite_fast'} do
      local result=scene:text_entrance({style=M.text_entrance[style] {},text='AV\ngo',font_size=80,width=400,
        duration=1.2,start=.2,exit_at=mode~='entry' and 2 or nil,
        exit_duration=(mode=='fast' or mode=='opposite_fast') and .6 or nil,
        exit_mode=(mode=='exit' or mode=='fast') and 'reverse' or nil,
        subtext=(i>=10 and i<=14) and 'Below the line' or nil})
      tag(result.root,mode..'-'..i)
      if mode=='exit' then assert(result.exit_at==2 and result.exit_duration==1.2) end
      if mode=='opposite' then assert(result.exit_mode==(style=='line_led_reveal' and 'reverse' or 'opposite')) end
    end
  end
  assert(M.components.text_entrance==nil and M.components.text_entrance_styles==nil)
  local controls={
    ribbon_reveal={padding=24}, echo_slide={echo_color_1='#225577',echo_color_2='#CC8855'},
    outline_fill={stroke_width=3}, slice_assemble={slices=6},
    line_led_reveal={mark_width=9,line_thickness=6,gap=20},
    sweep_relay={subtext_delay=.1,subtext_duration=.5},
    hinge_duet={header_duration=.7,subtext_delay=.2,subtext_duration=.4},
    cursor_conversation={header_duration=.7,subtext_delay=.2,subtext_duration=.4},
    arc_assembly={header_duration=.7,subtext_delay=.2,subtext_duration=.4,
      subtext_stagger=.04,arc_x=32,arc_y=24,arc_angle=18},
  }
  scene:sequence {start=1,duration=3,setup=function(stage)
    local host=stage:group {x=30,y=40}
    for _,name in ipairs(M.text_entrance.styles) do
      local parameters=controls[name] or {}
      local descriptor=M.text_entrance[name](parameters)
      for _,start in ipairs{.1,.4} do
        local shared={text='AV',font_size=80,width=400,start=start,duration=1.2,
          exit_at=1.8,subtext=(name=='line_led_reveal' or name=='sweep_relay' or
            name=='hinge_duet' or name=='cursor_conversation' or name=='arc_assembly') and 'Below me' or nil,
          subtext_font_size=24,subtext_font_stretch=80,subtext_align='right'}
        shared.style=descriptor
        local actual=host:text_entrance(shared)
        local expected=host.add:text_entrance(shared)
        tag(actual.root,'descriptor-'..name..'/'..start)
        tag(expected.root,'reference-'..name..'/'..start)
      end
    end
  end}
  local sweep=scene:text_entrance({style=M.text_entrance.sweep_relay {},text='Make space\nfor what matters.',
    subtext='Thoughtful moves. Lasting impact.',width=500,font_size=80,start=0,exit_at=2})
  tag(sweep.root,'sweep')
  assert(sweep.duration==.84 and #sweep.parts.clips==3 and sweep.parts.subtext)
  local unicode=scene:text_entrance({style=M.text_entrance.cursor_conversation {},text='éx',font_size=80,width=400,start=0,exit_at=2})
  assert(#unicode.parts.glyphs==2 and #unicode.parts.carets==1 and not unicode.parts.subtext,'typing must retain graphemes and support a header alone')
  tag(unicode.root,'unicode')
  for _,style in ipairs{'hinge_duet','arc_assembly'} do
    local alone=scene:text_entrance({style=M.text_entrance[style] {},text='Hi',font_size=2,width=20})
    assert(not alone.parts.subtext,'paired styles must also support a header alone')
  end
  local tiny=scene:text_entrance({style=M.text_entrance.sweep_relay {},text='Hi',subtext='Bye',font_size=2,width=20})
  assert(tiny.parts.subtext,'small fitted typography must keep a valid subheader font')
end}
