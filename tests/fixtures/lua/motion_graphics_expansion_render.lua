local M = Layercake
local components = {}
local charts = {}

-- Broadcast
function components.social_post(w, h)
  local progress=M.state.derived(function(ctx)return .35+.55*(.5+.5*math.sin(ctx.time*.85))end)
  return {width=math.min(w,560),height=h,font_size=math.max(12,math.floor(h*.038)),media_height=h*.42,
   author='Ovenling Studio',handle='@ovenling · studio notes',initials='O',
   body='Build the story from native components. This post embeds a live number and chart in the same retained media slot.',
   body_scroll=M.state.derived(function(ctx)return math.max(0,math.min(1,(ctx.time-1)/3))end),
   likes=M.state.time()*12+248,comments=18,shares=7,
   media={id='metrics',content=function(slot,mw,mh)
    slot:rectangle{width=mw,height=mh,fill='#172c40',radius=8}
    slot:text{x=16,y=12,width=mw*.31,height=22,text='IDEAS SHARED',font_size=11,font_weight=600,color='#a9b8c9'}
    slot.add:number_display{x=16,y=38,width=mw*.3,height=48,font_size=32,value=progress*1000,decimals=0,color='#83dfbf'}
    slot:text{x=16,y=91,width=mw*.3,height=22,text='THIS WEEK',font_size=10,color='#a9b8c9'}
    slot.add.charts:bar_chart{x=mw*.37,y=8,width=mw*.61,height=mh-16,min=0,max=100,style='minimal',padding=8,
     values={{id='mon',label='M',value=22+progress*30},{id='tue',label='T',value=35+progress*25},
      {id='wed',label='W',value=30+progress*45},{id='thu',label='T',value=40+progress*50}},
     color='#83dfbf'}
   end}}
end

-- Stage
do
  local function clock(fn)return M.state.derived(function(ctx)return fn(ctx.time or 0)end)end
  local function clamp(v)return math.max(0,math.min(1,v))end

  function components.film_countdown(w, h)
    local d=math.min(w*.66,h*.92);return{width=d,height=d,from=7,start=0,duration=1,label='PICTURE START',color='#dfbb77'}
  end

  function components.award_rosette(w, h)
    return{width=math.min(w*.58,h*.86),height=h*.95,progress=clock(function(t)return clamp((t-.35)/1.6)end),label='01',subtitle='EXCELLENCE',color='#edbf73',pleats=24}
  end

  function components.flip_calendar(w, h)
    return{width=math.min(w*.55,h*.87),height=h*.94,from_day=21,to_day=22,month='OCTOBER',year='2026',progress=clock(function(t)return clamp((t-.7)/4.2)end)}
  end
end

-- Infographics
do
  local function reveal()return M.state.derived(function()return math.min(1,M.state.time():get()/6.5)end)end
  local function wave(base,amplitude,phase,speed)
   return M.state.derived(function()return base+amplitude*math.sin(M.state.time():get()*(speed or .9)+phase)end)
  end

  function charts.area_chart(w, h)
    local first,second={},{};for i=1,13 do first[i]=wave(22*math.sin((i-1)*.65),8,i*.5);second[i]=wave(12*math.cos(i*.55),5,i*.7+1)end
    return {width=w,height=h,y_min=-40,y_max=40,x_min=0,x_max=12,progress=reveal(),
     series={{id='actual',label='Actual signal',values=first},{id='reference',label='Reference',values=second}}}
  end

  function charts.streamgraph(w, h)
    local series={};for j,name in ipairs{'Research','Design','Build'}do local values={};for i=1,15 do values[i]=wave(18,9,i*.5+j*1.6,.8)end;series[j]={id=name,label=name,values=values}end
    return {width=w,height=h,max=90,x_min=1,x_max=15,progress=reveal(),series=series}
  end

  function charts.parallel_coordinates(w, h)
    local items={};for i,name in ipairs{'Alpha','Beta','Gamma','Delta'}do items[i]={id=name,label=name,values={
     speed=wave(50,30,i),quality=wave(6,2.8,i+1.3),cost=wave(500,320,i+2.1),impact=wave(55,30,i+3)}}end
    return {width=w,height=h,show_labels=true,label_width=112,axes={{id='speed',label='Speed / %',min=0,max=100},
     {id='quality',label='Quality / 10',min=0,max=10},{id='cost',label='Cost / €',min=0,max=1000},{id='impact',label='Impact / %',min=0,max=100}},items=items}
  end

  function charts.polar_area_chart(w, h)
    local items={};for i,name in ipairs{'Design','Build','Test','Ship','Learn','Improve'}do items[i]={id=name,label=name,value=wave(55,30,i*.85)}end
    return {width=w,height=h,max=100,progress=reveal(),items=items,gap_angle=0}
  end
end

return require('component_render') {
  components=components, charts=charts,
  frames=240, default='film_countdown',
}
