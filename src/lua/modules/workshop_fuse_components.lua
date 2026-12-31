
return function(M,H)
local P=require('layercake.motion_props_helpers')(M,H)
local pi,tau=math.pi,math.pi*2
local allowed={x=true,y=true,width=true,height=true,opacity=true,name=true,font_size=true,font_family=true,font_weight=true,
 at=true,duration=true,progress=true,path=true,thickness=true,spark_count=true,seed=true,intensity=true,
 burn_duration=true,burst_duration=true,burst_size=true,rope_color=true,char_color=true,flame_color=true,core_color=true,
 spark_color=true,text_color=true,title=true,show_label=true}
local function fieldCheck(s)for k in pairs(s)do assert(allowed[k],'unsupported burning_fuse option: '..tostring(k))end end
local function sourcePath(value,w,h)
 if value==nil then
  return M.path():move_to(w*.10,h*.66):cubic_to(w*.24,h*.67,w*.24,h*.28,w*.39,h*.29)
   :cubic_to(w*.54,h*.30,w*.47,h*.69,w*.64,h*.67):cubic_to(w*.82,h*.65,w*.66,h*.30,w*.75,h*.38)
 end
 if type(value)=='string'then return M._path_from_svg(P.string(value,'path'))end
 assert(type(value)=='userdata','path must be SVG data or a native Path')
 local ok,path=pcall(function()return value:clone()end)
 assert(ok and path,'path must be a native Path');return path
end
local function noise(seed,time,frequency,salt)
 local t=time*frequency;local k=math.floor(t);local u=P.smooth(t-k)
 return 2*((1-u)*P.random(seed,k*31+salt)+u*P.random(seed,(k+1)*31+salt))-1
end
local function flame(x,y,size,lean)
 return ('M %.9g %.9g C %.9g %.9g %.9g %.9g %.9g %.9g C %.9g %.9g %.9g %.9g %.9g %.9g Z')
  :format(x-size*.42,y+size*.13,x-size*.66,y-size*.28,x+lean-size*.23,y-size*.66,x+lean,y-size,
   x+lean+size*.12,y-size*.42,x+size*.59,y-size*.26,x+size*.42,y+size*.13)
