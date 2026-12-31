local M,C=Layercake,Layercake.components.with_theme{info='#8FB7FF',warning='#FFD17D'}
local function mark(n,name) n:set{name=name};return n end
return M.composition{width=640,height=480,fps=60,duration_in_frames=240,setup=function(scene)
  local cues={{start=.5,finish=2,text='Hello <世界>!',speaker='Ada',words={
    {start=.5,finish=1,text='Hello '},{start=1.2,finish=1.8,text='<世界>!'}}},
    {start=1.5,duration=1,text='A & B',speaker='Lin'}}
  local cap=C.caption_track(scene,{x=1000,width=400,height=144,cues=cues,highlight_color='#ff0000',active_word_scale=1.25})
  mark(cap.parts.text,'caption-text');mark(cap.parts.speaker,'caption-speaker');mark(cap.parts.background,'caption-background')
  local rising=C.caption_track(scene,{x=8000,width=400,height=160,word_animation='rise',cues={{start=0,finish=4,text='Stay up',words={
    {start=.5,finish=1,text='Stay '},{start=1.5,finish=2,text='up'}}}}})
  mark(rising.parts.text,'caption-rising')
  assert(not pcall(function() rising:set_state{word_animation='bounce'} end))
  assert(not pcall(function() rising:set_state{unspoken_opacity=2} end))
  scene:sequence{start=1,duration=3,setup=function(seq)
    local risingLocal=C.caption_track(seq,{x=8500,word_animation='rise',cues={{start=0,finish=2,text='Local',words={
      {start=.5,finish=1,text='Local'}}}}})
    mark(risingLocal.parts.text,'caption-rising-local')
  end}
  assert(not pcall(function() cap:set_state{cues={{start=0,finish=2,text='x',words={{start=0,finish=3,text='x'}}}}} end))
  assert(not pcall(function() cap:set_state{cues={{start=0,finish=2,text='x',words={{start=0,finish=1,text='different'}}}}} end))
  assert(not pcall(function() cap:set_state{padding_x=300} end))
  local imported=M.captions.parse_srt('1\n00:00:00,000 --> 00:00:02,000\nImported\n')
  local replace=C.caption_track(scene,{x=1500,cues={}})
  replace:set_state{cues=imported,time=1,show_speaker=false,color='#123456',highlight_words=false}
  mark(replace.parts.text,'caption-imported')
  assert(not pcall(function() replace:set_state{font_size=0} end))
  local manual=M.state(0);manual:set{1,at=M.seconds(1)}
  local clock=C.caption_track(scene,{x=2000,time=manual,time_offset=.5,cues={{start=.5,finish=1,text='Manual'}}})
  mark(clock.parts.text,'caption-manual')
  local liveCues=M.state{{start=0,finish=4,text='Before',speaker='Ada'}}
  liveCues:set{{{start=0,finish=4,text='After ✓',speaker='Lin'}},at=M.seconds(1)}
  local live=C.caption_track(scene,{x=2200,cues=liveCues,highlight_words=false})
  mark(live.parts.text,'caption-live');mark(live.parts.speaker,'caption-live-speaker')
  scene:sequence{start=1,duration=3,setup=function(seq)
    local scoped=C.caption_track(seq,{x=2500,cues={{start=.5,finish=1.5,text='Local clock'}}})
    mark(scoped.parts.text,'caption-scoped')
  end}
  local messages={{id='request',from='client',to='service',text='Request',at=.5,duration=.5},
    {id='read',from='service',to='db',text='Read',at=1,duration=.5},
    {id='self',from='db',to='db',text='Lookup',row=3,at=1.5,duration=.25},
    {id='result',from='db',to='service',text='Rows',kind='return',at=2,duration=.5},
    {id='response',from='service',to='client',text='Response',kind='async',at=2.5,duration=.5}}
  local opts={x=3000,width=600,height=480,participants={'client',{id='service',label='Service',subtitle='API'},'db'},messages=messages,
    activations={{id='api',participant='service',from='request',to='response'},
      {id='database',participant='db',from='read',to='result'},
      {id='nested',participant='db',from='self',to='self',depth=1}},
    loops={{id='retry',from='read',to='result',participants={'service','db'},label='loop / a deliberately long retry condition',at=.8}},
    notes={{id='note',participants={'client'},row=2.5,height=32,text='Cached',at=1.2}}}
  local diagram=C.sequence_diagram(scene,opts)
  for _,id in ipairs{'request','read','self','result','response'} do
    local p=diagram.parts.by_id[id];mark(p.line,id..'-line');mark(p.arrow,id..'-head');mark(p.label,id..'-label')
  end
  mark(diagram.parts.activations_by_id.api,'activation');mark(diagram.parts.activations_by_id.nested,'nested-activation')
  mark(diagram.parts.loops_by_id.retry.frame,'loop-frame');mark(diagram.parts.loops_by_id.retry.label,'loop-label')
  mark(diagram.parts.notes_by_id.note.text,'note-text');mark(diagram.parts.content,'diagram-body')
  mark(diagram.parts.participants_by_id.service.label,'participant-label')
  for _,patch in ipairs{
    {messages={{id='new',from='client',to='service'}}},
    {messages={{id='request',from='unknown',to='service'}}},
    {messages={{id='request',from='client',to='service',kind='invalid'}}},
    {participants={'client','service'}},
    {row_height=-1},
    {activations={{id='api',participant='service',from='response',to='request'}}},
    {notes={{id='note',width=10}}},
    {animate=false,notes={{id='note',at=-1}}},
    {animate=false,loops={{id='retry',from='read',to='result',at=-1}}},
    {loops={{id='retry',from='missing',to='response'}}},
  } do assert(not pcall(function() diagram:set_state(patch) end)) end
  local staticOpts={};for k,v in pairs(opts) do staticOpts[k]=v end
  staticOpts.x=4000;staticOpts.animate=false;staticOpts.selected_id='request';staticOpts.numbered=true
  local static=C.sequence_diagram(scene,staticOpts)
  mark(static.parts.by_id.request.line,'static-line');mark(static.parts.by_id.request.label,'static-label');mark(static.parts.activations_by_id.api,'static-activation')
  local items=M.state(messages);items:set{{messages[1],messages[3],messages[5]},at=M.seconds(1)};items:set{messages,at=M.seconds(2)}
  local dynamic=C.sequence_diagram(scene,{x=5000,width=600,height=480,participants=opts.participants,messages=items,
    loops=opts.loops,animate=false,scroll_offset=.5})
  mark(dynamic.parts.by_id.read.line,'dynamic-line');mark(dynamic.parts.loops[1].frame,'dynamic-loop')
  local scoped
  scene:sequence{start=1,duration=3,setup=function(seq)
    scoped=C.sequence_diagram(seq,{x=6000,messages={{id='one',from='client',to='service',at=.5,duration=.5}}})
    mark(scoped.parts.by_id.one.line,'scoped-line')
  end}
  assert(not pcall(function() C.caption_track(scene,{x=7000,cues={{start=1,finish=2,text='A'},{start=0,finish=1,text='B'}}}) end))
  assert(not pcall(function() C.sequence_diagram(scene,{x=7000,participants={}}) end))
  assert(not pcall(function() C.sequence_diagram(scene,{x=7000,participants={'same','same'}}) end))
  assert(not pcall(function() C.sequence_diagram(scene,{x=7000,messages={[2]={from='client',to='service'}}}) end))
end}
