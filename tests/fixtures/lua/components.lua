local C = Layercake.components
local names = C.names()
assert(#names == 303)
for i = 2, #names do assert(names[i-1] < names[i]) end

local samples = {
  glint_text={text='GLINT',width=240,font_size=24},
  mirror_title={text='MIRROR',width=240,font_size=24},
  outline_tunnel={text='ECHO',width=240,font_size=24},
  counterpoint_type={text='MAKE MOTION',width=240,font_size=24},
  spiral_text={text='MOTION',width=240,height=240,font_size=24,copies=2},
  type_mosaic={width=240,height=120,blocks={{text='TYPE',x=5,y=5,width=200,height=80,font_size=48}}},
  beat_replace={beats={{at=0,text='BEAT'},{at=.5,text='CUT'}},width=240,height=120,font_size=32},
  pixel_crash={text='SIGNAL',width=240,height=120,font_size=32},
  zipper_title={text='OPEN',width=240,height=120,font_size=32},
  trace_title={text='TRACE',width=240,height=120,font_size=32},
  type_shuttle={lines={'HIGH','LOW','MID'},width=240,height=120,font_size=32},
  split_headline={text='SOFT',second_text='LOUD',bridge_text='AND STILL',width=240,height=120,font_size=32},
  split_caption={text='SPLIT',caption='IN BETWEEN',width=240,height=120,font_size=32},
  outline_offset={text='REGISTER',width=240,height=120,font_size=32},
  orbit_rings={text='ORBIT',width=240,height=240,font_size=20},
  radar_text={words={{text='SCAN',x=160,y=90}},width=320,height=180},
  text_on_path={text='Layercake',preset='circle'},
  word_cloud={words={{id='motion',text='Motion',weight=75},{id='design',text='Design',weight=40}}},
  exploded_view={parts={{id='shell',width=120,height=80,
    assembled={x=40,y=60},exploded={x=120,y=20},label='Shell'}}},
  poll_results={options={{id='a',votes=1}}},
  scoreboard={teams={{id='a'},{id='b'}}},
  flame_graph={spans={{id='root',start=0,duration=10}}},

  mind_map={nodes={{id='a',label='Topic'},{id='b',label='Detail',parent='a'}}},
  tournament_bracket={entrants={{id='a',name='A'},{id='b',name='B'}}},
  database_schema={tables={{id='a',fields={{id='id',key='primary'}}}}},
  dependency_graph={nodes={{id='a'},{id='b'}},edges={{from='a',to='b'}}},
  decision_tree={nodes={{id='a',label='Ready?'},{id='b',label='Go',parent='a',choice='Yes'}}},
  fishbone={effect='Delay',categories={{id='a',label='People',causes={{id='b',label='Training'}}}}},
  genealogical_tree={people={{id='a',name='Parent'},{id='b',name='Child'}},families={{parents={'a'},children={'b'}}}},
  organization_chart={nodes={{id='a',name='Manager'},{id='b',name='Report',parent='a'}}},
  button_group={items={{text="One"},{text="Two"}}},
  tabs={items={"Home","Explore"}}, sidebar={items={{title="Home"},{title="Settings"}}},
  toolbar={items={"Save","Share"}}, breadcrumb={items={"Home","File"}},
  menu={items={{title="Open",shortcut="Ctrl+O"},{title="Recent",children={{title="First recent file"}}}}},
  radio_group={items={"One","Two"}},
  result_list={items={{title="First",subtitle="Detail"},{title="Second"}}},
  data_table={columns={{key="name",title="Name"}},rows={{name="Ada"}}},
  spreadsheet={columns={"Name","Amount"},rows={{"Ada","12"}}},
  calendar={days={{label="Mon",date="10"}},events={
    {day=1,start=10,finish=11,title="Review"}}},
  form_panel={fields={{label="Name",value="Ada"}}},
  file_tree={items={{name="src",depth=0},{name="main.lua",depth=1}}},
  settings_list={items={{title="Enabled",kind="switch",value=true}}},
  activity_feed={items={{title="Published",time="Today"}}},
  kanban_board={columns={{title="Todo",items={{title="Build"}}}}},
  chat_thread={messages={{text="Hello",mine=true},{text="Hi"}}},
  command_palette={items={{title="Open file"},{title="Run command"}}},
  notification_center={items={{title="Saved",message="Complete"}}},
  terminal={lines={"$ layercake render","Done"}},
  code_diff={lines={{kind="removed",text="old"},{kind="added",text="new"}}},

  log_view={lines={{level="warn",text="Check"},{level="info",text="Ready"}}},
  shortcut={keys={"Ctrl","K"}}, bullet_list={items={"One","Two"}},
  numbered_steps={items={"One","Two"}},
  bar_chart={values={3,5,2}},line_chart={values={3,5,2}},
  donut_chart={values={3,5,2}},sparkline={values={3,5,2}},
  timeline={events={{at=0,label="Start"},{at=1,label="End"}}},
  comparison_bars={items={{label="Fast",value=.8}}},
  avatar_stack={people={{initials="AC"},{initials="BM"}}},

  image_grid={images={{caption="First"},{caption="Second"}}},

  flow_diagram={nodes={{title="Start"},{title="Finish"}}},
  tree_diagram={nodes={{title="Root",depth=0},{title="Child",depth=1,parent=1}}},
  step_path={steps={"Draft","Render","Publish"}},



  qr_code={value="https://layercake.test/demo"},
  sankey={nodes={{id='a'},{id='b'}},links={{from='a',to='b',value=10}}},
  gantt_chart={tasks={{label='Draft',start=0,finish=3,progress=.5}}},

  treemap={items={{label='A',value=3},{label='B',value=2}}},

  venn_diagram={sets={{id='a',label='A'},{id='b',label='B'}}},
  radar_chart={axes={{id='a'},{id='b'},{id='c'}},series={{values={80,50,70}}}},
  box_plot={items={{samples={1,2,3,4,5,6,20}}}},
  filmstrip={items={{caption='First'},{caption='Second'}}},
  caption_track={cues={{start=0,finish=2,text='Hello',speaker='Ada'}}},
  sequence_diagram={participants={'client','server'},messages={{from='client',to='server',text='Request'}}},
  swimlane_diagram={lanes={'client','api'},nodes={{id='send',lane='client',label='Send'},{id='process',lane='api',label='Process',kind='decision'}},edges={{from='send',to='process'}}},

  sunburst_chart={items={{id='root',label='Root',children={{id='a',value=3},{id='b',value=2}}}}},
  candlestick_chart={items={{id='a',open=10,high=14,low=8,close=12,volume=20},{id='b',open=12,high=13,low=9,close=10,volume=10}},indicators={{id='mean',kind='sma',period=2}}},

  math_derivation={steps={{terms={{id='x',text='x'},' = 2'},cancel={'x'}}}},
  chord={items={'A','B'},links={{from='A',to='B',value=2}}},
  calendar_heatmap={start_date='2024-02-27',end_date='2024-03-02',items={{date='2024-02-29',value=3}}},

}

return Layercake.composition{
  -- Keep exhaustive constructor coverage within the ordinary per-scene Lua
  -- budget as the library grows. The integration test executes all four batches.
  inputs={batch=Layercake.inputs.enum{choices={'1','2','3','4'},default='1'}},
  setup=function(scene,inputs)
    local themed=C.with_theme{accent="#e871b4",font_family="Sans Serif"}
    local bound=scene.add:with_theme{accent="#e871b4",font_family="Sans Serif"}
    assert(themed.theme.accent=="#e871b4")
    assert(not pcall(C.with_theme,{unknown="bad"}))
    local container=C.surface(scene,{x=20,y=20,width=900,height=720,
      content=function(slot) slot:text{text="Slot",x=8,y=8,width=100,height=30} end})
    assert(container.parts.content==container.root)
    local first=tonumber(inputs.batch)
    local constructed=0
    for i=first,#names,4 do
      local name=names[i]
      local o=samples[name] or {}
      o.x=10000+i*3
      o.y=20
      local factory=bound
      if type(factory[name])~='function' then
        for _,family in ipairs{'charts','diagrams','math'} do
          if type(bound[family][name])=='function' then factory=bound[family];break end
        end
      end
      local component=factory[name](factory,o)
      assert(component.root.type=="Group" and type(component.parts)=="table",name)
      constructed=constructed+1
    end
    assert(constructed==math.floor((#names+4-first)/4),'catalog batch omitted a builder')
    local button=C.button(scene,{name="pressable",x=40,y=90,variant="raised",
      width=180,height=64,depth=12,text="Click"})
    assert(button.parts.bottom and button.parts.right and button.parts.face_group)
    button:click(scene,{at=.5,press_duration=.1,hold_duration=.15,release_duration=.2})
    local field=C.search_field(scene,{x=40,y=190,value="Search",focused=true})
    field:set_state{value="Updated",caret=3}
    C.checkbox(scene,{x=40,y=260,label="Enabled"}):set_state{checked=true}
    C.switch(scene,{x=40,y=310}):set_state{checked=true}
    C.slider(scene,{x=10000,values={.2,.8}}):set_state{values={.3,.9}}
    C.before_after(scene,{x=10000}):set_state{split=.3}
    local magnifier=C.magnifier(scene,{x=10000,content=function(slot)
      slot:text{text="Zoom",width=100,height=30}
    end})
    assert(magnifier.parts.content.type=="Group")
    assert(C.button(scene,{x=10000,variant="icon"}).parts.icon)
    assert(C.tabs(scene,{x=10000,variant="pills",items={"A","B"}}).parts.indicator)
    local form=C.form_panel(scene,{x=12000,title="Create",fields={
      {label="Name",value="Ada",error="Taken"},
      {label="Notes",type="textarea",value="Hello"},
      {label="Agree",type="checkbox",checked=true}},submit_state="disabled"})
    assert(form.parts.fields[1].helper.props.color==themed.theme.error)
    form:set_state{submit_state="loading",fields={[1]={error="",value="Milo"}}}
    assert(form.parts.submit.parts.label.props.text=="Submitting…")
    local detailed=C.form_panel(scene,{x=12000,width=620,
      description="Create a place for your team.",description_height=48,
      submit_icon="→",fields={
      {label="URL",helper="Choose an address",helper_position="above",
        prefix="example.com/",prefix_width=130,value="team",error="Taken",
        error_icon=true,fill="#112273",height=125},
      {label="Size",value="2–10",
        height=100}}})
    assert(detailed.parts.fields[1].prefix.props.text=="example.com/" and
      detailed.parts.fields[1].error.props.text=="!  Taken" and
      detailed.parts.fields[1].control.parts.surface.props.fill=="#112273" and
      detailed.parts.fields[2].control.parts.value.props.text=="2–10" and detailed.parts.submit_icon)
    local sheet=C.spreadsheet(scene,{x=13000,columns={"Item","Amount"},
      rows={{"Design",{text="2400",align="right"}},
        {"Video",{text="In progress",badge=true,fill="#344866"}}},
      visible_rows=4,
      selected={row=3,col=2},range={row_start=2,row_end=3,
        col_start=2,col_end=2},formula="=SUM(B2:B3)"})
    assert(sheet.parts.reference.props.text=="B3" and
      sheet.parts.range.props.height==84 and
      sheet.parts.cells[3][2].props.text=="In progress" and
      sheet.parts.selection_handle.props.width==7)
    sheet:set_state{selected={row=2,col=1},formula="Design"}
    assert(sheet.parts.reference.props.text=="A2" and
      sheet.parts.formula.props.text=="Design")
    local week=C.calendar(scene,{x=14000,title="Launch week",
      days={{label="Mon"},{label="Tue"}},min_event_height=80,
      events={{day=2,start=10,finish=11,title="Review",detail="Studio"}},
      selected_day=2})
    assert(week.parts.day_highlight.props.x==584 and #week.parts.events==1 and
      week.parts.title.props.text=="Launch week" and
      week.parts.events[1].detail.props.text=="Studio")
    week:set_state{selected_day=1}
    assert(week.parts.day_highlight.props.x==68)
    assert(not pcall(C.calendar,scene,{days={}}))
    assert(not pcall(C.spreadsheet,scene,{columns={}}))
    assert(not pcall(C.qr_code,scene,{value=string.rep("x",79)}))
    assert(not pcall(function() button:set_state{press=1.1} end))
  end
}
