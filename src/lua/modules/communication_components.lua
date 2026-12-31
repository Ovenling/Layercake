
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local function palette(s,t)
 return{ink=U.color(s.color,t.foreground),muted=U.color(s.muted_color,t.muted),accent=U.color(s.accent,t.accent),
  surface=U.color(s.surface_color,t.surface),alt=U.color(s.secondary_color,t.surface_alt),border=U.color(s.border_color,t.border)}
end
local function text(s,t,value,x,y,w,h,scale,color,weight,align,lines,truncate)
 return U.text(value,x,y,w,h,t,{font_size=math.max(1,math.floor((s.font_size or 16)*(scale or 1))),
  font_family=s.font_family or t.font_family,font_weight=weight or s.font_weight or 500,color=color,
  align=align,lines=lines,truncate=truncate})
end
local function enum(value,key,default,allowed)
 value=U.string(value,key,default);assert(allowed[value],key..' is invalid');return value
end
local function callback(value,key)assert(value==nil or type(value)=='function',key..' must be a callback')end
local function initial_letters(name,override)
 if override~=nil then return U.string(override,'initials')end
 local letters={}
 for word in name:gmatch('%S+')do letters[#letters+1]=word:sub(1,(utf8.offset(word,2) or #word+1)-1);if #letters==2 then break end end
 return #letters>0 and string.upper(table.concat(letters)) or '?'
end
local function timer(value)
 local seconds=math.floor(U.number(value,'elapsed',0,0,359999))
 if seconds>=3600 then return('%02d:%02d:%02d'):format(math.floor(seconds/3600),math.floor(seconds/60)%60,seconds%60)end
 return('%02d:%02d'):format(math.floor(seconds/60),seconds%60)
end
local function ellipse(parent,x,y,w,h,fill)return parent:ellipse{x=x,y=y,width=w,height=h,fill=fill}end
local function card(parent,w,h,t)return H.rect(parent,1,1,w-2,h-2,t.surface,16,{stroke=t.border,stroke_width=1})end
local function avatar(parent,x,y,d,t,fn)
 local p={background=ellipse(parent,x,y,d,d,t.surface_alt),initials=U.label(parent,t)}
 p.content=U.slot(parent,x+2,y+2,d-4,d-4,fn);return p
end

local function control(parent,kind,x,y,d,t)
 local p={background=ellipse(parent,x,y,d,d,t.surface_alt)};local c=parent:group{x=x,y=y,width=d,height=d};p.icon=c
 local stroke={fill='#00000000',stroke=t.foreground,stroke_width=math.max(1.3,d*.035),stroke_join='round',stroke_cap='round'}
 local data
 if kind=='mute' then
  data=('M %g %g L %g %g Q %g %g %g %g Q %g %g %g %g L %g %g M %g %g Q %g %g %g %g L %g %g M %g %g L %g %g')
   :format(d*.43,d*.48,d*.43,d*.3,d*.5,d*.2,d*.57,d*.3,d*.6,d*.62,d*.43,d*.48,d*.43,d*.3,
    d*.32,d*.46,d*.32,d*.68,d*.5,d*.68,d*.5,d*.78,d*.38,d*.78,d*.62,d*.78)
 elseif kind=='speaker' then
  data=U.path({{d*.27,d*.43},{d*.39,d*.43},{d*.53,d*.3},{d*.53,d*.7},{d*.39,d*.57},{d*.27,d*.57}},true)..
   (' M %g %g Q %g %g %g %g M %g %g Q %g %g %g %g'):format(d*.63,d*.39,d*.74,d*.5,d*.63,d*.61,d*.71,d*.29,d*.9,d*.5,d*.71,d*.71)
 else
  data=('M %g %g Q %g %g %g %g L %g %g L %g %g L %g %g Q %g %g %g %g L %g %g L %g %g Z')
   :format(d*.25,d*.35,d*.5,d*.17,d*.75,d*.35,d*.8,d*.53,d*.65,d*.58,d*.59,d*.43,d*.5,d*.39,d*.41,d*.43,d*.35,d*.58,d*.2,d*.53)
 end
 stroke.data=data;p.path=c:path(stroke)
 p.slash=H.line(c,d*.27,d*.25,d*.73,d*.75,t.foreground,math.max(1.3,d*.035))
 return p
end
H.named('call_screen',function(parent,o,t)
 return U.build(parent,o,t,360,480,240,260,function(s,ctx,w,h,initial)
  local p=palette(s,t);local v={palette=p}
  callback(s.avatar,'avatar');local name=U.string(s.name,'name','Alex Morgan')
  local state=enum(s.state,'state','incoming',{incoming=true,connecting=true,active=true,ended=true})
  local labels={incoming='Incoming call',connecting='Connecting…',active='Connected',ended='Call ended'}
  local controls={incoming='Answer',connecting='Cancel',active='End call',ended='Ended'}
  local elapsed=timer(s.elapsed);local muted=U.boolean(s.muted,'muted',false);local speaker=U.boolean(s.speaker,'speaker',false)
  local d=math.min(h*.25,w*.38);local y=h*.09
  v.name=text(s,t,name,24,h*.39,w-48,h*.09,1.4,p.ink,700,'center')
  v.status=text(s,t,labels[state],24,h*.49,w-48,h*.07,.86,p.muted,500,'center',1,false)
  v.timer=text(s,t,(state=='active' or state=='ended')and elapsed or '00:00',24,h*.575,w-48,h*.08,1.15,p.ink,600,'center',1,false)
  v.initials=text(s,t,initial_letters(name,s.initials),(w-d)/2,y,d,d,1.7,p.accent,700,'center')
  v.initials.opacity=s.avatar and 0 or 1
  local pulse=(state=='incoming' or state=='connecting')and (.5+.5*math.sin((ctx.time or 0)*math.pi*2))or 0
  v.ring={x=(w-d)/2-4-5*pulse,y=y-4-5*pulse,width=d+8+10*pulse,height=d+8+10*pulse,
   fill='#00000000',stroke=p.accent,stroke_width=1.5,opacity=(state=='incoming' or state=='connecting')and .25+.4*pulse or 0}
  local cd=math.min(h*.12,w*.15);local cx={w*.25,w*.5,w*.75};local ly=h*.76+cd+4
  v.mute_label=text(s,t,muted and 'Muted' or 'Mute',cx[1]-w*.12,ly,w*.24,h*.055,.68,p.muted,500,'center',1,false)
  v.speaker_label=text(s,t,speaker and 'Speaker on' or 'Speaker',cx[2]-w*.12,ly,w*.24,h*.055,.68,p.muted,500,'center',1,false)
  v.action_label=text(s,t,controls[state],cx[3]-w*.12,ly,w*.24,h*.055,.68,p.muted,500,'center',1,false)
  v.muted=muted;v.speaker=speaker;v.mute_fill=muted and p.accent or p.alt;v.speaker_fill=speaker and p.accent or p.alt
  v.action_fill=state=='incoming' and U.color(t.success) or state=='ended' and p.alt or U.color(t.error)
  return v
 end,function(n,w,h,initial)
  local p={background=card(n,w,h,t),ring=ellipse(n,0,0,1,1,'#00000000')}
  local d=math.min(h*.25,w*.38);local a=avatar(n,(w-d)/2,h*.09,d,t,initial.avatar)
  p.avatar_background=a.background;p.avatar_content=a.content;p.initials=a.initials
  for _,key in ipairs{'name','status','timer','mute_label','speaker_label','action_label'}do p[key]=U.label(n,t)end
  local cd=math.min(h*.12,w*.15);p.mute=control(n,'mute',w*.25-cd/2,h*.76,cd,t)
  p.speaker=control(n,'speaker',w*.5-cd/2,h*.76,cd,t);p.action=control(n,'phone',w*.75-cd/2,h*.76,cd,t)
  return p
 end,function(p,bind)
  bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end)
  bind(p.avatar_background,function(v)return{fill=v.palette.alt}end)
  for _,key in ipairs{'name','status','timer','initials','ring','mute_label','speaker_label','action_label'}do bind(p[key],function(v)return v[key]end)end
  bind(p.mute.background,function(v)return{fill=v.mute_fill}end);bind(p.speaker.background,function(v)return{fill=v.speaker_fill}end)
  bind(p.action.background,function(v)return{fill=v.action_fill}end)
  bind(p.mute.slash,function(v)return{opacity=v.muted and 1 or 0}end)
  p.speaker.slash:set{opacity=0};p.action.slash:set{opacity=0}
 end,{'avatar'})
end)

end
