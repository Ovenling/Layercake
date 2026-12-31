
return function(M,H)
local A=require('layercake.animated_props_helpers')(M,H)
local pi,tau=math.pi,2*math.pi
-- Presets supply artwork, not a currency or casino-specific valuation system.
local chipPalette={[1]='#e8e3d5',[5]='#df7279',[10]='#5799c9',[25]='#78abc8',[50]='#d79558',
 [100]='#d5b56f',[500]='#a18acf',[1000]='#d9cb65',[5000]='#65b6a3',[10000]='#da94b6'}
local stackDefaults={{id='one',count=3,value=1},{id='five',count=5,value=5},{id='twentyfive',count=4,value=25},
 {id='hundred',count=6,value=100},{id='fivehundred',count=3,value=500}}
local function chipColor(record)return A.color(record.color,chipPalette[record.value]or'#8a99b3')end
local function chipLabel(record)
 if record.label~=nil then return A.string(record.label,'chip label')end
 if record.value>=1000 and record.value%1000==0 then return ('%gK'):format(record.value/1000)end
 return ('%g'):format(record.value)
end
local function chipInk(color)
 local r,g,b=tonumber(color:sub(4,5),16),tonumber(color:sub(6,7),16),tonumber(color:sub(8,9),16)
 return .2126*r+.7152*g+.0722*b>170 and '#233347' or '#fff7e6'
end
local chipOptions={stacks=true,mode=true,from=true,to=true,transfer_count=true,spread=true,stagger=true,seed=true,edge_color=true,stripe_color=true,text_color=true}
local function stacks(s)
 local records=A.records(s.stacks,'stacks',stackDefaults,1,5);local count=0
 for _,r in ipairs(records)do
  A.fields(r,{id=true,count=true,value=true,color=true,label=true},'stack');count=count+A.integer(r.count,'chip count',nil,0,12)
  A.number(r.value,'chip value',nil,0,1000000);chipColor(r);chipLabel(r)
 end;assert(count>=1 and count<=48,'total chip count must be 1 to 48');return records,count
