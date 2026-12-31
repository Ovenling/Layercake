
return function(M,H)
local P=require('layercake.motion_props_helpers')(M,H)
local function fields(s,extra)
 local allowed={x=true,y=true,width=true,height=true,name=true,opacity=true,font_size=true,font_family=true,font_weight=true,at=true,duration=true,progress=true,
  color=true,background_color=true,surface_color=true,accent_color=true,muted_color=true,label=true}
 for _,k in ipairs(extra)do allowed[k]=true end
 for k in pairs(s)do assert(allowed[k],'unknown option '..tostring(k))end
end
local function palette(s,t)
 return{ink=P.color(s.color,t.foreground),bg=P.color(s.background_color,t.background),surface=P.color(s.surface_color,t.surface),
 accent=P.color(s.accent_color,t.accent),muted=P.color(s.muted_color,t.muted)}
end
local function text(s,t,value,x,y,w,h,size,color,mono)
 return P.text(value,x,y,w,h,t,{font_size=s.font_size or math.min(512,math.floor(size)),font_family=s.font_family or (mono and t.mono_family or t.font_family),
 font_weight=s.font_weight or 600,color=color,align='center'})
end
local function rect(n,x,y,w,h,fill,r)return H.rect(n,x,y,w,h,fill,r or 0)end
local function drum(n,x,y,w,h,t)
 local p={root=n:clip{x=x,y=y,width=w,height=h},glyphs={}}
 p.surface=rect(p.root,0,0,w,h,'#121a23',5)
 for i=1,3 do p.glyphs[i]=P.label(p.root,t)end
 p.seam=rect(p.root,0,h*.5,w,1,'#12ffffff')
 return p
end
local function connectDrum(p,bind,index,t)
 bind(p.surface,function(v)return{fill=v.colors.surface}end)
 for j,node in ipairs(p.glyphs)do bind(node,function(v)
  return v.drums[index].glyphs[j]
 end)end
end
local function drumText(v,t)
 -- Fit and validate responsive drum labels in the view, before root attachment.
 for _,d in ipairs(v.drums)do
  d.glyphs={}
  for j=1,3 do d.glyphs[j]=text(v.style,t,tostring((d.digit+j-2)%10),0,(j-2-d.offset)*v.drumHeight,
   v.drumWidth,v.drumHeight,v.drumHeight*.64,v.colors.ink,true)end
 end;return v
end
H.named('mechanical_odometer',function(parent,o,t)
 local extra={'digits','fractional_digits','from','to','leading_zeros'}
 return P.build(parent,o,t,520,260,280,160,function(s,ctx,w,h)
  fields(s,extra);local digits=P.integer(s.digits,'digits',6,1,8)
  local fractional=P.integer(s.fractional_digits,'fractional_digits',0,0,math.min(3,digits-1))
  local scale=10^fractional;local max=(10^digits-1)/scale
  local a=P.number(s.from,'from',math.min(98,max),0,max);local b=P.number(s.to,'to',math.min(105,max),0,max)
  local leading=P.boolean(s.leading_zeros,'leading_zeros',true)
  local progress=P.progress(s,ctx,5,.5);local value=(a+(b-a)*progress)*scale
  local out={colors=palette(s,t),style=s,drums={},drumWidth=(w*.84-(digits-1)*5)/digits,drumHeight=h*.43,
    title=P.string(s.label,'label','DISTANCE'),reading=string.format('%.'..fractional..'f',value/scale)}
  for i=1,digits do
   local place=10^(digits-i);local base=math.floor(value/place);local offset=P.clamp(value%place-(place-1))
   if place==1 then offset=value%1 end
   out.drums[i]={digit=base%10,offset=offset,visible=leading or value>=place or (offset>0 and (base+1)%10~=0) or i>=digits-fractional and true or false}
  end;return drumText(out,t)
 end,function(n,w,h,s)
  local count=s.digits or 6;local dw=(w*.84-(count-1)*5)/count;local dh=h*.43
  local p={background=rect(n,0,0,w,h,t.background,18),housing=rect(n,w*.04,h*.20,w*.92,h*.61,t.surface,14),drums={}}
  p.title=P.label(n,t);p.readout=P.label(n,t)
  for i=1,count do p.drums[i]=drum(n,w*.08+(i-1)*(dw+5),h*.29,dw,dh,t)end
  if (s.fractional_digits or 0)>0 then
   local i=count-s.fractional_digits;p.decimal=n:ellipse{x=w*.08+i*(dw+5)-4,y=h*.70,width=4,height=4,fill=t.accent}
  end
  return p
 end,function(p,bind,w,h)
  bind(p.background,function(v)return{fill=v.colors.bg}end);bind(p.housing,function(v)return{fill=v.colors.accent}end)
  bind(p.title,function(v)return text(v.style,t,v.title,w*.08,h*.045,w*.84,h*.12,14,v.colors.muted)end)
  bind(p.readout,function(v)return text(v.style,t,v.reading,w*.08,h*.84,w*.84,h*.1,13,v.colors.muted,true)end)
  if p.decimal then bind(p.decimal,function(v)return{fill=v.colors.ink}end)end
  for i,d in ipairs(p.drums)do connectDrum(d,bind,i,t);bind(d.root,function(v)return{opacity=v.drums[i].visible and 1 or 0}end)end
 end,{'digits','fractional_digits'})
end)
end
