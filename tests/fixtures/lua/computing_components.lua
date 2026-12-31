local M,C=Layercake,Layercake.components
return M.composition{width=640,height=360,fps=30,duration_in_frames=90,setup=function(scene)
 local p=M.state.tween{from=0,to=1,duration=M.seconds(2),easing='linear'}
 local function mark(n,s) n:set{name=s} end
 local flame=C.flame_graph(scene,{width=560,height=150,min=0,max=100,spans={{id='root',label='Frame',start=0,duration=100,children={{id='layout',label='Layout',start=0,duration=20+p*30},{id='paint',label='Paint',start=20+p*30,duration=80-p*30}}}},selected_id='paint'})
 mark(flame.parts.by_id.paint.body,'flame-paint');flame:set_state{selected_id='layout'}
 assert(not pcall(function() flame:set_state{selected_id='missing'} end))
 local flameWidth=flame.parts.by_id.paint.body:_property_value('width')
 assert(not pcall(function() flame:set_state{min=-1e308,max=1e308} end),'flame domain span must remain finite')
 assert(flame.parts.by_id.paint.body:_property_value('width')==flameWidth,'invalid domain patch must retain previous flame state')
 assert(not pcall(function() flame:set_state{max=1e308,spans={{id='root',start=0,duration=1e308,children={{id='layout',start=0,duration=35},{id='paint',start=1e308,duration=1e308}}}}} end),'overflowing span end must fail')
 assert(flame.parts.by_id.paint.body:_property_value('width')==flameWidth,'overflowing span end must preserve previous flame state')
 assert(not pcall(function() C.flame_graph(scene,{spans={{id='a',start=0,duration=10,children={{id='b',start=9,duration=5}}}}}) end))
end}
