local M=Layercake
local C=M.components.with_theme{foreground='#ffffff',warning='#ffff00'}
return M.composition{width=640,height=400,fps=60,duration_in_frames=180,setup=function(scene)
  local function mark(node,name) node:set{['layer-id']=name} end
  local equation=[[\id{x}{x}+\id{y}{y}+\id{z}{z}]]
  local function formula(name,options)
    options.x=800;options.latex=equation
    local c=C.formula_block(scene,options)
    for id,p in pairs(c.parts.by_id) do mark(p.highlight,name..'-'..id) end
    for i,p in ipairs(c.parts.paths) do mark(p,name..'-math-'..i) end
    return c
  end
  formula('list',{highlight={'x','y'},highlight_style='#ff0000'})
  formula('map',{highlight={x='#ff0000',y='#00ff00',z={}},highlight_style='#0000ff'})
  formula('mixed',{highlight={'x',x='#ff0000',y={}},highlight_style='#0000ff'})
  local shared=M.state{background_color='#000000',text_color='#ffffff',opacity=.5,padding_x=6,padding_y=4,radius=8,border_color='#ffd07a',border_width=2}
  shared:set{{background_color='#0000ff',text_color='#00ff00',opacity=.75,padding_x=7,padding_y=5,radius=9,border_color=false,border_width=3},at=M.seconds(1)}
  local selected=M.state{x={text_color='#ff0000',background_color='#ffffff',opacity=1,radius=0,padding_x=10},y={}}
  selected:set{{x={text_color=false,background_color='#ff0000'},y={}},at=M.seconds(1)}
  local styled=formula('styled',{highlight=selected,highlight_style=shared})
  for _,patch in ipairs{
    {highlight_style=true},{highlight_style={unknown=1}},{highlight_style={opacity=1.1}},
    {highlight_style={padding_x=-1}},{highlight_style={padding_y=1e308}},{highlight_style={radius=0/0}},{highlight_style={background_color='#oops'}},
    {highlight={x=true}},{highlight={x=false}},{highlight_color='#ffffff'},
    {highlight={unknown='#ff0000'}},{highlight={x=1}},{highlight={x={text_color=1}}},
    {highlight={x={border_width=-1}}},{highlight={x={border_color='invalid-color'}}},
  } do assert(not pcall(styled.set_state,styled,patch),'invalid highlight patch accepted') end
  local omit=M.state(equation);omit:set{[[\id{y}{y}+\id{z}{z}]],at=M.seconds(1)}
  local omitted=C.formula_block(scene,{x=800,latex=omit,highlight={x={text_color='#ff0000'}}})
  mark(omitted.parts.by_id.x.highlight,'omitted-x')
  local legacy=C.formula_block(scene,{x=800,terms={{id='outer',type='fraction',numerator={{id='inner',text='x',color='#ff0000'}},denominator={{id='bottom',text='y'}}}},
    highlight={outer={text_color='#00ff00',background_color='#0000ff'},inner='#ff0000'},highlight_style={background_color='#ffffff',opacity=.8,radius=2}})
  mark(legacy.parts.by_id.inner.text,'descriptor-inner');mark(legacy.parts.by_id.bottom.text,'descriptor-bottom');mark(legacy.parts.by_id.outer.rule,'descriptor-rule');mark(legacy.parts.by_id.inner.highlight,'descriptor-highlight')
  local derivation=C.math_derivation(scene,{x=800,width=600,height=250,font_size=30,row_height=100,note_width=0,highlight_style=shared,steps={
    {id='latex',latex=equation,highlight={x='#ff0000',y={}},highlight_style={background_color='#ffd07a',padding_x=12}},
    {id='descriptor',terms={{id='x',text='x'}},highlight={x={background_color='#00ff00'}},highlight_style={radius=1}},
    {id='string',terms={{id='x',text='x'}},highlight={x={}},highlight_style='#0000ff'},
  }})
  mark(derivation.parts.by_id.latex.formula.parts.by_id.x.highlight,'step-x');mark(derivation.parts.by_id.latex.formula.parts.by_id.y.highlight,'step-y')
  mark(derivation.parts.by_id.descriptor.formula.parts.by_id.x.highlight,'legacy-step-x');mark(derivation.parts.by_id.descriptor.formula.parts.by_id.x.text,'legacy-step-text')
  mark(derivation.parts.by_id.string.formula.parts.by_id.x.text,'string-step-text')
  for i,p in ipairs(derivation.parts.by_id.latex.formula.parts.paths) do mark(p,'step-math-'..i) end
  for _,patch in ipairs{{highlight_style={opacity=-1}},{highlight_style=false},{highlight_style={text_color='bad-color'}}} do assert(not pcall(derivation.set_state,derivation,patch)) end
  local function colors(source,overrides)
    local g=M.text.latex(source,{textcolors=overrides});local seen={};for _,p in ipairs(g.paths) do seen[p.color or 'default']=true end;return seen
  end
  local nested=[[\id{outer}{\textcolor{#ff0000}{a}+\id{inner}{b}}]]
  local p=colors(nested,{outer='#0000ff',inner='#00ff00'})
  assert(p['#ff0000ff'] and p['#ff00ff00'] and not p['#ffff0000'],'nearest tag text_color failed')
  local reset=colors(nested,{outer='#0000ff',inner=false})
  assert(reset['#ff0000ff'] and reset.default,'text_color=false did not restore authored paint')
  local box=colors([[\id{box}{\colorbox{red}{\(x\)}}]],{box='#0000ff'})
  assert(box['#ffff0000'] and box['#ff0000ff'],'text_color changed a LaTeX background')
  for _,overrides in ipairs{{unknown='#ff0000'},{outer=true},{outer='#bad-color'}} do assert(not pcall(M.text.latex,nested,{textcolors=overrides})) end
end}
