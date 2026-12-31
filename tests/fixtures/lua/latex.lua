local M=Layercake
local C=M.components.with_theme{foreground='#ffffff',background='#000000',warning='#ffff00',error='#ff0000'}
return M.composition{width=640,height=400,fps=60,duration_in_frames=180,setup=function(scene)
  local function mark(node,name) node:set{['layer-id']=name} end
  local a=M.text.latex([[y=\frac{x}{2}=\frac{6}{2}=3]],{font_size=40})
  assert(a.width>200 and a.height>60 and #a.paths==2 and type(a.paths[1].path)=='userdata')
  local b=M.text.latex([[y=\frac{x}{2}=\frac{6}{2}=3]],{font_size=20})
  assert(math.abs(a.width-2*b.width)<.001 and math.abs(a.height-2*b.height)<.001)
  local display=M.text.latex([[\sum_{i=1}^n i]],{display=true})
  local inline=M.text.latex([[\sum_{i=1}^n i]],{display=false})
  assert(display.height>inline.height)
  local tagged=M.text.latex([[y=\frac{\id{value}{2}}{2}]])
  assert(tagged.by_id.value.width>0 and tagged.by_id.value.height>0,'fraction tags lost their centered glyph bounds')
  for _,source in ipairs{[[\badcommand{x}]],[[\frac{1}{]],[[\id{x}{a}+\id{x}{b}]],[[\id{bad space}{x}]],[[\input{/etc/passwd}]]} do
    assert(not pcall(M.text.latex,source),'invalid LaTeX was accepted: '..source)
  end
  assert(not pcall(M.text.latex,string.rep('x',16385)))
  assert(not pcall(M.text.latex,'x',{font_size=0}))
  assert(not pcall(M.text.latex,'x',{display='yes'}))
  assert(not pcall(M.text.latex,string.char(255)))
  M.text.latex([[\newcommand{\testmacro}{x}\testmacro]])
  assert(not pcall(M.text.latex,[[\testmacro]]),'macros leaked between expressions')
  assert(M.text.latex([[\sqrt{x}]]).height>0,'failed parsing poisoned the engine')
  local legacy=C.formula_block(scene,{terms={'x'}})
  assert(not pcall(legacy.set_state,legacy,{latex='x'}),'descriptor input mode changed silently')
  legacy.root:set{opacity=0}
  local source=M.state([[\id{x}{x}+3=9]])
  source:set{[[\id{x}{6}+3=9]],at=M.seconds(1)}
  local cancel=M.state(0);cancel:set{1,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
  local block=C.formula_block(scene,{x=20,y=20,width=300,height=90,latex=source,font_size=40,fit=true,highlight='x',cancel='x',cancel_progress=cancel})
  mark(block.parts.paths[1],'formula-path');mark(block.parts.content,'formula-fit');mark(block.parts.by_id.x.highlight,'formula-highlight');mark(block.parts.by_id.x.cancellation,'formula-cancel')
  for _,patch in ipairs{{latex=[[\frac{x}{]]},{latex=[[\id{undeclared}{x}]]},{highlight='unknown'},{terms={'x'}},{substitutions={x='3'}}} do assert(not pcall(block.set_state,block,patch)) end
  local derivation=C.math_derivation(scene,{x=20,y=130,width=600,height=250,font_size=32,row_height=100,note_width=100,steps={
    {id='a',latex=[[\id{left}{\sum_{i=1}^{n}i}=\frac{n(n+1)}{2}]],display=false,highlight='left',cancel='left',cancel_at=0,cancel_duration=2,note='Sum'},
    {id='b',terms={'x = ',{type='fraction',numerator='6',denominator='2'}},at=1,duration=.5,note='Legacy'},
  }})
  mark(derivation.parts.by_id.a.formula.parts.paths[1],'derivation-path');mark(derivation.parts.by_id.a.formula.parts.by_id.left.cancellation,'derivation-cancel');mark(derivation.parts.by_id.b.root,'legacy-step')
  local old=derivation.parts.by_id.a.formula.parts.content
  mark(old,'inline-derivation')
  for _,steps in ipairs{
    {{id='a',latex=[[\badcommand]]},{id='b',terms={'x = ',{type='fraction',numerator='6',denominator='2'}}}},
    {{id='a',terms={'x'}},{id='b',terms={'x = ',{type='fraction',numerator='6',denominator='2'}}}},
    {{id='a',latex=[[\id{new}{x}]]},{id='b',terms={'x = ',{type='fraction',numerator='6',denominator='2'}}}},
  } do assert(not pcall(derivation.set_state,derivation,{steps=steps})) end
end}