end
local function chipPlan(s,w,h)
 local records,count=stacks(s);local mode=A.choice(s.mode,'mode','stack',{stack=true,transfer=true,scatter=true})
 local from=A.integer(s.from,'from',1,1,#records);local to=A.integer(s.to,'to',math.min(2,#records),1,#records)
 local transfer=A.integer(s.transfer_count,'transfer_count',2,1,12)
 if mode=='transfer'then assert(from~=to,'transfer needs different source and destination');assert(transfer<=records[from].count,'transfer_count exceeds source stack')end
 local d=math.min(w/(#records+1)*.67,h*.27);local thick=d*.095;local baseline=h*.75;local seed=A.seed(s);local spread=A.number(s.spread,'spread',1,0,1)
 local out={};local index=0
 for stack,r in ipairs(records)do for level=1,r.count do
  index=index+1;local x=w*stack/(#records+1)-d/2;local y=baseline-(level-1)*thick;local tx,ty=x,y
  local moving=mode=='transfer' and stack==from and level>r.count-transfer
  if moving then tx=w*to/(#records+1)-d/2;ty=baseline-(records[to].count+level-(r.count-transfer)-1)*thick end
  local rotation=0
  if mode=='scatter'then
   tx=x+(w*(.10+A.random(seed,index*37)*.80)-d/2-x)*spread
   ty=y+(h*(.23+A.random(seed,index*41)*.54)-y)*spread
   rotation=(A.random(seed,index*43)-.5)*70*spread
  end
  out[index]={id=r.id..':'..level,x=x,y=y,tx=tx,ty=ty,moving=moving,level=level,stack=stack,color=chipColor(r),label=chipLabel(r),rotation=rotation}
 end end
 return out,d,thick,mode,#records
end
H.named('poker_chip_stacks',function(parent,o,t)
 local text=A.text_cache(t)
 local c=A.build(parent,o,t,640,400,240,200,function(s,ctx,w,h)
  A.options(s,chipOptions,'poker_chip_stacks');local elapsed,duration=A.elapsed(s,ctx,6,.5);local plan,d,thick,mode=chipPlan(s,w,h)
  local stagger=A.number(s.stagger,'stagger',math.min(.12,duration*.3/math.max(1,#plan-1)),0,.5)
  assert(stagger*math.max(0,#plan-1)<=duration*.6+1e-9,'chip stagger must fit the duration')
  local edge=A.color(s.edge_color,'#26384a');local stripe=A.color(s.stripe_color,'#f4ead5');local ink=s.text_color~=nil and A.color(s.text_color)or nil
  local v={chips={},shadows={}};local eh=d*.31
  for i,p in ipairs(plan)do
   local delay=(i-1)*stagger;local u=A.smooth((elapsed-delay)/math.max(.000001,duration-delay));local x,y,rotation=p.x,p.y,0;local alpha=1
   if mode=='stack'then
    y=p.y-h*.48*(1-u);alpha=A.clamp((elapsed-delay)/math.max(.000001,duration*.08));rotation=(1-u)*-13
   elseif mode=='transfer' and p.moving then
    local flight=A.smooth((elapsed-duration*.2-delay*.3)/math.max(.000001,duration*.6-delay*.3))
    x=p.x+(p.tx-p.x)*flight;y=p.y+(p.ty-p.y)*flight-h*.30*math.sin(pi*flight);rotation=math.sin(pi*flight)*12
   elseif mode=='scatter'then x=p.x+(p.tx-p.x)*u;y=p.y+(p.ty-p.y)*u-h*.12*math.sin(pi*u);rotation=p.rotation*u end
   local side=('M 0 %g C 0 %g %g %g %g %g L %g %g C %g %g 0 %g 0 %g Z'):format(eh/2,-eh*.17,d,-eh*.17,d,eh/2,d,eh/2+thick,d,eh*1.17+thick,eh*1.17+thick,eh/2+thick)
   local q={root={x=x,y=y,width=d,height=eh+thick,anchor_x=d/2,anchor_y=eh/2,rotation=rotation,opacity=alpha,z_index=mode=='scatter' and y or h-y},
    side={data=side,fill=A.shade(p.color,.60),stroke=edge,stroke_width=math.max(.4,d*.006)},
    face={x=0,y=0,width=d,height=eh,fill=p.color,stroke=A.shade(p.color,1.25),stroke_width=math.max(.7,d*.015)},
    ring={x=d*.13,y=eh*.13,width=d*.74,height=eh*.74,fill='#00000000',stroke=stripe,stroke_width=math.max(.5,d*.012),opacity=.75},stripes={}}
   for j=1,6 do local a=tau*(j-1)/6
    q.stripes[j]={data=A.path{{d/2+math.cos(a)*d*.38,eh/2+math.sin(a)*eh*.38},{d/2+math.cos(a)*d*.49,eh/2+math.sin(a)*eh*.49}},stroke=stripe,stroke_width=d*.055}
   end
   q.label=text(s,p.label,d*.25,eh*.12,d*.50,eh*.75,ink or chipInk(p.color),s.font_size or d*.15)
   v.chips[i]=q;v.shadows[i]={x=x-d*.04,y=h*.80,width=d*1.08,height=d*.15,fill=edge,opacity=alpha*.12}
  end;return v
 end,function(n,w,h,s)
  local plan=chipPlan(s,w,h);local p={chips={},shadows={}}
  for i=1,#plan do p.shadows[i]=n:ellipse{}end
  for i,record in ipairs(plan)do
   local q={id=record.id,root=n:group{},stripes={}};p.chips[i]=q;q.side=A.node_path(q.root);q.face=q.root:ellipse{};q.ring=q.root:ellipse{}
   for j=1,6 do q.stripes[j]=A.node_path(q.root)end;q.label=A.label(q.root,t)
  end;return p
 end,function(p,bind)
  for i,n in ipairs(p.shadows)do bind(n,function(v)return v.shadows[i]end)end
  for i,q in ipairs(p.chips)do
   A.bind(q,bind,{'root','side','face','ring','label'},function(v)return v.chips[i]end)
   for j,n in ipairs(q.stripes)do bind(n,function(v)return v.chips[i].stripes[j]end)end
  end
 end,{'stacks','mode','from','to','transfer_count'})
 local plan,_,_,_,count=chipPlan(H.R.resolve(o),c.layout.width,c.layout.height);c.layout.chip_count=#plan;c.layout.stack_count=count;c.layout.initial_destinations={}
 for i,p in ipairs(plan)do c.layout.initial_destinations[i]={x=p.tx,y=p.ty}end;return c
end)

local balloonOptions={balloons=true,inflate_duration=true,bob=true,string_color=true,text_color=true,seed=true}
local function balloons(s,duration,inflate)
 local defaults={{id='coral',color='#ef8295',message='JOY',inflate_at=0},{id='blue',color='#7abbe0',message='UP',inflate_at=duration*.04,pop_at=duration*.72},{id='gold',color='#edc975',message='!',inflate_at=duration*.08}}
 local records=A.records(s.balloons,'balloons',defaults,1,8)
 for _,r in ipairs(records)do
  A.fields(r,{id=true,color=true,message=true,inflate_at=true,pop_at=true},'balloon');A.color(r.color,'#ef8295');A.string(r.message,'balloon message','')
  local at=A.number(r.inflate_at,'inflate_at',0,0,duration);assert(at+inflate<=duration+1e-9,'balloon inflation must fit duration')
  if r.pop_at~=nil then local pop=A.number(r.pop_at,'pop_at',nil,0,duration);assert(pop>=at+inflate,'balloon must inflate before popping')end
 end;return records
end
H.named('balloon_cluster',function(parent,o,t)
 local text=A.text_cache(t)
 local c=A.build(parent,o,t,640,400,240,200,function(s,ctx,w,h)
  A.options(s,balloonOptions,'balloon_cluster');local elapsed,duration=A.elapsed(s,ctx,6,.5)
  local inflate=A.number(s.inflate_duration,'inflate_duration',math.min(.8,duration*.14),0,duration);assert(inflate>0,'inflate_duration must be positive')
  local records=balloons(s,duration,inflate);local bob=A.number(s.bob,'bob',1,0,2);local seed=A.seed(s)
  local stringColor=A.color(s.string_color,'#a7b7ca');local ink=A.color(s.text_color,'#fffaf1');local v={balloons={}}
  local d=math.min(w*.77/#records,h*.36)
  for i,record in ipairs(records)do
   local phase=A.random(seed,i*23)*tau;local x=w*(.12+.76*(i-.5)/#records)+math.sin(elapsed*1.05+phase)*w*.012*bob
   local y=h*(.33+A.random(seed,i*29)*.11)+math.sin(elapsed*.82+phase)*h*.018*bob
   local u=A.smooth((elapsed-(record.inflate_at or 0))/inflate);local age=record.pop_at and elapsed-record.pop_at or -1
   local pop=age>=0 and A.clamp(age/.12)or 0;local alpha=1-pop;local color=A.color(record.color,'#ef8295')
   local scale=math.max(.00001,u*(1-pop*.20));local q={root={x=x,y=y,width=d,height=d*1.3,anchor_x=0,anchor_y=0,scale_x=scale,scale_y=scale,opacity=u>0 and 1 or 0},
    body={x=-d/2,y=-d*.65,width=d,height=d*1.25,fill=color,opacity=alpha},
    shine={x=-d*.29,y=-d*.43,width=d*.16,height=d*.40,rotation=23,fill='#ffffff',opacity=alpha*.35},
    knot={data=A.path({{0,d*.55},{-d*.06,d*.67},{d*.06,d*.67}},true),fill=A.shade(color,.80),opacity=alpha},
    string={data=('M %g %g C %g %g %g %g %g %g'):format(x,y+d*.65*u,x+math.sin(elapsed+phase)*w*.05,y+d*.9,w*.45,h*.83,w*.5,h*.94),stroke=stringColor,stroke_width=math.max(.7,h*.003),opacity=u*alpha*.8},fragments={}}
   q.message=text(s,A.string(record.message,'balloon message',''),-d*.40,-d*.18,d*.80,d*.32,ink,s.font_size or d*.20);q.message.opacity=alpha
   for j=1,8 do
    local a=tau*(j-1)/8+phase;local life=age>=0 and A.clamp(age/.45)or 0;local distance=d*(.25+.9*life)
    local xx,yy=x+math.cos(a)*distance,y+math.sin(a)*distance+life*life*d*.25;local r=d*.065*(1-life)
    q.fragments[j]={data=A.path({{xx-r,yy},{xx,yy-r*.7},{xx+r,yy+r*.6}},true),fill=color,opacity=age>=0 and (1-life)^2 or 0}
   end;v.balloons[i]=q
  end;return v
 end,function(n,w,h,s)
  local duration=s.duration or 6;local records=balloons(s,duration,s.inflate_duration or math.min(.8,duration*.14));local p={balloons={}}
  for i,r in ipairs(records)do
   local q={id=r.id,string=A.node_path(n),root=n:group{},fragments={}};p.balloons[i]=q
   q.body=q.root:ellipse{};q.shine=q.root:ellipse{};q.knot=A.node_path(q.root);q.message=A.label(q.root,t)
   for j=1,8 do q.fragments[j]=A.node_path(n)end
  end;return p
 end,function(p,bind)
  for i,q in ipairs(p.balloons)do
   A.bind(q,bind,{'root','body','shine','knot','string','message'},function(v)return v.balloons[i]end)
   for j,n in ipairs(q.fragments)do bind(n,function(v)return v.balloons[i].fragments[j]end)end
  end
 end,{'balloons'})
 c.layout.balloon_count=#c.parts.balloons;return c
end)

local hornOptions={direction=true,messages=true,wave_count=true,burst_duration=true,wave_rate=true,shake=true,body_color=true,horn_color=true,handle_color=true,wave_color=true,text_color=true}
local function messages(s,duration,burst)
 local a=A.schedule(s.messages,'messages',{{id='hey',at=0,text='HEY!'},{id='listen',at=duration*.33,text='LISTEN'},{id='go',at=duration*.66,text='LET’S GO'}},duration,{id=true,at=true,text=true},1,12)
 for _,r in ipairs(a)do A.string(r.text,'message text','');assert(r.at+burst<=duration+1e-9,'message burst must fit duration')end;return a
end
H.named('megaphone',function(parent,o,t)
 local text=A.text_cache(t)
 local c=A.build(parent,o,t,640,400,240,200,function(s,ctx,w,h)
  A.options(s,hornOptions,'megaphone');local elapsed,duration=A.elapsed(s,ctx,6,.5)
  local burst=A.number(s.burst_duration,'burst_duration',math.min(.9,duration*.15),0,duration);assert(burst>0,'burst_duration must be positive')
  local records=messages(s,duration,burst);local count=A.integer(s.wave_count,'wave_count',5,1,12)
  local rate=A.number(s.wave_rate,'wave_rate',2,.1,8);local shake=A.number(s.shake,'shake',.5,0,1)
  local body=A.color(s.body_color,'#e1ab68');local horn=A.color(s.horn_color,'#f2d5a0');local handle=A.color(s.handle_color,'#667f9d')
  local wave=A.color(s.wave_color,'#85cfdf');local ink=A.color(s.text_color,t.foreground)
  local direction=A.choice(s.direction,'direction','right',{right=true,left=true});local sign=direction=='right' and 1 or -1
  local activeAge,energy=nil,0;local v={waves={},messages={}};local alphas={}
  local boundaries={};for _,r in ipairs(records)do boundaries[#boundaries+1]=r.at;boundaries[#boundaries+1]=r.at+burst end
  elapsed=A.snap(elapsed,boundaries,s,ctx)
  for i,r in ipairs(records)do
   local age=elapsed-r.at;local u=age/burst;local alpha=age>=0 and age<burst and A.smooth(u/.12)*(1-A.smooth((u-.70)/.30))or 0
   if age>=0 and age<burst then activeAge=age;energy=math.max(energy,alpha)end
   alphas[i]=alpha
  end
  local size=math.min(w*.32,h*.60);local mx,my=w*(sign==1 and .28 or .72),h*.50
  local bx=mx-sign*energy*shake*size*.025;local rotation=sign*energy*shake*math.sin(elapsed*37)*2.1
  v.body={x=bx,y=my,width=size,height=size,anchor_x=0,anchor_y=0,scale_x=sign,rotation=rotation}
  -- Reflect the horn, never the letters. Both placements track the mouth's
  -- optical center through its tiny recoil, without a separate text bounce.
  local mouthY=my+sign*size*.285*math.sin(rotation*pi/180)
  local near=bx+sign*size*.51;local tx=sign==1 and near or w*.06
  local tw=sign==1 and w*.94-near or near-w*.06;local th=h*.28
  for i,r in ipairs(records)do
   v.messages[i]=text(s,A.string(r.text,'message text',''),tx,mouthY-th/2,tw,th,ink,s.font_size or math.min(w*.095,h*.17),sign==1 and 'left' or 'right')
   v.messages[i].opacity=alphas[i]
  end
  v.handle={data=A.path({{-size*.21,size*.04},{-size*.03,size*.05},{-size*.07,size*.48},{-size*.26,size*.48}},true),fill=handle,stroke=A.shade(handle,.65),stroke_width=math.max(.7,size*.012)}
  v.rear={x=-size*.45,y=-size*.15,width=size*.36,height=size*.30,radius=size*.09,fill=A.shade(body,.75)}
  v.horn={data=('M %g %g Q %g %g %g %g L %g %g Q %g %g %g %g Z'):format(-size*.23,-size*.16,size*.02,-size*.12,size*.27,-size*.43,size*.27,size*.43,size*.02,size*.12,-size*.23,size*.16),fill=body,stroke=A.shade(body,.75),stroke_width=math.max(1,size*.012)}
  v.rim={x=size*.12,y=-size*.44,width=size*.31,height=size*.88,fill=horn,stroke=A.shade(horn,.65),stroke_width=math.max(1,size*.025)}
  v.mouth={x=size*.185,y=-size*.34,width=size*.20,height=size*.68,fill=A.shade(horn,.55),stroke=A.shade(horn,.85),stroke_width=math.max(.6,size*.012)}
  v.button={x=-size*.19,y=size*.19,width=size*.10,height=size*.10,radius=size*.025,fill=A.shade(body,1.15)}
  local reach=math.min(w*.48,h*.62)
  for i=1,count do
   local age=activeAge or 0;local delay=(i-1)/(count*rate);local phase=((age-delay)*rate)%1
   local r=reach*(.14+.86*phase)
   v.waves[i]={data=A.arc(bx+sign*size*.30,my,r,sign==1 and -.60 or pi-.60,sign==1 and .60 or pi+.60),stroke=wave,stroke_width=math.max(1.0,size*.022)*(1-phase*.6),opacity=activeAge and age>=delay and energy*(1-phase)*.35 or 0}
  end;return v
 end,function(n,w,h,s)
  local duration=s.duration or 6;local a=messages(s,duration,s.burst_duration or math.min(.9,duration*.15));local p={body=n:group{},waves={},messages={}}
  p.handle=A.node_path(p.body);p.rear=p.body:rectangle{};p.horn=A.node_path(p.body);p.rim=p.body:ellipse{};p.mouth=p.body:ellipse{};p.button=p.body:rectangle{}
  for i=1,(s.wave_count or 5)do p.waves[i]=A.node_path(n)end
  for i=1,#a do p.messages[i]=A.label(n,t)end;return p
 end,function(p,bind)
  A.bind(p,bind,{'body','handle','rear','horn','rim','mouth','button'})
  for i,n in ipairs(p.waves)do bind(n,function(v)return v.waves[i]end)end
  for i,n in ipairs(p.messages)do bind(n,function(v)return v.messages[i]end)end
 end,{'messages','wave_count'})
 c.layout.message_count=#c.parts.messages;return c
end)
end
