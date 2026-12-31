
return function(M,H)
local P=require('layercake.motion_props_helpers')(M,H)
local common={x=true,y=true,width=true,height=true,opacity=true,name=true,font_size=true,font_family=true,font_weight=true,
 at=true,duration=true,progress=true,paper_color=true,color=true,accent=true,edge_color=true,surface_color=true,content=true,title=true,subtitle=true}
local function options(s,extra)
 for key in pairs(s)do assert(common[key]or extra[key],'unsupported reveal prop option: '..tostring(key))end
end
local function callback(value,key)assert(value==nil or type(value)=='function',(key or 'content')..' must be a callback')end
local function palette(s,t)
 return{paper=P.color(s.paper_color,'#f8edd7'),ink=P.color(s.color,'#24364a'),
  accent=P.color(s.accent,t.accent),edge=P.color(s.edge_color,'#536478'),surface=P.color(s.surface_color,t.surface)}
end
local function label(s,t,value,x,y,w,h,size,color)
 return P.text(value,x,y,w,h,t,{font_size=math.max(8,math.min(128,math.floor((s.font_size or 16)*size))),
  font_family=s.font_family or t.font_family,font_weight=s.font_weight or 600,color=color,align='center'})
end
local function art(parent,w,h,fn,t)
 local p={root=parent:group{width=w,height=h}}
 p.paper=H.rect(p.root,0,0,w,h,'#f8edd7',0)
 p.content=p.root:clip{width=w,height=h}
 if fn then fn(p.content,w,h)else
  p.motif=p.content:path{data=P.path({{w*.5,h*.18},{w*.535,h*.28},{w*.64,h*.28},{w*.555,h*.34},
   {w*.59,h*.44},{w*.5,h*.38},{w*.41,h*.44},{w*.445,h*.34},{w*.36,h*.28},{w*.465,h*.28}},true),fill=t.accent}
  p.title=P.label(p.content,t);p.subtitle=P.label(p.content,t)
 end
 return p
end
local function artView(s,t,p,w,h,title,subtitle)
 return{paper={fill=p.paper},motif={fill=p.accent},
  title=label(s,t,P.string(s.title,'title',title),w*.06,h*.46,w*.88,h*.22,1.8,p.ink),
  subtitle=label(s,t,P.string(s.subtitle,'subtitle',subtitle),w*.06,h*.75,w*.88,h*.10,.72,p.ink)}
end
local function bindArt(p,bind,key)
 bind(p.paper,function(v)return v[key].paper end)
 for _,name in ipairs{'motif','title','subtitle'}do if p[name]then bind(p[name],function(v)return v[key][name]end)end end
end

H.named('paper_shredder',function(parent,o,t)
 local count
 return P.build(parent,o,t,640,420,280,220,function(s,ctx,w,h)
  options(s,{strips=true,seed=true,slot_color=true})
  callback(s.content);local colors=palette(s,t);local p=P.progress(s,ctx,5.5)
  local strips=P.integer(s.strips,'strips',16,2,32);local seed=P.integer(s.seed,'seed',27,0,2147483646)
  count=strips
  local paperW,paperH=w*.44,h*.32;local mouth,exit=h*.37,h*.56
  local feed=P.clamp((p-.08)/.52);local free=P.clamp((p-.60)/.40)
  local v={body={fill=colors.surface,stroke=colors.edge},slot={fill=P.color(s.slot_color,'#111923')},
   paper={y=mouth-paperH+feed*paperH-h*.035,opacity=feed<1 and 1 or 0},strips={},
   indicator={fill=p>.08 and p<.90 and '#68d9a3' or '#607080'},
   readout=label(s,t,('%d%%'):format(math.floor(feed*100+.5)),w*.68,h*.415,w*.12,h*.08,.7,colors.paper),
   art=artView(s,t,colors,paperW,paperH,'FIRST DRAFT','A clean slate starts here')}
  for i=1,strips do
   local drift=(P.random(seed,i)-.5)*w*.13
   v.strips[i]={x=(w-paperW)/2+(i-1)*paperW/strips+drift*free,
    y=exit-paperH+feed*paperH+h*(.75+.18*P.random(seed,i+100))*free*free,
    rotation=(P.random(seed,i+200)-.5)*34*free,opacity=feed>0 and 1 or 0}
  end
  v.roller={rotation=feed*720}
  return v
 end,function(n,w,h,initial)
  local paperW,paperH=w*.44,h*.32;local mouth,exit=h*.37,h*.56;local sw=paperW/count
  local p={strips={}}
  p.upper=n:clip{x=(w-paperW)/2,y=h*.035,width=paperW,height=mouth-h*.035}
  p.paper=p.upper:group{width=paperW,height=paperH}
  p.artwork=art(p.paper,paperW,paperH,initial.content,t)
  p.lower=n:clip{y=exit,width=w,height=h-exit}
  p.strip_layer=p.lower:group{y=-exit,width=w,height=h}
  for i=1,count do
   local root=p.strip_layer:group{width=sw,height=paperH,anchor_x=sw/2,anchor_y=0}
   local clip=root:clip{width=math.max(1,sw-.75),height=paperH}
   local image=clip:group{x=-(i-1)*sw,width=paperW,height=paperH}
   p.strips[i]={root=root,clip=clip,artwork=art(image,paperW,paperH,initial.content,t)}
  end
  p.body=H.rect(n,w*.17,mouth-h*.01,w*.66,h*.21,t.surface,12,{stroke=t.border,stroke_width=1.5})
  p.top=H.rect(n,w*.19,mouth-h*.035,w*.62,h*.055,'#4a5b6f',8)
  p.slot=H.rect(n,w*.25,mouth-h*.018,w*.50,h*.018,'#111923',3)
  p.lip=H.rect(n,w*.25,exit-h*.008,w*.50,h*.016,'#101720',2)
  p.indicator=n:ellipse{x=w*.235,y=h*.43,width=7,height=7,fill='#68d9a3'}
  p.readout=P.label(n,t)
  p.roller=n:group{x=w*.60,y=h*.43,width=18,height=18,anchor_x=9,anchor_y=9}
  p.wheel=p.roller:ellipse{width=18,height=18,fill='#111923',stroke='#76899b',stroke_width=1}
  p.spoke=H.line(p.roller,3,9,15,9,'#93a4b3',1.5)
  return p
 end,function(p,bind)
  for _,key in ipairs{'body','slot','paper','indicator','readout','roller'}do bind(p[key],function(v)return v[key]end)end
  bindArt(p.artwork,bind,'art')
  for i,strip in ipairs(p.strips)do bind(strip.root,function(v)return v.strips[i]end);bindArt(strip.artwork,bind,'art')end
 end,{'strips','seed','content'})
end)
end
