local M = Layercake
local components = {}

-- Comparisons
do
  local function motion()
    local p=M.state(0)
    p:set{1,at=M.seconds(.35),duration=M.seconds(2.25),easing='in_out_cubic'}
    p:set{0,at=M.seconds(3.4),duration=M.seconds(1.2),easing='in_out_cubic'}
    return p
  end

  function components.lollipop_chart(w, h)
    local p=motion();return {width=w,height=h,min=-50,max=100,suffix='%',items={
      {id='search',label='Search',value=24+p*56,color='#83dfbf'},
      {id='direct',label='Direct',value=60-p*35,color='#82b9ff'},
      {id='social',label='Social',value=-35+p*60,color='#f2cb77'},
      {id='referral',label='Referral',value=8+p*32,color='#cf9eff'}}}
  end

  function components.slope_chart(w, h)
    local p=motion();return {width=w,height=h,min=0,max=100,start_label='Before launch',end_label='After launch',suffix='%',items={
      {id='north',label='North',start=26,finish=26+p*60,color='#83dfbf'},
      {id='south',label='South',start=78,finish=78-p*32,color='#82b9ff'},
      {id='west',label='West',start=51,finish=51+p*15,color='#f2cb77'}}}
  end

  function components.dumbbell_chart(w, h)
    local p=motion();return {width=w,height=h,min=0,max=100,suffix='%',from_color='#64758b',items={
      {id='design',label='Design',from=35,to=35+p*48,color='#83dfbf'},
      {id='engineering',label='Engineering',from=50,to=50+p*41,color='#82b9ff'},
      {id='research',label='Research',from=22,to=22+p*44,color='#f2cb77'},
      {id='operations',label='Operations',from=68,to=68-p*25,color='#cf9eff'}}}
  end

  function components.population_pyramid(w, h)
    local p=motion();return {width=w,height=h,max=100,left_label='Returning',right_label='New',left_color='#82b9ff',right_color='#83dfbf',items={
      {id='a',label='18–24',left=25+p*30,right=60+p*20},
      {id='b',label='25–34',left=60+p*30,right=80-p*15},
      {id='c',label='35–44',left=72-p*20,right=36+p*24},
      {id='d',label='45–54',left=46+p*10,right=28+p*12},
      {id='e',label='55+',left=24+p*12,right=16+p*8}}}
  end

  function components.bump_chart(w, h)
    local p=motion();return {width=w,height=h,columns={'Week 1','Week 2','Week 3','Final'},max_rank=4,series={
      {id='mint',label='Mint',values={3,3-p,3-p*2,3-p*2},color='#83dfbf'},
      {id='blue',label='Blue',values={1,1+p,1+p*2,1+p},color='#82b9ff'},
      {id='gold',label='Gold',values={2,2+p,2,2+p*2},color='#f2cb77'},
      {id='plum',label='Plum',values={4,4-p*3,4-p,4-p},color='#cf9eff'}}}
  end
end

-- Instruments
do
  local function tween(a,b) return M.state.tween{from=a,to=b,duration=M.seconds(4),easing='linear'} end
  local function bounds(w,h,maxw,maxh)
   local width,height=math.min(w-64,maxw),math.min(h-64,maxh)
   return {x=(w-width)/2,y=(h-height)/2,width=width,height=height}
  end

  function components.analog_clock(w, h)
    local side=math.min(w-64,h-64,450);local o=bounds(w,h,side,side)
    o.seconds=M.state.derived(function(ctx) return 36630+ctx.time end);return o
  end

  function components.thermometer(w, h)
    local o=bounds(w,h,210,430);o.min=-20;o.max=50;o.value=tween(-8,38);o.unit='°C';return o
  end

  function components.battery_indicator(w, h)
    local o=bounds(w,h,650,210);o.charge=tween(.08,.98);o.segments=8;o.charging=true;return o
  end

  function components.compass(w, h)
    local side=math.min(w-64,h-64,450);local o=bounds(w,h,side,side);o.heading=tween(15,285);return o
  end

  function components.segmented_display(w, h)
    local o=bounds(w,h,1050,240);o.digits=6;o.value=tween(-12.5,128.8);o.decimals=1;return o
  end
end

-- Computing
do
  local function choice(a,b) return M.state.derived(function(ctx) return ctx.time<1.5 and a or b end) end

  function components.flame_graph(w, h)
    return {width=math.min(w-64,1100),height=math.min(h-40,300),min=0,max=100,selected_id=choice('layout','paint'),spans={{id='frame',label='FRAME 100 ms',start=0,duration=100,children={
     {id='layout',label='Layout',start=0,duration=28,children={{id='measure',label='Measure',start=0,duration=16},{id='place',label='Place',start=16,duration=12}}},
     {id='paint',label='Paint',start=28,duration=60,children={{id='paths',label='Paths',start=28,duration=32},{id='text',label='Text',start=60,duration=28}}},
     {id='present',label='Present',start=88,duration=12}}}}}
  end
end

-- Presentation
do
  local function motion(a,b) return M.state.tween{from=a,to=b,duration=M.seconds(4),easing='linear'} end
  local function choice(a,b) return M.state.derived(function(ctx) return ctx.time<1.5 and a or b end) end

  function components.metric_card(w, h)
    local value=motion(12400,18600);return {width=math.min(w-64,620),height=math.min(h-40,250),title='MONTHLY REVENUE',value=value,prefix='$',decimals=0,delta=motion(8,24),trend={10,18,motion(14,30),23,motion(26,43),40,48}}
  end

  function components.poll_results(w, h)
    local votes=motion(18,68);return {width=math.min(w-64,800),height=math.min(h-40,310),selected=choice('native','motion'),options={{id='native',label='Native graphics',votes=100-votes},{id='motion',label='Motion design',votes=votes},{id='audio',label='Sound design',votes=32}}}
  end

  function components.scoreboard(w, h)
    local seconds=motion(128,248);return {width=math.min(w-64,800),height=math.min(h-40,300),teams={{id='home',label='OVENLING',score=M.state.derived(function() return math.floor(seconds:get()/32) end)},{id='away',label='VISITORS',score=6}},period=choice('FIRST HALF','SECOND HALF'),clock=seconds}
  end
end

return require('component_render') {
  components=components, unbound=true,
  frames=150, default='lollipop_chart',
}