end
H.named('burning_fuse',function(parent,o,t)
 local initial=H.R.resolve(o)
 local width=P.number(initial.width,'width',640,280,4096);local height=P.number(initial.height,'height',360,180,4096)
 local track=sourcePath(initial.path,width,height)
 local length=track:length();assert(length>0 and length<=100000,'fuse path needs a finite positive length up to 100000')
 local bounds=track:bounds()
 assert(bounds.x>=0 and bounds.y>=0 and bounds.x+bounds.width<=width and bounds.y+bounds.height<=height,'fuse path must fit its canvas')
 local first,last=track:sample(0),track:sample(1)
 local c=P.build(parent,o,t,640,360,280,180,function(s,ctx,w,h)
  fieldCheck(s)
  local elapsed,duration=P.elapsed(s,ctx,6,.5)
  local burn=P.number(s.burn_duration,'burn_duration',duration*.78,.001,duration)
  local fade=P.number(s.burst_duration,'burst_duration',duration-burn,0,duration)
  assert(burn+fade<=duration+1e-9,'burn and burst must fit the duration')
  local thickness=P.number(s.thickness,'thickness',math.min(40,math.max(4,math.min(w,h)*.018)),1,40)
  local count=P.integer(s.spark_count,'spark_count',24,0,96)
  local seed=P.integer(s.seed,'seed',17,0,2147483646)
  local intensity=P.number(s.intensity,'intensity',1,0,3)
  local burstSize=P.number(s.burst_size,'burst_size',math.min(w,h)*.22,0,math.min(w,h)*.45)
  local rope=P.color(s.rope_color,'#bca77d');local char=P.color(s.char_color,'#51453e')
  local fire=P.color(s.flame_color,'#ff8b35');local core=P.color(s.core_color,'#fff3ba')
  local sparkColor=P.color(s.spark_color,'#ffbe60');local textColor=P.color(s.text_color,t.muted)
  local timeScale=math.max(math.abs(ctx.time or 0),math.abs(ctx.global_time or 0),math.abs(s.at or .5),math.abs(elapsed))
  local snapped,distance
  for _,boundary in ipairs{burn,burn+fade}do
   local tolerance=8*2^-52*math.max(timeScale,math.abs(boundary))
   local delta=math.abs(elapsed-boundary)
   if delta<=tolerance and (distance==nil or delta<=distance)then snapped,distance=boundary,delta end
  end
  if snapped then elapsed=snapped end
  local u=P.clamp(elapsed/burn);local at=track:sample(u)
  local started=s.progress~=nil or (ctx.time or 0)>=(s.at or .5)-1e-9
  local active=started and elapsed<burn and intensity>0
  local scale=math.min(w,h)/360;local amount=active and math.min(1,intensity) or 0
  local life=fade>0 and P.clamp((elapsed-burn)/fade) or 1
  local bursting=started and elapsed>=burn and elapsed<burn+fade and burstSize>0
  local burstOpacity=bursting and (1-life)^2 or 0
  local v={sparks={},flames={},burst={}}
  v.charred={data=track,stroke=char,stroke_width=thickness*.7,trim_end=u,opacity=u>0 and 1 or 0}
  v.rope_edge={data=track,stroke=char,stroke_width=thickness+2,trim_start=u,opacity=u<1 and 1 or 0}
  v.rope={data=track,stroke=rope,stroke_width=thickness,trim_start=u,opacity=u<1 and 1 or 0}
  v.braid={data=track,stroke=core,stroke_width=math.max(.5,thickness*.28),stroke_dash_array='1.5 4',trim_start=u,opacity=u<1 and .28 or 0}
  local glowSize=thickness*(3.4+noise(seed,elapsed,7,9)*.6)*math.sqrt(intensity)
  v.glow={x=at.x-glowSize,y=at.y-glowSize,width=glowSize*2,height=glowSize*2,fill=fire,opacity=amount*.13}
  local emberSize=thickness*.65
  v.ember={x=at.x-emberSize,y=at.y-emberSize,width=emberSize*2,height=emberSize*2,fill=core,opacity=amount}
  for i=1,3 do
   local f=(4-i)/3;local size=thickness*(2.8+.45*noise(seed,elapsed,9+i,53+i))*f*math.sqrt(intensity)
   local lean=thickness*(.9*noise(seed,elapsed,2.8,103)+.3*noise(seed,elapsed,11,111+i))*f
   v.flames[i]={data=flame(at.x,at.y,size,lean),fill=i==3 and core or fire,opacity=amount*(i==1 and .6 or .94)}
  end
  for i=1,count do
   local period=.24+P.random(seed,i*13)*.34;local phase=P.random(seed,i*17)
   local clock=elapsed/period+phase;local cycle=math.floor(clock);local age=(clock-cycle)*period
   local born=elapsed-age;local enabled=started and elapsed<duration and born>=0 and born<burn and intensity>0
   local point=track:sample(P.clamp(born/burn));local angle=-pi/2+P.random(seed,i*83+cycle*19)*pi-pi/2
   local speed=(45+P.random(seed,i*41+cycle*23)*80)*scale*math.sqrt(intensity)
   local x=point.x+math.cos(angle)*speed*age;local y=point.y+math.sin(angle)*speed*age+55*scale*age*age
   local r=(.65+P.random(seed,i*29)*1.1)*scale
   local alpha=enabled and (1-age/period)^1.5*math.min(intensity,1) or 0
   v.sparks[i]={halo={x=x-r*3,y=y-r*3,width=r*6,height=r*6,fill=fire,opacity=alpha*.12},
    core={x=x-r,y=y-r,width=r*2,height=r*2,fill=sparkColor,opacity=alpha}}
  end
  local ringSize=burstSize*(.18+.82*math.sqrt(life))
  v.burst_ring={x=last.x-ringSize,y=last.y-ringSize,width=ringSize*2,height=ringSize*2,
   stroke=fire,stroke_width=math.max(.7,thickness*.4)*(1-life),opacity=burstOpacity*.6}
  for i=1,16 do
   local angle=tau*(i-1)/16+P.random(seed,i*71)*.22
   local reach=burstSize*(.24+.76*life)*(0.55+P.random(seed,i*79)*.45)
   local r=math.max(.3,thickness*.25*(1-life));local x=last.x+math.cos(angle)*reach;local y=last.y+math.sin(angle)*reach+burstSize*.2*life*life
   v.burst[i]={x=x-r,y=y-r,width=r*2,height=r*2,fill=i%3==0 and core or sparkColor,opacity=burstOpacity}
  end
  local show=P.boolean(s.show_label,'show_label',true)
  v.title=P.text(P.string(s.title,'title','BURNING FUSE'),w*.06,h*.055,w*.88,h*.09,t,
   {font_family=s.font_family or t.font_family,font_size=s.font_size or 16,font_weight=s.font_weight or 600,color=textColor})
  v.title.opacity=show and 1 or 0
  local status=not started and 'READY' or u<1 and ('BURNING  '..math.floor(u*100)..'%') or 'SPENT'
  v.status=P.text(status,w*.06,h*.87,w*.88,h*.08,t,{font_family=s.font_family or t.font_family,
   font_size=math.max(8,math.floor((s.font_size or 16)*.75)),font_weight=s.font_weight or 500,color=textColor,align='center'})
  v.status.opacity=show and 1 or 0;return v
 end,function(n,w,h,s)
  local function rope()return n:path{fill='#00000000',stroke_cap='round',stroke_join='round'}end
  local p={charred=rope(),rope_edge=rope(),rope=rope(),braid=rope(),glow=n:ellipse{},flames={},sparks={},burst={}}
  for i=1,3 do p.flames[i]=n:path{stroke_width=0}end
  p.ember=n:ellipse{}
  for i=1,(s.spark_count or 24)do p.sparks[i]={halo=n:ellipse{},core=n:ellipse{}}end
  p.burst_ring=n:ellipse{fill='#00000000'}
  for i=1,16 do p.burst[i]=n:ellipse{}end
  p.title=P.label(n,t);p.status=P.label(n,t);return p
 end,function(p,bind)
  for _,key in ipairs{'charred','rope_edge','rope','braid','glow','ember','burst_ring','title','status'}do bind(p[key],function(v)return v[key]end)end
  for i,node in ipairs(p.flames)do bind(node,function(v)return v.flames[i]end)end
  for i,pair in ipairs(p.sparks)do for _,key in ipairs{'halo','core'}do bind(pair[key],function(v)return v.sparks[i][key]end)end end
  for i,node in ipairs(p.burst)do bind(node,function(v)return v.burst[i]end)end
 end,{'path','spark_count'})
 c.layout.path_length=length;c.layout.start={x=first.x,y=first.y};c.layout.finish={x=last.x,y=last.y}
 return c
end)
end
