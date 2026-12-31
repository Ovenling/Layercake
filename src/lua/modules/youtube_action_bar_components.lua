
return function(M,H,visuals)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local clear='#00000000'
local order={'like','dislike','subscribe','notifications'}
local widths={like=48,dislike=48,subscribe=188,notifications=244}
local fixed={'clicks','show_like','show_dislike','show_subscribe','show_notifications','duration','click_sound','click_volume'}
local smooth=visuals.smooth
local function deltaAt(time,at,ctx)
 local delta=time-at
 local tolerance=8*2^-52*math.max(math.abs(time),math.abs(ctx.global_time or time),math.abs(at))
 return math.abs(delta)<=tolerance and 0 or delta
end
local function prepare(s,w,h)
 local g={s=math.min(w/640,h/160),buttons={},events={}}
 local visible,total,count={},0,0
 for _,key in ipairs(order)do
  visible[key]=U.boolean(s['show_'..key],'show_'..key,true)
  if visible[key]then total=total+widths[key];count=count+1 end
 end
 total=(total+math.max(0,count-1)*12)*g.s
 local x,y=(w-total)/2,(h-48*g.s)/2-8*g.s
 for _,key in ipairs(order)do if visible[key]then
  local bw=widths[key]*g.s
  g.buttons[key]={x=x,y=y,width=bw,height=48*g.s,
   click_x=x+bw*((key=='like' or key=='dislike')and .5 or .62),click_y=y+24*g.s}
  x=x+bw+12*g.s
 end end
 local events=s.clicks
 if events==nil then
  events={}
  for _,event in ipairs{{at=1.2,target='like'},{at=2.6,target='subscribe'},{at=4,target='notifications'}}do
   if visible[event.target]then events[#events+1]=event end
  end
 end
 U.array(events,'clicks',0,128)
 local previous=-1
 for _,event in ipairs(events)do
  assert(type(event)=='table','clicks entries must be tables')
  assert(event.at~=nil,'click time is required')
  local at=U.number(event.at,'click time',nil,0)
  local target=U.string(event.target,'click target')
  assert(widths[target],'unknown click target: '..target)
  assert(visible[target],'click target is hidden: '..target)
  assert(at>previous,'click times must be strictly increasing')
  previous=at;g.events[#g.events+1]={at=at,target=target}
 end
 g.duration=U.number(s.duration,'duration',1);assert(g.duration>0,'duration must be positive')
 g.sound=U.boolean(s.click_sound,'click_sound',false)
 g.volume=U.number(s.click_volume,'click_volume',1,0,16)
 g.cs=1.15*g.s;g.start_x=w-34*g.s;g.start_y=h-37*g.s
 return g
end
local function cursor(g,time,ctx,show)
 local events=g.events
 if not show or #events==0 then return{x=g.start_x,y=g.start_y,opacity=0}end
 local function point(event)
  local b=g.buttons[event.target]
  return b.click_x-12*g.cs,b.click_y-3.5*g.cs
 end
 local first,last=events[1],events[#events]
 local firstQ=deltaAt(time,first.at,ctx)/g.duration
 local lastQ=deltaAt(time,last.at,ctx)/g.duration
 local x,y,alpha
 if firstQ<0 then
  local tx,ty=point(first);local p=smooth((firstQ+.6)/.5)
  x=g.start_x+(tx-g.start_x)*p;y=g.start_y+(ty-g.start_y)*p
  alpha=smooth((firstQ+.6)/.08)
 elseif lastQ>=0 then
  local tx,ty=point(last);local p=smooth((lastQ-.16)/.24)
  x=tx+(g.start_x-tx)*p;y=ty+(g.start_y-ty)*p
  alpha=1-smooth((lastQ-.32)/.08)
 else
  local index=1
  while index<#events and deltaAt(time,events[index+1].at,ctx)>=0 do index=index+1 end
  local a,b=events[index],events[index+1]
  local ax,ay=point(a);local bx,by=point(b);local gap=b.at-a.at
  local hold=math.min(.16*g.duration,.25*gap)
  local settle=math.min(.1*g.duration,.15*gap)
  local travel=math.min(.5*g.duration,gap-hold-settle)
  local p=travel>0 and smooth((time-(b.at-settle-travel))/travel)or 0
  x=ax+(bx-ax)*p;y=ay+(by-ay)*p;alpha=1
 end
 return{x=x,y=y,opacity=alpha}
end
local function create(parent,o,t)
 local g
 local function view(s,ctx,w,h)
  assert(s.content==nil,'content callbacks are not supported')
  local show=U.boolean(s.show_cursor,'show_cursor',true)
  local idle=U.color(s.idle_color,'#272727');local subscribe=U.color(s.subscribe_color,'#ff0033')
  local active=U.color(s.active_color,'#e5e5e5');local ink=U.color(s.text_color,'#ffffff')
  local activeInk=U.color(s.active_text_color,'#0f0f0f')
  local cursorColor=U.color(s.cursor_color,'#ffffff');local outline=U.color(s.cursor_outline,'#171717')
  local labels={subscribe=U.string(s.subscribe_label,'subscribe_label','Subscribe'),
   notifications=U.string(s.notifications_label,'notifications_label','Notifications')}
  local completed={subscribe=U.string(s.completed_subscribe_label,'completed_subscribe_label','Subscribed'),
   notifications=U.string(s.completed_notifications_label,'completed_notifications_label','All notifications')}
  if not g then g=prepare(s,w,h)end
  local time=ctx.time or 0;local selected,press,lastQ={},{},{}
  for _,event in ipairs(g.events)do
   local delta=deltaAt(time,event.at,ctx);local q=delta/g.duration;local key=event.target
   local amount=q<0 and smooth((q+.1)/.1)or 1-smooth(q/.12)
   press[key]=math.max(press[key]or 0,amount)
   if delta>=0 then
    selected[key]=not selected[key];lastQ[key]=q
    if selected[key] and (key=='like' or key=='dislike')then selected[key=='like' and 'dislike' or 'like']=false end
   end
  end
  local v={cursor=cursor(g,time,ctx,show),cursor_body={fill=cursorColor,stroke=outline}}
  for _,key in ipairs(order)do if g.buttons[key]then
   local b=g.buttons[key];local on=selected[key];local color=on and activeInk or ink
   local q=lastQ[key]or math.huge;local iconOnly=key=='like' or key=='dislike'
   v[key..'_button']={x=b.x,y=b.y,scale=1-.035*(press[key]or 0),anchor_x=b.width/2,anchor_y=b.height/2}
   v[key..'_background']={fill=on and active or key=='subscribe' and subscribe or idle}
   local left=(b.width-24*g.s)/2
   if not iconOnly then
    local label=U.text(on and completed[key]or labels[key],0,0,b.width-64*g.s,b.height,t,
     {font_size=math.max(8,math.min(512,math.floor((s.font_size or 16)*g.s+.5))),
      font_family=s.font_family or t.font_family,font_weight=s.font_weight or 600,color=color,align='center'})
    local measured=M.text.measure_text(label.text,{width=100000,font_size=label.font_size,
     font_family=label.font_family,font_weight=label.font_weight,wrap='none'}).width
    label.width=math.min(label.width,measured+2*g.s)
    left=(b.width-(32*g.s+label.width))/2;label.x=left+32*g.s
    local visible=visuals.visibleInk(label)
    label.y=(b.height-visible.height)/2-visible.y;label.height=visible.line_height
    label.line_height=visible.line_height;label.vertical_align='top'
    v[key..'_label']=label
   end
   local pop=iconOnly and on and q<.28 and math.sin(q/.28*math.pi)*(1-q/.28)or 0
   local ring=key=='notifications' and on
   local wiggle=ring and q<.32 and 11*math.sin(q/.32*math.pi*4)*(1-q/.32)^2 or 0
   v[key..'_icon']={x=left,y=(b.height-24*g.s)/2,scale=1+.24*pop,
    rotation=key=='dislike' and 180 or wiggle,anchor_x=12*g.s,anchor_y=(iconOnly and 12 or 5)*g.s}
   if iconOnly then v[key..'_thumb']={fill=on and color or clear,stroke=color}
   elseif key=='subscribe'then
    v.subscribe_play={fill=color,opacity=on and 0 or 1};v.subscribe_check={stroke=color,opacity=on and 1 or 0}
   else
    v.notifications_bell={stroke=color,fill=ring and color or clear}
    v.notifications_clapper={stroke=color};v.notifications_ringing={stroke=color,opacity=ring and 1 or 0}
   end
  end end
  return v
 end
 local partKeys={}
 local c=U.build(parent,o,t,640,160,320,96,view,function(n)
  local parts={}
  local function add(key,node)parts[key]=node;partKeys[#partKeys+1]=key;return node end
  for _,key in ipairs(order)do if g.buttons[key]then
   local b=g.buttons[key]
   local button=add(key..'_button',n:group{width=b.width,height=b.height})
   add(key..'_background',H.rect(button,0,0,b.width,b.height,t.accent,b.height/2))
   local icon=add(key..'_icon',button:group{width=24*g.s,height=24*g.s})
   local function path(part,data,fill,stroke,width)
    return add(key..'_'..part,icon:path{data=data,fill=fill or clear,stroke=stroke or clear,
     stroke_width=width or 1.8,stroke_join='round',stroke_cap='round',scale=g.s})
   end
   if key=='like' or key=='dislike'then path('thumb',visuals.thumb,clear,t.foreground)
   elseif key=='subscribe'then
    path('play','M 8 5 L 8 19 L 19 12 Z',t.foreground)
    path('check','M 5 12 L 10 17 L 20 7',clear,t.foreground,2.2)
   else
    path('bell',visuals.bell,clear,t.foreground)
    path('clapper','M 10 20 Q 12 23 14 20 M 12 2 L 12 4',clear,t.foreground)
    path('ringing','M 3 5 Q 0 9 2 13 M 21 5 Q 24 9 22 13',clear,t.foreground)
   end
   if key=='subscribe' or key=='notifications'then add(key..'_label',U.label(button,t))end
  end end
  local pointer=add('cursor',n:group{width=26*g.cs,height=32*g.cs})
  add('cursor_body',pointer:path{data=visuals.hand,scale=g.cs,fill='#ffffff',stroke='#171717',stroke_width=1.35,stroke_join='round'})
  return parts
 end,function(parts,bind)
  for _,key in ipairs(partKeys)do bind(parts[key],function(v)return v[key]end)end
 end,fixed,function()
  if g.sound and #g.events>0 then
   local times={};for _,event in ipairs(g.events)do times[#times+1]=event.at end
   M._component_click_cues(parent,times,g.volume)
  end
 end)
 c.layout.buttons=H.R.copy(g.buttons);c.layout.cursor_scale=g.cs
 local setState=c.set_state
 function c:set_state(patch)return M._component_in_context(self.root,function()return setState(self,patch)end)end
 return c
end
H.named('youtube_action_bar',function(parent,o,t)return M._component_in_context(parent,function()return create(parent,o,t)end)end)
end
