local M,C=Layercake --[[@as Layercake.FixtureApi]],Layercake.components
local function near(a,b,message)assert(math.abs(a-b)<.01,message..': '..tostring(a)..' vs '..tostring(b))end
return M.composition{fps=60,duration_in_frames=240,
 inputs={case=M.inputs.enum{choices={'activity','breadcrumb','settings','text','file','diff','slider','switch','step','tree','menu','qr'},default='activity'}},
 setup=function(scene,inputs)
  assert(type(C.timeline)=='function','distinct time-based timeline is missing')
  local stage=scene:sequence{start=0,duration=4}
  if inputs.case=='activity' then
   local c=C.activity_feed(stage,{row_height=64,items={{text='Info',state='info'},{text='Warning',state='warning'}}})
   local p=c.parts.entries[1]
   local ink=p.symbol_ink_bounds
   near(p.symbol_path.props.y+ink.y+ink.height/2,p.circle.props.y+p.circle.props.height/2,'activity symbol ink off center')
   near(p.symbol_path.props.x+ink.x+ink.width/2,p.circle.props.x+p.circle.props.width/2,'activity symbol ink off center horizontally')
  elseif inputs.case=='breadcrumb' then
   local c=C.breadcrumb(stage,{items={'Home'},max_items=3})
   assert(c.parts.segments[2].clip and c.parts.segments[2].clip.type=='Clip','breadcrumb lacks clipped segment viewport')
   c:animate_to(stage,{items={'Home','Projects'},at=1,duration=1,easing='linear'})
   c:animate_to(stage,{items={'Home'},at=3,duration=.5,easing='linear'})
   local rapid=C.breadcrumb(stage,{items={'Home'},max_items=2})
   rapid:animate_to(stage,{items={'Home','Project'},at=1,duration=2,easing='linear'})
   rapid:animate_to(stage,{items={'Home'},at=2,duration=1,easing='linear'})
   local retract=C.breadcrumb(stage,{items={'Home','Projects','Details'}})
   retract:animate_to(stage,{items={'Home'},at=2,duration=1,stagger=.5,easing='linear'})
   local reopen=C.breadcrumb(stage,{items={'Home','Old'}})
   reopen:animate_to(stage,{items={'Home'},at=1,duration=1,easing='linear'})
   reopen:animate_to(stage,{items={'Home','New'},at=2.5,duration=2,easing='linear'})
   local inkCrumb=C.with_theme{font_family='DejaVu Sans'}.breadcrumb(stage,{items={'jf'},font_size=24})
   local ink=M.text.shapes('jf',{font_family='DejaVu Sans',font_size=24,font_weight=400}).ink_bounds
   assert(inkCrumb.parts.items[1].props.x+ink.x>=0,'breadcrumb clips negative glyph bearing')
   stage:on_frame(function(ctx)
    local p=c.parts.segments[2]
    if ctx.frame==90 then
     assert(p.root.props.x<0 and p.root.props.x>-p.root.props.width,'breadcrumb does not slide from left')
     near(p.root.props.y,0,'breadcrumb moves vertically');near(p.root.props.opacity,1,'breadcrumb fades instead of clipped reveal')
    elseif ctx.frame==120 then near(rapid.parts.segments[2].root.props.x,-rapid.parts.segments[2].root.props.width*.5,'interrupted breadcrumb snaps')
    elseif ctx.frame==126 then
     near(retract.parts.segments[2].root.props.x,0,'breadcrumb retracts earlier segment first')
     assert(retract.parts.segments[3].root.props.x<0,'last breadcrumb segment does not retract first')
    elseif ctx.frame==180 then assert(reopen.parts.items[2].props.text=='New','reopened breadcrumb shows removed label')
    elseif ctx.frame==210 then assert(p.clip._layercake_hidden,'removed breadcrumb viewport visible') end
   end)
  elseif inputs.case=='settings' then
   local c=C.settings_list(stage,{row_height=88,items={{title='One',value='Yes'},{title='Two',subtitle='Description',kind='switch',value=true}}})
   near(c.parts.rows[1].title.props.y+c.parts.rows[1].title.props.height/2,44,'setting title off center')
   local a=c.parts.rows[2].accessory.root
   near(a.props.y+a.props.height/2,132,'setting switch off center')
   local p=c.parts.rows[2]
   near((p.title.props.y+p.subtitle.props.y+p.subtitle.props.height)/2,132,'settings text block off center')
  elseif inputs.case=='text' then
   local c=C.with_theme{font_family='Inter'}.text_field(stage,{width=400,height=64,value='Wi',focused=true})
   local width=M.text.measure_text('Wi',{font_size=18,font_family='Inter',wrap='none',width=100000}).width
   near(c.parts.value.props.y+c.parts.value.props.height/2,32,'field text box off center')
   near(c.parts.caret.props.x,14+width,'text caret uses estimated character width')
   c:set_state{value='hé😀',caret=2}
   near(c.parts.caret.props.x,14+M.text.measure_text('hé',{font_size=18,font_family='Inter',wrap='none',width=100000}).width,'UTF8 caret wrong')
  elseif inputs.case=='file' then
   local c=C.file_tree(stage,{row_height=28,items={{name='Folder',folder=true},{name='README.md'}}})
   local p=c.parts.rows[1]
   assert(p.icon.props.x-(p.disclosure.props.x+12)>=6,'folder chevron gap too small')
   local q=c.parts.rows[2];near(q.label.props.y+(q.label.props.height-q.line_height)/2+q.ink_bounds.y+q.ink_bounds.height/2,q.icon.props.y+q.icon.props.height/2,'README row ink off center')
  elseif inputs.case=='diff' then
   local c=C.code_diff(stage,{lines={{text='scene:sequence {'},{text='}'}}})
   assert(c.parts.lines[1].props.x>=0,'code diff clips leading glyph')
  elseif inputs.case=='slider' then
   local c=C.slider(stage,{width=300,value=.25})
   assert(c.parts.second_thumb,'slider needs handles for changing mode')
   assert(c.parts.second_thumb._layercake_hidden,'single slider shows range handle')
   c:set_state{values={.2,.7}}
   assert(not c.parts.second_thumb._layercake_hidden,'slider cannot switch to range')
   near(c.parts.fill.props.x,9+282*.2,'range fill not aligned to thumb center')
   near(c.parts.fill.props.width,282*.5,'range fill width wrong')
   c:set_state{value=.5}
   assert(c.parts.second_thumb._layercake_hidden,'range slider cannot switch back')
  elseif inputs.case=='switch' then
   local c=C.switch(stage,{checked=false})
   c:animate_to(stage,{checked=true,at=1,duration=1,easing='linear'})
   c:animate_to(stage,{checked=false,at=2.5,duration=1,easing='linear'})
   stage:on_frame(function(ctx)if ctx.frame==90 then near(c.parts.thumb.props.x,13,'later switch transition overwrites earlier one')end end)
  elseif inputs.case=='step' then
   local c=C.step_path(stage,{steps={{label='A'},{label='B'},{label='C'}}})
   assert(type(c.animate)=='function','step path has no coordinated reveal')
   c:animate(stage,{at=1,duration=.5,stagger=.6,connector_duration=.2})
   stage:on_frame(function(ctx)
    if ctx.frame==60 then near(c.parts.steps[2].root.props.opacity,0,'future step visible');near(c.parts.steps[2].label.props.opacity or 1,0,'future step label visible');near(c.parts.edges[1].props['trim-end'],0,'future step line visible')
    elseif ctx.frame==102 then assert(c.parts.edges[1].props['trim-end']>0,'incoming step line not drawing');near(c.parts.steps[2].root.props.opacity,0,'step appears before incoming line')end
   end)
  elseif inputs.case=='tree' then
   local c=C.tree_diagram(stage,{nodes={{title='Root',depth=0},{title='Child',depth=1,parent=1}}})
   assert(type(c.animate)=='function','tree has no synchronized reveal')
   c:animate(stage,{at=1,duration=.5,connector_duration=.7})
   stage:on_frame(function(ctx)
    local edge=c.parts.connectors[1]
    if ctx.frame==60 then assert(edge.root.props.opacity==0,'tree future line visible')
    elseif ctx.frame==126 then assert(edge.parts.shaft.props['trim-end']>0,'tree edge not drawing');near(c.parts.nodes[2].root.props.opacity,0,'tree child appears before line');near(edge.parts.arrow.props.opacity,0,'tree arrow appears before line end')end
   end)
  elseif inputs.case=='menu' then
   local c=C.menu(stage,{selected=1,items={{title='File',children={{title='Export',children={{title='Video'},{title='Still'}}},{title='Close'}}},{title='Edit'}}})
   assert(c.parts.submenus[1],'menu drops nested content')
   c:animate_open(stage,{path={1},at=1,duration=1,easing='linear'})
   c:animate_open(stage,{path={1,1},at=2.5,duration=.5})
   local rapid=C.menu(stage,{items={{title='File',children={{title='Export'}}}}})
   rapid:animate_open(stage,{path={1},at=1,duration=2,easing='linear'})
   rapid:animate_open(stage,{path={},at=2,duration=1,easing='linear'})
   stage:on_frame(function(ctx)
    local submenu=c.parts.submenus[1]
    if ctx.frame==0 then near(submenu.root.props.opacity,0,'submenu visible before open')
    elseif ctx.frame==90 then near(submenu.root.props.opacity,.5,'submenu opening not animated')
    elseif ctx.frame==120 then near(rapid.parts.submenus[1].root.props.opacity,.5,'interrupted menu opening snaps')
    elseif ctx.frame==180 then assert(submenu.parts.submenus[1].root.props.opacity==1,'deeper submenu not opening')end
   end)
  elseif inputs.case=='qr' then
   local plain=C.qr_code(stage,{value='hello',width=290,cell_shape='circle'})
   local expected=M._qr_path('hello',290,4,{cell_shape='circle'})
   near(plain.parts.path.props.data:length(),expected:length(),'QR circle styling is inconsistent across modules')
   local center=C.qr_code(stage,{width=290,center_image='logo.png',center_size=40})
   near(center.parts.center_image.props.width,40,'QR center size ignored')
  end
 end}
