
return function(M,H)
local A=require('layercake.animated_props_helpers')(M,H)
local pi=math.pi
local placement={x=true,y=true,width=true,height=true,opacity=true,name=true}
local fonts={font_size=true,font_family=true,font_weight=true}
local function check(s,allowed,font)
 for k in pairs(s)do
  assert(placement[k] or allowed[k] or font and fonts[k],'unsupported component option: '..tostring(k))
 end
end
local function arc(cx,cy,r,start,sweep)
 A.number(start,'computed arc start');A.number(sweep,'computed arc sweep')
 local a=math.rad(start);local out={('M %.10g %.10g'):format(cx+r*math.cos(a),cy+r*math.sin(a))}
 local count=math.max(1,math.ceil(math.abs(sweep)/120))
 for i=1,count do
  a=math.rad(start+sweep*i/count)
  out[#out+1]=('A %.10g %.10g 0 0 %d %.10g %.10g'):format(r,r,sweep>=0 and 1 or 0,cx+r*math.cos(a),cy+r*math.sin(a))
 end
 return table.concat(out,' ')
end
local gaugeOptions={value=true,min=true,max=true,unit=true,decimals=true,start_angle=true,sweep_angle=true,
 major_ticks=true,minor_ticks=true,ranges=true,show_labels=true,show_value=true,show_unit=true,show_ranges=true,
 face_color=true,track_color=true,needle_color=true,tick_color=true,text_color=true,muted_color=true}
local function gaugeRanges(s,t,lo,hi)
 local span=hi-lo
 local records=s.ranges
 if records==nil then records={{from=lo,to=lo+span*.5,color=t.accent},
  {from=lo+span*.5,to=lo+span*.75,color=t.warning},{from=lo+span*.75,to=hi,color=t.error}}end
 A.array(records,'ranges',0,16)
 for _,r in ipairs(records)do
  A.fields(r,{from=true,to=true,color=true},'speed range')
  A.number(r.from,'range from',nil,lo,hi);A.number(r.to,'range to',nil,lo,hi)
  assert(r.to>r.from,'range to must exceed from');A.color(r.color,t.accent)
 end
 return records
end
H.named('speed_gauge',function(parent,o,t)
 local text=A.text_cache(t)
 local c=A.build(parent,o,t,320,280,160,160,function(s,ctx,w,h,initial)
  check(s,gaugeOptions,true)
  local lo,hi=A.number(s.min,'min',0),A.number(s.max,'max',240)
  assert(hi>lo,'max must exceed min');local span=A.number(hi-lo,'domain span',nil,.000000001)
  local value=A.number(s.value,'value',lo,lo,hi)
  local start=A.number(s.start_angle,'start_angle',135,-36000,36000)
  local sweep=A.number(s.sweep_angle,'sweep_angle',270,-360,360)
  assert(math.abs(sweep)>=15,'absolute sweep_angle must be 15 to 360 degrees')
  local major=A.integer(s.major_ticks,'major_ticks',9,2,25)
  local minor=A.integer(s.minor_ticks,'minor_ticks',3,0,8)
  local records=gaugeRanges(s,t,lo,hi)
  assert(#records==#gaugeRanges(initial,t,A.number(initial.min,'min',0),A.number(initial.max,'max',240)),
   'range count is fixed')
  local decimals=A.integer(s.decimals,'decimals',0,0,2)
  local unit=A.string(s.unit,'unit','km/h');assert(utf8.len(unit)<=32,'unit must be at most 32 characters')
  local showLabels=A.boolean(s.show_labels,'show_labels',true)
  local showValue=A.boolean(s.show_value,'show_value',true)
  local showUnit=A.boolean(s.show_unit,'show_unit',true)
  local showRanges=A.boolean(s.show_ranges,'show_ranges',true)
  local face,track=A.color(s.face_color,t.surface),A.color(s.track_color,t.border)
  local ink,muted=A.color(s.text_color,t.foreground),A.color(s.muted_color,t.muted)
  local needle,tick=A.color(s.needle_color,t.error),A.color(s.tick_color,t.foreground)
  local cx,cy,r=w*.5,h*.425,math.min(w*.455,h*.38)
  local out={ticks={},labels={},ranges={},face={x=cx-r,y=cy-r,width=r*2,height=r*2,fill=face},
   track={data=arc(cx,cy,r*.94,start,sweep),stroke=track,stroke_width=r*.075},
   needle={x=cx,y=cy,rotation=start+sweep*((value-lo)/span)},pointer={fill=needle},
   hub={x=cx-r*.055,y=cy-r*.055,width=r*.11,height=r*.11,fill=ink}}
  for i=0,(major-1)*(minor+1)do
   local f=i/((major-1)*(minor+1));local a=math.rad(start+sweep*f);local big=i%(minor+1)==0
   out.ticks[i+1]={data=A.path{{cx+math.cos(a)*r*.82,cy+math.sin(a)*r*.82},
    {cx+math.cos(a)*r*(big and .72 or .77),cy+math.sin(a)*r*(big and .72 or .77)}},
    stroke=tick,stroke_width=big and math.max(1.3,r*.017)or math.max(.7,r*.009)}
  end
  for i=1,major do
   local f=(i-1)/(major-1);local a=math.rad(start+sweep*f);local box=r*.35
   out.labels[i]=text(s,('%g'):format(i==major and hi or lo+span*f),cx+math.cos(a)*r*.55-box/2,
    cy+math.sin(a)*r*.55-r*.09,box,r*.18,muted,r*.125)
   out.labels[i].opacity=showLabels and not(i==major and math.abs(sweep)==360)and 1 or 0
  end
  for i,record in ipairs(records)do
   out.ranges[i]={data=arc(cx,cy,r*.94,start+sweep*((record.from-lo)/span),sweep*((record.to-record.from)/span)),
    stroke=A.color(record.color,t.accent),stroke_width=r*.075,opacity=showRanges and 1 or 0}
  end
  out.value=text(s,('%.'..decimals..'f'):format(value),w*.12,h*.815,w*.76,h*.12,ink,s.font_size or h*.12)
  out.value.opacity=showValue and 1 or 0
  out.unit=text(s,unit,w*.12,h*.94,w*.76,h*.055,muted,h*.047)
  out.unit.opacity=showUnit and 1 or 0
  return out
 end,function(n,w,h,s)
  local r=math.min(w*.455,h*.38);local major=A.integer(s.major_ticks,'major_ticks',9,2,25)
  local minor=A.integer(s.minor_ticks,'minor_ticks',3,0,8)
  local p={ticks={},labels={},ranges={},face=n:ellipse{},track=A.node_path(n)}
  for i=1,#gaugeRanges(s,t,s.min or 0,s.max or 240)do p.ranges[i]=A.node_path(n)end
  for i=1,(major-1)*(minor+1)+1 do p.ticks[i]=A.node_path(n)end
  for i=1,major do p.labels[i]=A.label(n,t)end
  p.needle=n:group{};p.pointer=p.needle:path{data=A.path({{-r*.14,-r*.025},{r*.77,0},{-r*.14,r*.025}},true)}
  p.hub=n:ellipse{};p.value=A.label(n,t);p.unit=A.label(n,t)
  return p
 end,function(p,bind)
  A.bind(p,bind,{'face','track','needle','pointer','hub','value','unit'})
  for _,key in ipairs{'ticks','labels','ranges'}do
   for i,node in ipairs(p[key])do bind(node,function(v)return v[key][i]end)end
  end
 end,{'major_ticks','minor_ticks'})
 return c
end)

local hourglassOptions={at=true,duration=true,progress=true,sand_color=true,glass_color=true,frame_color=true}
local function sandGeometry(w,h,p)
 local cx,cy=w*.5,h*.5
 local length,radius,neck=h*.37,w*.285,w*.022
 local function half(q)return neck+(radius-neck)*(3*q*q-2*q*q*q)end
 local function upperArea(q)return 2*length*(neck*q+(radius-neck)*(q^3-q^4*.5))end
 local capacity=upperArea(.86)
 local lo,hi=0,.86
 for _=1,28 do local q=(lo+hi)/2;if upperArea(q)<capacity*(1-p)then lo=q else hi=q end end
 local level=(lo+hi)/2
 local upper={}
 if p<1 then
  for i=0,64 do local q=level*(1-i/64);upper[#upper+1]={cx-half(q),cy-length*q}end
  for i=0,64 do local q=level*i/64;upper[#upper+1]={cx+half(q),cy-length*q}end
 end
 -- Normalize the slope by width so wide/short glasses have the same relative
 -- mound capacity. A fixed pixel slope could lose sand at completion.
 local function moundHalf(q,peak)return math.min(half(q),math.max(0,(q-peak)*radius*3))end
 local function lowerArea(peak)
  local sum,last=0,0
  for i=1,64 do
   local q=peak+(1-peak)*i/64;local next=moundHalf(q,peak)
   sum=sum+(last+next)*.5;last=next
  end
  return sum*2*length*(1-peak)/64
 end
 lo,hi=0,1
 for _=1,28 do local q=(lo+hi)/2;if lowerArea(q)>capacity*p then lo=q else hi=q end end
 local peak=(lo+hi)/2;local lower={}
 if p>0 then
  for i=0,64 do local q=peak+(1-peak)*i/64;lower[#lower+1]={cx-moundHalf(q,peak),cy+length*q}end
  for i=64,0,-1 do local q=peak+(1-peak)*i/64;lower[#lower+1]={cx+moundHalf(q,peak),cy+length*q}end
 end
 return #upper>0 and A.path(upper,true)or'',#lower>0 and A.path(lower,true)or'',cy+length*peak
end
H.named('hourglass',function(parent,o,t)
 return A.build(parent,o,t,200,300,80,120,function(s,ctx,w,h)
  check(s,hourglassOptions,false)
  local elapsed,duration=A.elapsed(s,ctx,6,0);local p=elapsed/duration
  local upper,lower,peak=sandGeometry(w,h,p)
  local sand,glass,frame=A.color(s.sand_color,t.warning),A.color(s.glass_color,t.info),A.color(s.frame_color,t.muted)
  local cx,cy,r,l,neck=w*.5,h*.5,w*.3,h*.385,w*.035
  local wall=('M %.10g %.10g C %.10g %.10g %.10g %.10g %.10g %.10g '..
   'C %.10g %.10g %.10g %.10g %.10g %.10g L %.10g %.10g '..
   'C %.10g %.10g %.10g %.10g %.10g %.10g C %.10g %.10g %.10g %.10g %.10g %.10g Z')
   :format(cx-r,cy-l,cx-r,cy-l*2/3,cx-neck,cy-l/3,cx-neck,cy,
    cx-neck,cy+l/3,cx-r,cy+l*2/3,cx-r,cy+l,cx+r,cy+l,
    cx+r,cy+l*2/3,cx+neck,cy+l/3,cx+neck,cy,cx+neck,cy-l/3,cx+r,cy-l*2/3,cx+r,cy-l)
  local flowing=p>0 and p<1;local out={grains={},frame_parts={},
   glass={data=wall,stroke=glass,stroke_width=math.max(1,w*.012)},
   glass_fill={data=wall,fill=glass,opacity=.07},
   upper_sand={data=upper,fill=sand},lower_sand={data=lower,fill=sand},
   stream={data=A.path{{cx,cy},{cx,peak}},stroke=sand,stroke_width=math.max(.8,w*.008),opacity=flowing and .65 or 0}}
  out.frame_parts[1]={x=w*.11,y=h*.075,width=w*.035,height=h*.85,fill=frame,radius=w*.012}
  out.frame_parts[2]={x=w*.855,y=h*.075,width=w*.035,height=h*.85,fill=frame,radius=w*.012}
  out.frame_parts[3]={x=w*.065,y=h*.055,width=w*.87,height=h*.06,fill=frame,radius=h*.018}
  out.frame_parts[4]={x=w*.065,y=h*.885,width=w*.87,height=h*.06,fill=frame,radius=h*.018}
  for i=1,6 do
   local f=(elapsed*2.3+i/6)%1
   out.grains[i]={x=cx-w*.005,y=cy+f*(peak-cy),width=math.max(.8,w*.01),height=math.max(1,h*.008),
    fill=sand,opacity=flowing and 1 or 0}
  end
  return out
 end,function(n)
  local p={frame=n:group{},frame_parts={},grains={}}
  for i=1,4 do p.frame_parts[i]=p.frame:rectangle{}end
  p.glass_fill=A.node_path(n);p.upper_sand=A.node_path(n);p.lower_sand=A.node_path(n);p.stream=A.node_path(n)
  for i=1,6 do p.grains[i]=n:ellipse{}end
  p.glass=A.node_path(n)
  return p
 end,function(p,bind)
  A.bind(p,bind,{'glass','glass_fill','upper_sand','lower_sand','stream'})
  for _,key in ipairs{'frame_parts','grains'}do for i,node in ipairs(p[key])do bind(node,function(v)return v[key][i]end)end end
 end)
end)

local outlineOptions={color=true,dash_color=true,stroke_width=true,dash_width=true,dash_length=true,gap_length=true,speed=true,dash_offset=true}
local function contrastDash(base)
 local function linear(at)
  local x=tonumber(base:sub(at,at+1),16)/255
  return x<=.04045 and x/12.92 or ((x+.055)/1.055)^2.4
 end
 return .2126*linear(4)+.7152*linear(6)+.0722*linear(8)>.18 and '#101827' or '#f5f7fb'
end
H.named('dashed_outline',function(parent,o,t)
 -- Direct component factories use the same mounting path as deferred children.
 if o.children~=nil or o.slots~=nil then
  return (parent.root or parent).add:with_theme(t):dashed_outline(o)
 end
 local c=A.build(parent,o,t,640,360,1,1,function(s,ctx)
  check(s,outlineOptions,false)
  local speed=A.number(s.speed,'speed',36,-100,100)
  local offset=A.number(s.dash_offset,'dash_offset',0,-1000000,1000000)
  local width=A.number(s.stroke_width,'stroke_width',10,1,24)
  local dashWidth=A.number(s.dash_width,'dash_width',0,0,24)
  assert(dashWidth==0 or dashWidth>=.25 and dashWidth<=width-.5,'dash_width must leave a visible outline rim')
  local color=A.color(s.color,t.accent)
  return{effect=M.fx.dashed_outline{color='#'..color:sub(4),
   dash_color='#'..A.color(s.dash_color,contrastDash(color)):sub(4),stroke_width=width,dash_width=dashWidth,
   dash_length=A.number(s.dash_length,'dash_length',12,1,256),
   gap_length=A.number(s.gap_length,'gap_length',8,0,256),
   -- Resolve the phase on the component's local clock. The renderer's global
   -- shader clock stays disabled, including inside nested sequences.
   speed=0,dash_offset=A.number(offset+(ctx.time or 0)*speed,'dash phase')}
  }
 end,function()return{}end,function(p,bind,w,h,initial,root)
  -- A group capture composites all children first. Effects on the inner clip
  -- would instead propagate to each primitive and outline internal overlaps.
  bind(root,function(v)return{effects={v.effect}}end)
 end)
 c.add=c.parts.content.add
 c.children=c.parts.content.children
 return c
end)
end
