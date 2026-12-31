
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local clear='#00000000'
local fixed={'click_at','duration','click_sound','click_volume'}
local hand='M 5 19 Q 4 17 5.5 16 Q 7 15 8.5 17 L 10 19 '..
 'L 10 6 Q 10 3.5 12 3.5 Q 14 3.5 14 6 L 14 14 '..
 'Q 14 12 16 12 Q 18 12 18 14 L 18 15 '..
 'Q 18.5 13.5 20 14 Q 22 14.5 22 16.5 L 22 17.5 '..
 'Q 23 16.5 24 17.5 Q 25 18.5 24.5 21 L 23 27 '..
 'Q 22 30 19 30 L 13 30 Q 10 30 8 27 Z'
local bell='M 5 17 Q 7 14 7 9 Q 7 4 12 4 Q 17 4 17 9 Q 17 14 19 17 Z'
local specs={
 subscribe={label='Subscribe',completed='Subscribed',width=188},
 notifications={label='Notifications',completed='All notifications',width=244},
 like={label='Like',completed='Liked',width=144,parts={
  {key='thumb',data='M 7 10 L 7 21 L 2 21 L 2 10 Z M 7 10 L 11 4 Q 11.5 3 12.5 3 '..
   'Q 14 3 14 4.5 L 14 9 L 20 9 Q 22 9 21.5 11 L 19.7 19 Q 19.2 21 17.2 21 L 7 21 Z'}}},
}
local function smooth(p)p=U.clamp(p);return p*p*(3-2*p)end
-- Keep editable Text nodes; cache only native ink metrics for fitted labels.
local labelInk,labelInkCount={},0
local function visibleInk(label)
 local key=label.font_family..'\0'..label.font_size..'\0'..label.font_weight..'\0'..label.text
 if not labelInk[key]then
  if labelInkCount>=256 then labelInk={};labelInkCount=0 end
  local shape=M.text.shapes(label.text,{font_size=label.font_size,font_family=label.font_family,font_weight=label.font_weight})
  -- Fallback glyphs may raise the shaped line's baseline. Editable Text draws
  -- at the requested font's ascent, so normalize the outline bounds to it.
  labelInk[key]={y=shape.ink_bounds.y+shape.ascent-shape.line_ascent,
   height=shape.ink_bounds.height,line_height=shape.height}
  labelInkCount=labelInkCount+1
 end
 return labelInk[key]
end
local function geometry(kind,w,h)
 local s=math.min(w/360,h/160);local bw=specs[kind].width*s;local bh=48*s
 return{s=s,x=(w-bw)/2,y=h/2-bh/2-8*s,w=bw,h=bh,cs=1.15*s}
end
local function likeView(v,g,color,clicked,q)
 v.thumb={fill=clicked and color or clear,stroke=color,opacity=1}
 local pop=clicked and q<.28 and math.sin(q/.28*math.pi)*(1-q/.28)or 0
 v.icon.scale=1+.24*pop;v.icon.anchor_y=12*g.s
