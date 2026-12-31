local M,C=Layercake,Layercake.components
return M.composition{width=640,height=400,fps=60,duration_in_frames=240,
  setup=function(scene)
    local value=M.state(0)
    value:set{100,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
    local values=M.state{0,0,0}
    values:set{{-20,40,80},at=M.seconds(0),duration=M.seconds(2),easing='linear'}
    local function mark(node,name) node:set{name=name};return node end
    local instant=M.state(0)
    mark(C.number_display(scene,{x=6000,value=instant}).parts.value,'instant-number')
    instant:set{10,at=M.seconds(0)}
    local prefixed=C.number_display(scene,{x=6500,value=value,style='rolling',prefix='v2: ',suffix=' / 10',max_characters=20})
    mark(prefixed.parts.digits[2].current,'prefix-digit')
    local number=C.number_display(scene,{value=value,prefix='$',decimals=2,min_digits=3})
    mark(number.parts.value,'number')
    local rolling=C.number_display(scene,{x=350,value=value,style='rolling',min_digits=3,max_characters=8})
    mark(rolling.parts.digits[3].current,'rolling-digit');mark(rolling.parts.digits[3].next,'rolling-next')
    local meter=C.target_meter(scene,{y=70,width=200,height=40,value=value,max=100,target=75,show_label=true,
      bands={{from=0,to=50,color='#ff0000'},{from=50,to=100,color='#00ff00'}},thresholds={{at=60,color='#00ff00'}}})
    mark(meter.parts.fill,'meter');mark(meter.parts.target,'target');mark(meter.parts.value,'meter-value')
    local ring=C.progress_ring(scene,{x=220,y=70,value=value,max=100});mark(ring.parts.active,'ring')
    local gauge=C.gauge(scene,{x=300,y=70,value=value,min=-100,max=100});mark(gauge.parts.active,'gauge')
    local proportions=C.proportion_bar(scene,{x=1000,values={
      {id='a',value=value},{id='b',value=100-value}},width=200,height=40,gap=0})
    mark(proportions.parts.segments[1],'proportion-a');mark(proportions.parts.segments[2],'proportion-b')
    local board=C.leaderboard(scene,{x=1400,width=300,row_height=50,max=100,reorder_duration=.4,avatars=true,
      items={{id='a',label='Ada',value=value},{id='b',label='Bo',value=100-value}}})
    mark(board.parts.by_id.a.root,'leader-a');mark(board.parts.by_id.a.rank,'rank-a')
    local timer=C.time_display(scene,{x=1800,mode='countdown',from=2,decimals=1,complete_text='DONE'});mark(timer.parts.value,'timer')
    local clock=C.time_display(scene,{x=1800,y=80,mode='clock',value=M.state(3661)});mark(clock.parts.value,'clock')
    local grid=C.unit_grid(scene,{x=2100,count=10,columns=5,unit_size=20,value=value,max=100});mark(grid.parts.units[1].clip,'unit-first');mark(grid.parts.units[6].clip,'unit-sixth')
    local heat=C.heatmap(scene,{x=2500,values={{value,100-value}},min=0,max=100,show_values=true,colors={'#000000','#ffffff'}})
    mark(heat.parts.cells[1][1],'heat');mark(heat.parts.labels[1][1],'heat-label')
    local bars=C.bar_chart(scene,{x=3000,width=300,height=180,values=values,min=-20,max=100,value_axis='both',show_values=true})
    mark(bars.parts.bars[1],'negative-bar');mark(bars.parts.bars[3],'positive-bar')
    local lines=C.line_chart(scene,{x=3400,width=300,height=180,min=-20,max=100,legend=true,
      series={{id='actual',label='Actual',values=values},{id='target',label='Target',values={20,40,60}}}})
    mark(lines.parts.series[1].path,'line-path')
    local donut=C.donut_chart(scene,{x=3800,legend=true,values={
      {id='a',label='A',value=value},{id='b',label='B',value=100-value}}})
    mark(donut.parts.segments[1],'donut-a');mark(donut.parts.center,'donut-center')
    local comparison=C.comparison_bars(scene,{x=4200,width=200,items={{label='A',value=value/100}}})
    mark(comparison.parts.bars[1],'comparison')
    local bar=C.progress_bar(scene,{x=4500,width=200,progress=value/100});mark(bar.parts.fill,'progress')
    local removed=M.state{{id='a',value=20},{id='b',value=80}}
    removed:set{{{id='b',value=100}},at=M.seconds(1)}
    local removedChart=C.bar_chart(scene,{x=4800,values=removed});mark(removedChart.parts.bars[1],'removed-bar')
    -- Setters can replace a binding, and invalid setters leave it intact.
    number:set_state{value=value}
    assert(not pcall(function() meter:set_state{max=0} end))
    assert(not pcall(function() C.proportion_bar(scene,{values={-1,2}}) end))
    assert(not pcall(function() C.bar_chart(scene,{values={{id='a',value=1},{id='a',value=2}}}) end))
    assert(not pcall(function() C.heatmap(scene,{values={{1}},min=1,max=1}) end))
    assert(not pcall(function() C.time_display(scene,{units={'seconds','minutes'}}) end))
    local nested=scene:sequence{start=1,duration=2}
    nested:setup(function(parent)
      local localValue=M.state.tween{from=0,to=10,duration=M.seconds(1),easing='linear'}
      mark(C.number_display(parent,{x=5200,value=localValue}).parts.value,'nested-number')
    end)
  end}
