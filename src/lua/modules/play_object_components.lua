
return function(M,H)
local P=require('layercake.motion_props_helpers')(M,H)
local pi=math.pi
local common={x=true,y=true,width=true,height=true,opacity=true,name=true,font_size=true,font_family=true,font_weight=true,at=true,duration=true,progress=true}
local function options(s,allowed)
 for k in pairs(s)do assert(common[k] or allowed[k],'unsupported play object option: '..tostring(k))end
end
local function fields(s,allowed,label)
 for k in pairs(s)do assert(allowed[k],label..' has an unknown field: '..tostring(k))end
end
local function shade(color,factor)
 local rgb={};for i=4,8,2 do rgb[#rgb+1]=math.floor(P.clamp(tonumber(color:sub(i,i+1),16)*factor,0,255)+.5)end
 return ('#%s%02x%02x%02x'):format(color:sub(2,3),table.unpack(rgb))
end
local function text(s,t,value,x,y,w,h,color,px)
 return P.text(value,x,y,w,h,t,{font_family=s.font_family or t.font_family,font_size=s.font_size or math.max(8,math.floor(px or 16)),
  font_weight=s.font_weight or 600,color=color or t.foreground,align='center'})
end
local function smallText(s,t,value,x,y,w,h,color,px)
 local family=s.font_family or t.font_family;local weight=s.font_weight or 600
 local fit=M.text.fit_text(value,{width=w,height=h,font_family=family,font_weight=weight,
  min_font_size=1,max_font_size=s.font_size or math.max(1,math.floor(px)),wrap='none',max_lines=1})
 return {text=fit.text,x=x,y=y,width=w,height=h,font_family=family,font_weight=weight,font_size=fit.font_size,
  color=color,text_align='center',vertical_align='center',wrap='none'}
end
local function path(n)return n:path{stroke_width=0}end
local function binds(parts,bind,keys,selector)
 for _,key in ipairs(keys)do bind(parts[key],function(v)return (selector and selector(v) or v)[key]end)end
end
local function callback(value,key)assert(value==nil or type(value)=='function',key..' must be a callback')end
local gold='#e8bd58'
local coinOptions={result=true,turns=true,coin_size=true,thickness=true,arc_height=true,heads_label=true,tails_label=true,heads_symbol=true,tails_symbol=true,
 heads_icon=true,tails_icon=true,heads_content=true,tails_content=true,coin_color=true,edge_color=true,ink_color=true,shadow_color=true}
local coinIconCache,coinIconOrder={},{}
local function coinIcon(name)
 local cached=coinIconCache[name]
 if not cached then
  local outline,filled=M._lucide_path(name)
  cached={outline=outline,filled=filled};coinIconCache[name]=cached
  coinIconOrder[#coinIconOrder+1]=name
  if #coinIconOrder>16 then coinIconCache[table.remove(coinIconOrder,1)]=nil end
 end
 return cached
end
local function coinGeometry(s,w,h)
 local d=P.number(s.coin_size,'coin_size',math.min(w*.34,h*.42),24,math.min(w*.72,h*.6))
 local thick=P.number(s.thickness,'thickness',d*.055,.25,d*.16)
 local arc=P.number(s.arc_height,'arc_height',h*.24,0,h*.7-d/2-8)
 return d,thick,arc
end
H.named('coin_flip',function(parent,o,t)
 local c=P.build(parent,o,t,640,400,240,200,function(s,ctx,w,h)
  options(s,coinOptions);local d,thick,arc=coinGeometry(s,w,h)
  callback(s.heads_content,'heads_content');callback(s.tails_content,'tails_content')
  local result=P.string(s.result,'result','heads');assert(result=='heads' or result=='tails','result must be heads or tails')
  local turns=P.integer(s.turns,'turns',5,0,20);local p=P.progress(s,ctx,5.5,.5)
  local travel=1-(1-p)^2.6;local angle=(2*turns+(result=='tails' and 1 or 0))*pi*travel
  local cosine=math.cos(angle);local sx=math.max(.00001,math.abs(cosine));local edge=thick*math.abs(math.sin(angle))
  local flight=p<.78 and arc*math.sin(pi*p/.78) or d*.15*math.abs(math.sin(pi*(p-.78)/.11))*(1-(p-.78)/.22)
  local cx=w/2+math.sin(pi*p)*w*.07;local cy=h*.70-flight
  local face=P.color(s.coin_color,gold);local rim=P.color(s.edge_color,'#8d6228');local ink=P.color(s.ink_color,'#6e4820')
  local shadowWidth=d*(.88+.15*flight/math.max(d*.15,arc))
  local v={coin={x=cx-d/2,y=cy-d/2,width=d,height=d,anchor_x=d/2,anchor_y=d/2,rotation=math.sin(2*pi*p)*math.sin(pi*p)*9},
   shadow={x=cx-shadowWidth/2,y=h*.70+d*.34,width=shadowWidth,height=d*.16,fill=P.color(s.shadow_color,t.shadow),opacity=.24/(1+flight/d)},
   edge={x=(d-d*sx)/2-edge/2,y=0,width=d*sx+edge,height=d,fill=rim},
   surface={x=(d-d*sx)/2,y=0,width=d,height=d,scale_x=sx},
   shading={x=0,y=0,width=d,height=d,fill='#182130',opacity=(1-sx)*.27},heads={},tails={}}
  for _,side in ipairs{'heads','tails'}do
   local custom=s[side..'_content']~=nil
   local symbol=P.string(s[side..'_symbol'],side..'_symbol','')
   local icon=coinIcon(P.string(s[side..'_icon'],side..'_icon',side=='heads' and 'user-round' or 'bird'))
   local iconOpacity=not custom and symbol=='' and 1 or 0
   local iconX,iconY,iconScale=d*.5-12,d*.40-12,d*.42/24
   local q={root={opacity=(side=='heads' and cosine>=0 or side=='tails' and cosine<0) and 1 or 0},
    outer={x=0,y=0,width=d,height=d,fill=shade(face,.72)},
    rim={x=d*.025,y=d*.025,width=d*.95,height=d*.95,fill=shade(face,1.09)},
    face={x=d*.075,y=d*.075,width=d*.85,height=d*.85,fill=face},
    ring={x=d*.11,y=d*.11,width=d*.78,height=d*.78,fill='#00000000',stroke=shade(face,.70),stroke_width=d*.009},
    label=smallText(s,t,P.string(s[side..'_label'],side..'_label',side=='heads' and 'HEADS' or 'TAILS'),d*.18,d*.68,d*.64,d*.14,ink,d*.095),
    symbol=smallText({font_family=s.font_family,font_weight=s.font_weight},t,symbol,d*.24,d*.18,d*.52,d*.46,ink,d*.40),
    icon={data=icon.outline,x=iconX,y=iconY,anchor_x=12,anchor_y=12,scale_x=iconScale,scale_y=iconScale,
     fill='#00000000',stroke=ink,stroke_width=1.8,stroke_cap='round',stroke_join='round',opacity=iconOpacity},
    icon_fill={data=icon.filled or '',x=iconX,y=iconY,anchor_x=12,anchor_y=12,scale_x=iconScale,scale_y=iconScale,
     fill=ink,opacity=icon.filled and iconOpacity or 0}}
   q.label.opacity=custom and 0 or 1
   q.symbol.opacity=not custom and symbol~='' and 1 or 0
   v[side]=q
  end;return v
 end,function(n,w,h,s)
  local d=coinGeometry(s,w,h);local p={shadow=n:ellipse{},coin=n:group{}}
  p.edge=p.coin:ellipse{};p.surface=p.coin:group{}
  for _,side in ipairs{'heads','tails'}do
   local q={root=p.surface:group{width=d,height=d}};p[side]=q
   for _,key in ipairs{'outer','rim','face','ring'}do q[key]=q.root:ellipse{}end
   q.icon=path(q.root);q.icon_fill=path(q.root)
   q.symbol=P.label(q.root,t);q.label=P.label(q.root,t)
   q.mask=q.root:mask{x=d*.16,y=d*.16,width=d*.68,height=d*.68,shape='Ellipse'}
   q.content=q.mask:group{width=d*.68,height=d*.68}
   if s[side..'_content']then s[side..'_content'](q.content,d*.68,d*.68)end
  end
  p.shading=p.surface:ellipse{};return p
 end,function(p,bind)
  binds(p,bind,{'coin','shadow','edge','surface','shading'})
  for _,side in ipairs{'heads','tails'}do binds(p[side],bind,{'root','outer','rim','face','ring','label','symbol','icon','icon_fill'},function(v)return v[side]end)end
 end,{'coin_size','thickness','heads_content','tails_content'})
 return c
end)

local defaultSegments={{id='one',label='One',color='#d8898d'},{id='two',label='Two',color='#e3b75e'},
 {id='three',label='Three',color='#82baa1'},{id='four',label='Four',color='#75aabf'},
 {id='five',label='Five',color='#9e9bc5'},{id='six',label='Six',color='#c395b8'},
 {id='seven',label='Seven',color='#93b591'},{id='eight',label='Eight',color='#bd9d76'}}
local function segments(s)
 local values=P.records(s.segments,'segments',defaultSegments,2,24);local out={}
 for i,a in ipairs(values)do
  fields(a,{id=true,label=true,color=true},'segment')
  out[i]={id=a.id,label=P.string(a.label,'segment label',a.id),color=P.color(a.color,defaultSegments[(i-1)%8+1].color)}
 end;return out
end
local wheelOptions={segments=true,result=true,turns=true,pointer_color=true,rim_color=true,hub_color=true,text_color=true}
local function sector(cx,cy,r,start,finish)
 local points={{cx,cy}};local count=math.max(3,math.ceil((finish-start)*24))
 for i=0,count do local a=start+(finish-start)*i/count;points[#points+1]={cx+math.cos(a)*r,cy+math.sin(a)*r}end
 return P.path(points,true)
end
H.named('prize_wheel',function(parent,o,t)
 local segmentCount
 local c=P.build(parent,o,t,520,480,240,240,function(s,ctx,w,h,initial)
  options(s,wheelOptions);local values,original=segments(s),segments(initial);P.same_records(values,original,'segments')
  local result=P.integer(s.result,'result',math.min(3,#values),1,#values);local turns=P.integer(s.turns,'turns',5,0,20)
  local p=P.progress(s,ctx,5.5,.5);local rotation=(turns*360-(result-1)*360/#values)*(1-(1-p)^3.7)
  local r=math.min(w*.42,h*.36);local cx,cy=w/2,h*.46
  local rim=P.color(s.rim_color,t.border);local ink=P.color(s.text_color,'#192738')
  local v={segments={},wheel={x=cx-r,y=cy-r,width=r*2,height=r*2,anchor_x=r,anchor_y=r,rotation=rotation},
   shadow={x=cx-r-5,y=cy-r+7,width=r*2+10,height=r*2+10,fill=t.shadow,opacity=.4},
   rim={x=cx-r-5,y=cy-r-5,width=r*2+10,height=r*2+10,fill=rim},
   hub={x=cx-r*.14,y=cy-r*.14,width=r*.28,height=r*.28,fill=P.color(s.hub_color,'#f6e4bc')},
   pointer={data=P.path({{cx-r*.07,cy-r-r*.12},{cx+r*.07,cy-r-r*.12},{cx,cy-r+r*.08}},true),fill=P.color(s.pointer_color,'#f6e4bc')},
   readout=text(s,t,p>=1 and values[result].label or 'SPINNING',w*.12,h*.88,w*.76,h*.075,t.foreground,18)}
  for i,a in ipairs(values)do
   local center=-pi/2+(i-1)*2*pi/#values;local delta=pi/#values;local labelR=r*.68
   local lw=math.min(r*.62,r*2*math.sin(delta)*.74);local lh=math.min(r*.22,r*2*math.sin(delta)*.62)
   local label=text(s,t,a.label,r+math.cos(center)*labelR-lw/2,r+math.sin(center)*labelR-lh/2,lw,lh,ink,r*.105)
   label.rotation=(i-1)*360/#values;label.anchor_x=lw/2;label.anchor_y=lh/2
   v.segments[i]={slice={data=sector(r,r,r,center-delta,center+delta),fill=a.color},label=label}
  end
  -- The completed readout uses the same fitted text as the selected native label.
  if p>=1 then v.readout.text=v.segments[result].label.text end
  return v
 end,function(n,w,h,s)
  segmentCount=#segments(s);local p={shadow=n:ellipse{},rim=n:ellipse{},wheel=n:group{},segments={}}
  for i in ipairs(segments(s))do p.segments[i]={slice=path(p.wheel),label=P.label(p.wheel,t)}end
  p.hub=n:ellipse{};p.pointer=path(n);p.readout=P.label(n,t);return p
 end,function(p,bind)
  binds(p,bind,{'wheel','shadow','rim','hub','pointer','readout'})
  for i,segment in ipairs(p.segments)do binds(segment,bind,{'slice','label'},function(v)return v.segments[i]end)end
 end)
 c.layout.segment_count=segmentCount;return c
end)

end
