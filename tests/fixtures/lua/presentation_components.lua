local M,C=Layercake,Layercake.components
return M.composition{width=640,height=360,fps=30,duration_in_frames=90,setup=function(scene)
 local v=M.state.tween{from=10,to=90,duration=M.seconds(2),easing='linear'}
 local function mark(n,s) n:set{name=s} end
 local card=C.metric_card(scene,{width=280,height=150,title='Revenue',value=v,delta=12,trend={2,5,3,8}})
 mark(card.parts.value,'metric-value');mark(card.parts.trend,'metric-trend')
 assert(not pcall(function() C.metric_card(scene,{height=120,delta=24,trend={2,5,3,8}}) end),'a metric card must reserve space below its delta for the trend')
 local compact=C.metric_card(scene,{x=700,height=144,trend={2,5,3,8}})
 for y in (compact.parts.trend --[[@as Layercake.FixtureNode]]):_property_value('data'):gmatch('[ML] %S+ (%S+)') do
  assert(tonumber(y)>compact.parts.delta.props.y+compact.parts.delta.props.height,'compact trend overlaps the delta row')
 end
 local suffix=C.metric_card(scene,{x=700,width=200,value=42,decimals=0,suffix=' kg'})
 assert(suffix.parts.value.props.text=='42 kg','metric suffix must appear exactly once')
 suffix:set_state{value=43,suffix=' m'}
 assert((suffix.parts.value --[[@as Layercake.FixtureNode]]):_property_value('text')=='43 m','patched metric suffix must appear exactly once')
 local poll=C.poll_results(scene,{x=1800,width=400,height=180,options={{id='a',label='A',votes=v},{id='b',label='B',votes=100-v}},selected='a'})
 mark(poll.parts.by_id.a.bar,'poll-a');mark(poll.parts.by_id.a.value,'poll-a-value')
 assert(not pcall(function() poll:set_state{options={{id='a',votes=-1},{id='b',votes=1}}} end))
 local fractionalPoll=C.poll_results(scene,{x=2000,options={{id='a',votes=12.345678},{id='b',votes=87.654322}}})
 assert(fractionalPoll.parts.by_id.a.value:_property_value('text')=='12.35 · 12.35%','poll readouts must round to at most two decimal places')
 local largePoll=C.poll_results(scene,{x=2200,options={{id='a',votes=1e308},{id='b',votes=1e308}}})
 assert(largePoll.parts.by_id.a.value.props.text:match(' · 50%%$') and largePoll.parts.by_id.b.value.props.text:match(' · 50%%$'),'large finite votes must normalize to 50/50')
 assert(#largePoll.parts.by_id.a.value:_property_value('text')<24,'large vote totals must retain a compact readout')
 assert(math.abs(largePoll.parts.by_id.a.bar.props.width-228)<.001,'large finite votes must retain proportional bars')
 local score=C.scoreboard(scene,{x=2400,width=400,height=180,teams={{id='home',label='HOME',score=M.state.derived(function() return math.floor(v:get()) end)},{id='away',label='AWAY',score=7}},clock=v,period='SECOND HALF'})
 mark(score.parts.teams[1].score,'score-home');mark(score.parts.clock,'score-clock')
 assert(not pcall(function() score:set_state{teams={{id='home',score=-1},{id='away',score=7}}} end))
 local trendPath=(card.parts.trend --[[@as Layercake.FixtureNode]]):_property_value('data')
 assert(not pcall(function() card:set_state{trend={1e308,-1e308}} end),'overflowing trend spans must fail')
 assert((card.parts.trend --[[@as Layercake.FixtureNode]]):_property_value('data')==trendPath,'invalid trend span patch must retain previous trend state')
 assert(not pcall(function() card:set_state{value=0/0} end))
 assert(not pcall(function() card:set_state{trend={[2]=3}} end))
 assert(not pcall(function() C.poll_results(scene,{options={{id='a',votes=1},{id='a',votes=2}}}) end))
end}
