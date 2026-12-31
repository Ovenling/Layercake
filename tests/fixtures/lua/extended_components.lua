local M,C=Layercake,Layercake.components
return M.composition{width=640,height=480,fps=60,duration_in_frames=240,setup=function(scene)
  local v=M.state(0);v:set{100,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
  local function mark(n,id) n:set{name=id};return n end
  local waterfall=C.waterfall_chart(scene,{width=300,height=200,max=120,items={
    {id='opening',kind='total',value=20},{id='profit',value=v},{id='loss',value=-10},{id='total',kind='subtotal'}}})
  mark(waterfall.parts.bars[2],'waterfall-profit');mark(waterfall.parts.values[2],'waterfall-value');mark(waterfall.parts.connectors[3],'waterfall-connector')
  local funnel=C.funnel_chart(scene,{x=1000,items={{id='first',value=100},{id='second',value=v}},width=300,height=200})
  mark(funnel.parts.stages[2],'funnel-stage');mark(funnel.parts.values[2],'funnel-value')
  local scatter=C.scatter_plot(scene,{x=1500,width=300,height=200,trail_duration=.5,bubble=true,points={{id='a',x=v,y=100-v,value=v,label='A'}}})
  mark(scatter.parts.points[1],'scatter-point');mark(scatter.parts.trails[1],'scatter-trail')
  local samples=M.state{10,20,30,40};samples:set{{60,70,80,90},at=M.seconds(0),duration=M.seconds(2),easing='linear'}
  local hist=C.histogram(scene,{x=2000,width=300,height=200,samples=samples,bins={0,25,50,75,100},max_count=4})
  mark(hist.parts.bars[2],'histogram-bin');mark(hist.parts.values[4],'histogram-value')
  local density=C.histogram(scene,{x=2400,samples={0,5,10},bins={0,5,10},density=true})
  mark(density.parts.values[2],'density-value')
  local cards={};for i=1,3 do cards[i]={id=tostring(i),caption='Card '..i,content=function(n) n:rectangle{width=80,height=60,fill='#ff0000'} end} end
  local carousel=C.media_carousel(scene,{x=2800,items=cards,width=400,height=200,card_width=160,card_height=140,index=1+v/50})
  mark(carousel.parts.items[2].root,'carousel-card')
  local audio=C.audio_visualizer(scene,{x=3300,width=300,height=100,count=3,show_labels=false,values={v/100,.5,1-v/100}})
  mark(audio.parts.bars[1],'audio-bar')
  local envelope=C.audio_visualizer(scene,{x=3600,mode='waveform',count=8,analysis={duration=2,frames={{time=0,rms=0},{time=1,rms=1},{time=2,rms=0}}}})
  mark(envelope.parts.wave,'audio-wave')
  local longFrames={};for i=0,2879 do longFrames[i+1]={time=i/60,rms=.2,peak=.4,low=.3,mid=.5,high=.1} end
  C.audio_visualizer(scene,{x=3800,mode='waveform',count=160,smoothing=.06,analysis={duration=48,frames=longFrames}})
  local filtered=C.audio_visualizer(scene,{x=3900,width=300,height=100,count=2,show_labels=false,min_frequency=100,max_frequency=2000,values={{frequency=50,value=1},{frequency=1000,value=.5}}})
  mark(filtered.parts.bars[1],'filtered-low');mark(filtered.parts.bars[2],'filtered-mid')
  local measure=C.measurement_overlay(scene,{x=4000,from={10,10},to={10+v,10},units='px'})
  mark(measure.parts.value,'measurement-value');mark(measure.parts.arrows[1],'measurement-arrow');mark(measure.parts.shaft,'measurement-shaft')
  local angle=C.measurement_overlay(scene,{x=4400,kind='angle',vertex={100,100},from={200,100},to={100,200}})
  mark(angle.parts.value,'angle-value')
  local ruler=C.measurement_overlay(scene,{x=4800,kind='ruler',from={0,0},to={100,0},tick_count=11,major_every=5,max=10})
  mark(ruler.parts.labels[6],'ruler-value')
  local formula=C.formula_block(scene,{x=5200,terms={'v =',{type='fraction',numerator={{id='distance',text='d'}},denominator='t'},
    {type='script',base='x',sup='2',sub='i'},{type='root',value='y'}},substitutions={distance=v},highlight='distance'})
  mark(formula.parts.by_id.distance.text,'formula-value');mark(formula.parts.by_id.distance.highlight,'formula-highlight')
  local rows={{id='a',cells={'Ada',v}},{id='b',cells={'Bo',100-v}}}
  local table=C.data_table(scene,{x=6000,width=300,row_height=40,columns={{title='Name'},{title='Score',key='score'}},rows=rows,
    sort={column=2,descending=true},reorder_duration=.4,highlight_duration=.6})
  mark(table.parts.by_id.a.root,'table-a');mark(table.parts.by_id.a.cells[2],'table-value');mark(table.parts.by_id.a.highlights[2],'table-highlight')
  local sorting=M.state{column=1,descending=false};sorting:set{{column=1,descending=true},at=M.seconds(1)}
  local sorted=C.data_table(scene,{x=6400,row_height=40,columns={{title='Name'}},rows={{id='a',cells={'Ada'}},{id='b',cells={'Bo'}}},sort=sorting,reorder_duration=.4})
  mark(sorted.parts.by_id.a.root,'table-sort-a')
  assert(not pcall(C.data_table,scene,{columns={'Name'}}))
  assert(not pcall(C.data_table,scene,{columns={{title='Name'}},rows={{'Ada'}}}))
  assert(not pcall(C.data_table,scene,{columns={{title='Name'}},selected=1}))
  local keyed=C.data_table(scene,{x=6800,columns={{key='name',title='Name'}},rows={{id='ada',name='Ada'}},selected_id='ada'})
  mark(keyed.parts.rows[1][1],'keyed-cell')
  local scalar=C.data_table(scene,{x=7000,columns={{key='enabled',title='Enabled'}},rows={{enabled=false}}})
  mark(scalar.parts.rows[1][1],'boolean-cell')
  local empty=C.data_table(scene,{x=7000,columns={{title='Hidden'}},rows={{cells={'Hidden'}}},visible_rows=0})
  local changed=M.state('Before');changed:set{'After',at=M.seconds(1)}
  local change=C.data_table(scene,{x=7100,columns={{title='Value'}},rows={{id='r',cells={changed}}},highlight_duration=.5})
  mark(change.parts.by_id.r.highlights[1],'instant-highlight')
  assert(not pcall(function() C.waterfall_chart(scene,{items={{value=0/0}}}) end))
  assert(not pcall(function() C.funnel_chart(scene,{values={-1}}) end))
  assert(not pcall(function() C.histogram(scene,{bins={0,0,1}}) end))
  assert(not pcall(function() C.scatter_plot(scene,{points={{id='a'},{id='a'}}}) end))
  assert(not pcall(function() formula:set_state{substitutions={unknown=1}} end))
  assert(not pcall(function() table:set_state{rows={{id='new',cells={'New',1}}}} end))
end}
