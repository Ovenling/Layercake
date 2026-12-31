local M,C=Layercake --[[@as Layercake.FixtureApi]],Layercake.components.with_theme{success='#00ff00',error='#ff0000',warning='#ffff00',info='#0000ff',accent='#00ffff'}
local function mark(n,name) n:set{name=name};return n end
local function invalid(c,patch) assert(not pcall(function() c:set_state(patch) end)) end
return M.composition{width=640,height=480,fps=60,duration_in_frames=240,setup=function(scene)
  local v=M.state(0);v:set{10,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
  local active=M.state('send');active:set{'work',at=M.seconds(1)}
  local nodes={{id='send',lane='person',column=1,label='Send',kind='start'},{id='work',lane='service',column=2,label='Work',kind='decision'},{id='done',lane='person',column=3,label='Done',kind='end'}}
  local edges={{id='request',from='send',to='work',label='Request',progress=v/10},{id='result',from='work',to='done',at=.5,duration=.5},{id='again',from='work',to='work'}}
  local flow=C.swimlane_diagram(scene,{x=1000,width=600,height=240,lane_header_size=100,node_width=100,node_height=50,lanes={'person','service'},nodes=nodes,edges=edges,active_id=active})
  mark(flow.parts.by_id.send.shape,'flow-send');mark(flow.parts.by_id.work.shape,'flow-work');mark(flow.parts.edges_by_id.request.line,'flow-request');mark(flow.parts.edges_by_id.request.label,'flow-label');mark(flow.parts.edges_by_id.result.line,'flow-result');mark(flow.parts.edges_by_id.again.line,'flow-self')
  invalid(flow,{nodes={{id='send',lane='unknown'}}});invalid(flow,{nodes={{id='new',lane='person'}}});invalid(flow,{lanes={'person'}});invalid(flow,{orientation='vertical'});invalid(flow,{node_width=200})
  local vertical=C.swimlane_diagram(scene,{x=2000,width=240,height=600,orientation='vertical',lane_header_size=80,node_width=60,node_height=100,lanes={'person','service'},nodes=nodes,edges=edges})
  mark(vertical.parts.by_id.send.shape,'vertical-send');mark(vertical.parts.edges_by_id.result.line,'vertical-result')
  local changing=M.state(nodes);changing:set{{nodes[1],nodes[3]},at=M.seconds(1)};changing:set{nodes,at=M.seconds(2)}
  local dynamic=C.swimlane_diagram(scene,{x=2500,width=600,height=240,lane_header_size=100,node_width=100,node_height=50,lanes={'person','service'},nodes=changing,edges=edges})
  mark(dynamic.parts.edges_by_id.result.line,'dynamic-edge')
  local selection=M.state('a2');selection:set{'b',at=M.seconds(1)}
  local tree={{id='a',label='A',children={{id='a1',label='A1',value=v},{id='a2',label='A2',value=10}}},{id='b',label='B',value=10}}
  local sun=C.sunburst_chart(scene,{x=5000,width=240,height=240,radius=100,inner_radius=20,ring_gap=0,angle_gap=0,items=tree,selected_id=selection,show_labels=false})
  mark(sun.parts.by_id.a.shape,'sun-a');mark(sun.parts.by_id.a.label,'sun-dim-label');mark(sun.parts.by_id.a1.shape,'sun-a1');mark(sun.parts.by_id.b.shape,'sun-b');mark(sun.parts.center_title,'sun-title');mark(sun.parts.center_value,'sun-value')
  invalid(sun,{selected_id='missing'});invalid(sun,{items={{id='a',value=1,children={{id='a1',value=2}}}}});invalid(sun,{items={{id='a',children={{id='a1',value=1},{id='a1',value=1}}}}});invalid(sun,{ring_gap=100})
  local full=C.sunburst_chart(scene,{x=5500,width=240,height=240,radius=100,inner_radius=50,angle_gap=0,ring_gap=0,show_center=false,items={{id='one',value=1}}});mark(full.parts.by_id.one.shape,'sun-full');mark(full.parts.center_value,'sun-hidden-center')
  local density,peak=M.math._gaussian_kde({-1,1},-1,1,1,3)
  assert(math.abs(density[2]-.241970724519143)<1e-12 and math.abs(peak-density[2])<1e-12)
  assert(not pcall(function() M.math._gaussian_kde({0/0},0,1,1,64) end))
  local prices={{id='one',label='One',open=10,high=15+v,low=5,close=10+v,volume=10+v},{id='two',label='Two',open=15,high=18,low=6,close=10,volume=20},{id='three',label='Three',open=12,high=20,low=10,close=12,volume=12}}
  local selected=M.state('one');selected:set{'two',at=M.seconds(1)}
  local candles=C.candlestick_chart(scene,{x=7000,width=300,height=240,padding_left=0,padding_right=0,padding_top=0,padding_bottom=0,min=0,max=30,
    visible_count=3,body_width=20,show_volume=true,volume_height=40,volume_gap=10,volume_max=30,show_readout=true,selected_id=selected,items=prices,
    indicators={{id='sma',kind='sma',period=2},{id='ema',kind='ema',period=2},{id='gap',kind='line',values={{id='one',value=11},{id='three',value=13}}}}})
  mark(candles.parts.by_id.one.body,'candle-up');mark(candles.parts.by_id.one.wick,'candle-wick');mark(candles.parts.by_id.one.volume,'candle-volume');mark(candles.parts.by_id.two.body,'candle-down');mark(candles.parts.by_id.three.body,'candle-doji');mark(candles.parts.indicators_by_id.sma.line,'candle-sma');mark(candles.parts.indicators_by_id.ema.line,'candle-ema');mark(candles.parts.indicators_by_id.gap.line,'candle-gap');mark(candles.parts.readout,'candle-readout')
  invalid(candles,{items={{id='one',open=1,high=0,low=2,close=1}}});invalid(candles,{items={{id='one',open=1,high=2,low=0,close=1,volume=-1}}});invalid(candles,{indicators={{id='sma',kind='line',values={1}}}});invalid(candles,{max=0,min=0})
  local time=C.candlestick_chart(scene,{x=8000,width=300,height=200,padding_left=0,padding_right=0,padding_top=0,padding_bottom=0,x_mode='time',body_width=20,min=0,max=20,
    items={{id='a',time=0,open=1,close=2,low=0,high=3},{id='b',time=10,open=1,close=2,low=0,high=3},{id='c',time=30,open=1,close=2,low=0,high=3}}})
  mark(time.parts.by_id.b.body,'time-candle');invalid(time,{items={{id='a',time=1,open=1,close=2,low=0,high=3},{id='b',time=0,open=1,close=2,low=0,high=3}}})
  local scrolling=C.candlestick_chart(scene,{x=8500,width=300,height=200,padding_left=0,padding_right=0,padding_top=0,padding_bottom=0,visible_count=2,scroll_offset=v/10,items=prices})
  mark(scrolling.parts.by_id.one.body,'scrolling-candle')
end}