end
local function createControl(kind,parent,o,t)
 local spec=specs[kind]
 local function view(s,ctx,w,h)
  local at=U.number(s.click_at,'click_at',1.2,0)
  local duration=U.number(s.duration,'duration',1);assert(duration>0,'duration must be positive')
  U.boolean(s.click_sound,'click_sound',false);U.number(s.click_volume,'click_volume',1,0,16)
  local show=U.boolean(s.show_cursor,'show_cursor',true)
  assert(s.content==nil,'content callbacks are not supported')
  local label=U.string(s.label,'label',spec.label)
  local completed=U.string(s.completed_label,'completed_label',spec.completed)
  local idle=U.color(s.idle_color,kind=='subscribe' and '#ff0033' or '#272727')
  local active=U.color(s.active_color,'#e5e5e5')
  local ink=U.color(s.text_color,'#ffffff');local activeInk=U.color(s.active_text_color,'#0f0f0f')
  local cursor=U.color(s.cursor_color,'#ffffff');local outline=U.color(s.cursor_outline,'#171717')
  local time=ctx.time or 0;local delta=time-at
  -- Enclosing sequence subtraction may put an exact decimal click a few ulps
  -- below zero. Match the scene's cut tolerance without snapping sub-frame cues.
  local tolerance=8*2^-52*math.max(math.abs(time),math.abs(ctx.global_time or time),math.abs(at))
  if math.abs(delta)<=tolerance then delta=0 end
  local clicked=delta>=0;local g=geometry(kind,w,h)
  local q=delta/duration;local press
  if q<0 then press=smooth((q+.1)/.1)else press=1-smooth(q/.12)end
  local scale=1-.035*press
  local v={button={x=g.x,y=g.y,scale=scale,anchor_x=g.w/2,anchor_y=g.h/2},
   background={fill=clicked and active or idle},cursor_body={fill=cursor,stroke=outline}}
  local color=clicked and activeInk or ink
  -- Fit first, then center the measured icon-and-text cluster as one unit.
  v.label=U.text(clicked and completed or label,0,0,g.w-64*g.s,g.h,t,{font_size=math.max(8,math.min(512,math.floor((s.font_size or 16)*g.s+.5))),
   font_family=s.font_family or t.font_family,font_weight=s.font_weight or 600,color=color,align='center'})
  local measured=M.text.measure_text(v.label.text,{width=100000,font_size=v.label.font_size,
   font_family=v.label.font_family,font_weight=v.label.font_weight,wrap='none'}).width
  local textWidth=math.min(v.label.width,measured+2*g.s)
  local cluster=24*g.s+8*g.s+textWidth;local left=(g.w-cluster)/2
  v.label.x=left+32*g.s;v.label.width=textWidth
  -- Full line boxes include leading and unused descent. Center the visible
  -- glyph bounds after fitting so both states and truncated labels align.
  local visible=visibleInk(v.label)
  v.label.y=(g.h-visible.height)/2-visible.y
  v.label.height=visible.line_height;v.label.line_height=visible.line_height;v.label.vertical_align='top'
  local ring=clicked and kind=='notifications'
  local wiggle=ring and q>=0 and q<.32 and 11*math.sin(q/.32*math.pi*4)*(1-q/.32)^2 or 0
  v.icon={x=left,y=(g.h-24*g.s)/2,rotation=wiggle,anchor_x=12*g.s,anchor_y=5*g.s}
  v.play={fill=color,opacity=clicked and 0 or 1}
  v.check={stroke=color,opacity=clicked and 1 or 0}
  v.bell={stroke=color,fill=ring and color or clear}
  v.clapper={stroke=color};v.ringing={stroke=color,opacity=ring and 1 or 0}
  if kind=='like'then likeView(v,g,color,clicked,q)end
  local cx,cy=g.x+g.w*.62,g.y+g.h*.5
  local targetX,targetY=cx-12*g.cs,cy-3.5*g.cs
  local startX,startY=w-34*g.s,h-37*g.s
  local approach=smooth((q+.6)/.5);local depart=smooth((q-.16)/.24)
  local progress=q<.16 and approach or 1-depart
  v.cursor={x=startX+(targetX-startX)*progress,y=startY+(targetY-startY)*progress,
   opacity=show and smooth((q+.6)/.08)*(1-smooth((q-.32)/.08)) or 0}
  return v
 end
 local c=U.build(parent,o,t,360,160,200,96,view,function(n,w,h)
  local g=geometry(kind,w,h);local p={button=n:group{width=g.w,height=g.h}}
  p.background=H.rect(p.button,0,0,g.w,g.h,t.accent,g.h/2)
  p.icon=p.button:group{width=24*g.s,height=24*g.s}
  local function path(data,fill,stroke,width)
   return p.icon:path{data=data,fill=fill or clear,stroke=stroke or clear,stroke_width=width or 1.8,
    stroke_join='round',stroke_cap='round',scale=g.s}
  end
  if kind=='subscribe'then
   p.play=path('M 8 5 L 8 19 L 19 12 Z',t.foreground)
   p.check=path('M 5 12 L 10 17 L 20 7',clear,t.foreground,2.2)
  elseif kind=='notifications'then
   p.bell=path(bell,clear,t.foreground)
   p.clapper=path('M 10 20 Q 12 23 14 20 M 12 2 L 12 4',clear,t.foreground)
   p.ringing=path('M 3 5 Q 0 9 2 13 M 21 5 Q 24 9 22 13',clear,t.foreground)
  else
   for _,part in ipairs(spec.parts)do p[part.key]=path(part.data,clear,t.foreground,part.width)end
  end
  p.label=U.label(p.button,t)
  p.cursor=n:group{width=26*g.cs,height=32*g.cs}
  p.cursor_body=p.cursor:path{data=hand,scale=g.cs,fill='#ffffff',stroke='#171717',stroke_width=1.35,stroke_join='round'}
  return p
 end,function(p,bind)
  for _,key in ipairs{'button','background','icon','label','cursor','cursor_body','play','check','bell','clapper','ringing'}do
   if p[key]then bind(p[key],function(v)return v[key]end)end
  end
  for _,part in ipairs(spec.parts or {})do local key=part.key;bind(p[key],function(v)return v[key]end)end
 end,fixed,function(initial)
  if initial.click_sound then M._component_click_cue(parent,initial.click_at or 1.2,initial.click_volume or 1)end
 end)
 local g=geometry(kind,c.layout.width,c.layout.height)
 c.layout.button_x=g.x;c.layout.button_y=g.y;c.layout.button_width=g.w;c.layout.button_height=g.h
 c.layout.click_x=g.x+g.w*.62;c.layout.click_y=g.y+g.h*.5;c.layout.cursor_scale=g.cs
 local setState=c.set_state
 function c:set_state(patch)
  return M._component_in_context(self.root,function()return setState(self,patch)end)
 end
 return c
end
local function scoped(kind,parent,o,t)
 return M._component_in_context(parent,function()return createControl(kind,parent,o,t)end)
end
H.named('youtube_subscribe',function(parent,o,t)return scoped('subscribe',parent,o,t)end)
H.named('youtube_notifications',function(parent,o,t)return scoped('notifications',parent,o,t)end)
H.named('youtube_like',function(parent,o,t)return scoped('like',parent,o,t)end)
require('layercake.youtube_action_bar_components')(M,H,{smooth=smooth,visibleInk=visibleInk,
 hand=hand,bell=bell,thumb=specs.like.parts[1].data})

end
