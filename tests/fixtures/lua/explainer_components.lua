local M=Layercake
local C=M.components.with_theme{accent='#00ff00',warning='#ffff00',error='#ff0000',info='#0000ff'}
local function mark(n,name) n:set{name=name};return n end
local function invalid(c,p) assert(not pcall(function() c:set_state(p) end)) end
return M.composition{width=640,height=400,fps=60,duration_in_frames=240,setup=function(scene)
  local v=M.state(0);v:set{1,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
  local cal=C.calendar_heatmap(scene,{x=4000,width=300,height=260,start_date='2024-02-27',end_date='2024-03-02',cell_size=20,gap=4,max=10,
    items={{date='2024-02-29',value=v*10},{date='2024-03-01',value=0}},selected_date='2024-02-29',colors={'#000000','#00ff00'}})
  assert(#cal.parts.days==5);mark(cal.parts.by_date['2024-02-29'],'calendar-leap');mark(cal.parts.by_date['2024-03-02'],'calendar-missing');mark(cal.parts.selection,'calendar-selection');mark(cal.parts.months[1],'calendar-short-month')
  invalid(cal,{items={{date='2024-02-30',value=1}}});invalid(cal,{items={{date='2024-02-29',value=1},{date='2024-02-29',value=2}}});invalid(cal,{selected_date='2025-01-01'});invalid(cal,{start_date='2024-02-28'})
  local century=C.calendar_heatmap(scene,{x=4500,height=260,start_date='1900-02-28',end_date='1900-03-01'});assert(#century.parts.days==2)
  assert(not pcall(C.calendar_heatmap,scene,{start_date='1900-02-29'}))
  local leapCentury=C.calendar_heatmap(scene,{x=5000,height=260,start_date='2000-02-28',end_date='2000-03-01',week_start='sunday'});assert(#leapCentury.parts.days==3);mark(leapCentury.parts.by_date['2000-02-28'],'calendar-sunday')
  local chord=C.chord(scene,{x=5500,width=240,height=240,radius=80,ring_width=10,angle_gap=0,items={'a','b'},links={{id='ab',from='a',to='b',value=v*10},{id='self',from='a',to='a',value=5}},selected_id='b'})
  mark(chord.parts.by_id.a.shape,'chord-a');mark(chord.parts.by_id.b.shape,'chord-b');mark(chord.parts.links_by_id.ab,'chord-ab');mark(chord.parts.links_by_id.self,'chord-self')
  mark(chord.parts.by_id.a.label,'chord-label-a');mark(chord.parts.by_id.b.label,'chord-label-b')
  invalid(chord,{links={{id='ab',from='a',to='missing',value=2}}});invalid(chord,{links={{id='ab',from='a',to='b',value=-1}}});invalid(chord,{angle_gap=200})
  local symbol=M.state('x');symbol:set{'3',at=M.seconds(1)}
  local family=M.state('DejaVu Sans');family:set{'DejaVu Sans Mono',at=M.seconds(1)}
  local cancellation=M.state('#ff0000');cancellation:set{'#0000ff',at=M.seconds(1)}
  local cancel=M.state{'x'};cancel:set{{},at=M.seconds(2)}
  local derivation=C.math_derivation(scene,{x=6500,width=400,height=200,padding=10,row_height=80,show_numbers=false,note_width=100,active_id='two',font_family=family,cancellation_color=cancellation,steps={
    {id='one',terms={{id='x',text='x'},' + 1 = 4'},substitutions={x=symbol},highlight={'x'},cancel=cancel,cancel_at=0,cancel_duration=2,note='Subtract one'},
    {id='two',terms={'x = ',{id='fraction',type='fraction',numerator='6',denominator='2'}},at=1,duration=.5,note='Divide'}}})
  mark(derivation.parts.by_id.one.formula.parts.by_id.x.text,'math-symbol');mark(derivation.parts.by_id.one.formula.parts.by_id.x.cancellation,'math-cancel');mark(derivation.parts.by_id.two.root,'math-step');mark(derivation.parts.by_id.two.background,'math-active');mark(derivation.parts.by_id.two.formula.parts.by_id.fraction.rule,'math-fraction')
  invalid(derivation,{steps={{id='one',terms={{id='x',type='root',value='x'}}}}});invalid(derivation,{steps={{id='one',terms={{id='x',text='x'},' + 1 = 4'},cancel={'unknown'}}}});invalid(derivation,{row_height=90})
  local staticMath=C.math_derivation(scene,{x=9000,width=400,height=120,animate=false,steps={{terms={{id='x',text='x'}},at=999,cancel={'x'},cancel_at=1000}}})
  mark(staticMath.parts.steps[1].root,'static-equation');mark(staticMath.parts.steps[1].formula.parts.by_id.x.cancellation,'static-cancellation')
end}
