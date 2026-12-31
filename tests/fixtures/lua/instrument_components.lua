local M,C=Layercake,Layercake.components
return M.composition{width=900,height=500,fps=30,duration_in_frames=180,setup=function(scene)
 local p=M.state.tween{from=0,to=1,duration=M.seconds(2),easing='linear'}
 local function mark(n,name) n:set{name=name} end
 local clock=C.analog_clock(scene,{width=200,height=200,seconds=p*3661});mark(clock.parts.second,'clock-second');mark(clock.parts.hour,'clock-hour')
 clock:set_state{show_seconds=false};assert(clock.parts.second:_property_value('opacity')==0,'second hand must be disableable')
 clock:set_state{show_seconds=true};assert(clock.parts.second:_property_value('opacity')==1,'second hand must be restorable')
 assert(not pcall(function() clock:set_state{seconds=0/0} end))
 local temp=C.thermometer(scene,{x=230,width=140,height=220,min=-20,max=50,value=-20+p*70});mark(temp.parts.fill,'thermo-fill');mark(temp.parts.value,'thermo-value')
 assert(not pcall(function() temp:set_state{min=50} end))
 local charge=M.state(false);charge:set{true,at=M.seconds(1)}
 local battery=C.battery_indicator(scene,{x=420,width=260,height=110,charge=p,segments=5,charging=charge});mark(battery.parts.segments[1],'battery-first');mark(battery.parts.charging,'battery-charging')
 assert(battery.parts.charging.type=='Path','battery charging indicator must use a scalable vector shape')
 assert(not pcall(function() battery:set_state{charge=2} end))
 assert(not pcall(function() battery:set_state{segments=8} end))
 local narrow=C.battery_indicator(scene,{x=1000,width=120,charge=1,charging=true})
 assert((narrow.parts.value --[[@as Layercake.FixtureNode]]):_property_value('width')<narrow.parts.charging.props.x,'battery readout must reserve space for its charging symbol')
 local compass=C.compass(scene,{x=690,width=200,height=200,heading=p*180});mark(compass.parts.needle,'compass-needle');mark(compass.parts.value,'compass-value')
 local value=M.state('-12.3');value:set{'45.67',at=M.seconds(1)}
 local display=C.segmented_display(scene,{x=200,y=290,width=500,height=150,value=value,digits=5});mark(display.parts.digits[2].segments[2],'display-segment');mark(display.parts.digits[3].decimal,'display-decimal')
 assert(not pcall(function() display:set_state{value='ABC'} end))
 assert(not pcall(function() display:set_state{value='123456'} end))
end}
