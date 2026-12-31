local M=Layercake
local bad={
  app_dock={apps={}},
  token_input={selected={1,1}},
  reorderable_list={to_index=99},
  swipe_actions={action='unknown'},
  collaborative_cursors={cursors={}},
  video_timeline={length=-1},
  radial_menu={choice=0},
  variable_font_inspector={weight=0},
  spreadsheet_autofill={rows=0},
  date_range_picker={month=13},
  drag_to_schedule={day=0},
}

-- Verify calculated results on the retained parts, independently of motion.
local examples={
  spreadsheet_autofill={
    patch={first=11,step=-3},
    text={value_1='11',value_5='-1',value_7='-7'},
  },
  date_range_picker={
    patch={month=2,year=2024,first_day=28,last_day=29},
    text={count='2 days',date_2='29 Feb 2024'},
    invalid={year=2025},
  },
  drag_to_schedule={
    patch={hour=13},
    text={range='13:00 – 14:00'},
    invalid={hours=2},
  },
}

local function probe(stage,name)
  assert(bad[name],name..' is missing invalid options')
  local count=#stage.children
  for _,options in ipairs{{width=-1},{progress=1.2},{duration=0},{accent='bad color'},
                          {show_cursor=0},{unexpected=true},bad[name]} do
    assert(not pcall(M.components[name],stage,options),name..' accepted invalid input')
    assert(#stage.children==count,name..' attached nodes before validation')
  end
  local themed=stage.add:with_theme {accent='#CC55AA',surface='#172738'}
  local c=themed[name](themed,{width=320,height=240,progress=0})
  assert(c.root and c.add==c.root.add and c.parts.content.type=='Clip')
  assert(c.layout.width==320 and c.layout.height==240)
  local parts={}
  for k,node in pairs(c.parts) do parts[k]=node end
  local example=examples[name]
  if example then
    c:set_state(example.patch):set_state{progress=1}
    if example.invalid then assert(not pcall(c.set_state,c,example.invalid)) end
    for key,expected in pairs(example.text) do
      local actual=parts[key]:_property_value('text')
      assert(actual==expected,name..'.'..key..' expected '..expected..', got '..tostring(actual))
    end
  end
  local p=M.state.derived(function(ctx) return math.min(1,ctx.time/1.6) end)
  c:set_state {progress=p, x=28, opacity=.8}
  c:set_state {y=p:map(function(x) return x*16 end)}
  for _,patch in ipairs{{width=640},{progress=-1},{duration=0},{at=-1},{unknown=true}} do
    patch.x=123
    assert(not pcall(c.set_state,c,patch),name..' accepted invalid patch')
    assert(c.root:_property_value('x')==28,name..' did not roll back invalid state')
  end
  stage:on_frame(function(ctx)
    assert(math.abs(ctx.time-ctx.global_time-.125)<1e-6)
    assert(math.abs(c.root:_property_value('y')-10*ctx.time)<1e-6,name..' lost local clock')
    assert(c.root:_property_value('opacity')==.8,name..' dropped a previous patch')
    for k,node in pairs(parts) do assert(c.parts[k]==node,name..' replaced '..k) end
  end)
end

return M.composition {
  width=672,height=392,fps=60,duration_in_frames=120,
  inputs={
    objects=M.inputs.array {items=M.inputs.string {},min_length=1,max_length=4},
    sheet=M.inputs.boolean {default=false},
  },
  setup=function(scene,inputs)
    if inputs.sheet then
      local progress=M.state.derived(function(ctx)return ctx.time*.63 end)
      for i,name in ipairs(inputs.objects) do
        scene.add[name](scene.add,{x=(i-1)%2*336+8,y=math.floor((i-1)/2)*196+8,
                                  width=320,height=180,progress=progress})
      end
      return
    end
    scene:sequence {start=0,time_origin=-.125,duration=2,setup=function(stage)
      for _,name in ipairs(inputs.objects) do probe(stage,name) end
    end}
  end,
}
