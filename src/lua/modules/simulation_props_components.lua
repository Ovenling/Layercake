
return function(M,H)
local P=require('layercake.motion_props_helpers')(M,H)
local pi=math.pi
local common={x=true,y=true,width=true,height=true,opacity=true,name=true,font_size=true,font_family=true,font_weight=true,
 at=true,duration=true,progress=true}
local function options(s,allowed)
 for key in pairs(s)do assert(common[key] or allowed[key],'unsupported simulation option: '..tostring(key))end
end
local function shade(color,factor)
 local rgb={};for i=4,8,2 do rgb[#rgb+1]=math.floor(P.clamp(tonumber(color:sub(i,i+1),16)*factor,0,255)+.5)end
 return ('#%s%02x%02x%02x'):format(color:sub(2,3),table.unpack(rgb))
end
local function tint(color,other,weight)
 local rgb={};for i=4,8,2 do rgb[#rgb+1]=math.floor(tonumber(color:sub(i,i+1),16)*(1-weight)+tonumber(other:sub(i,i+1),16)*weight+.5)end
 return ('#%s%02x%02x%02x'):format(color:sub(2,3),table.unpack(rgb))
end
local function text(s,t,value,x,y,w,h,color,scale,align,weight)
 return P.text(value,x,y,w,h,t,{font_family=s.font_family or t.font_family,
  font_size=math.max(8,math.floor((s.font_size or 16)*(scale or 1)+.5)),font_weight=weight or s.font_weight or 600,
  color=color,align=align or 'center'})
end
local function seed(s)return P.integer(s.seed,'seed',17,0,2147483646)end
local function palette(values,name,default,lo,hi)
 if values==nil then values=default end;P.array(values,name,lo,hi)
 local out={};for i,value in ipairs(values)do out[i]=P.color(value)end;return out
end

-- Object-space normals and tangent bases. Opposite d6 faces always sum to seven.
local faces={
 {n={0,0,1},u={1,0,0},v={0,1,0}}, {n={1,0,0},u={0,0,-1},v={0,1,0}},
 {n={0,1,0},u={1,0,0},v={0,0,-1}}, {n={0,-1,0},u={1,0,0},v={0,0,1}},
 {n={-1,0,0},u={0,0,1},v={0,1,0}}, {n={0,0,-1},u={-1,0,0},v={0,1,0}},
}
local pips={
 {{0,0}}, {{-.48,-.48},{.48,.48}}, {{-.48,-.48},{0,0},{.48,.48}},
 {{-.48,-.48},{.48,-.48},{-.48,.48},{.48,.48}},
 {{-.48,-.48},{.48,-.48},{0,0},{-.48,.48},{.48,.48}},
 {{-.48,-.48},{.48,-.48},{-.48,0},{.48,0},{-.48,.48},{.48,.48}},
}
local finalAngles={{0,0},{0,-pi/2},{pi/2,0},{-pi/2,0},{0,pi/2},{0,pi}}
local function rotation(ax,ay,az)
 local sx,cx,sy,cy,sz,cz=math.sin(ax),math.cos(ax),math.sin(ay),math.cos(ay),math.sin(az),math.cos(az)
 return function(x,y,z)
  y,z=y*cx-z*sx,y*sx+z*cx
  x,z=x*cy+z*sy,-x*sy+z*cy
  return x*cz-y*sz,x*sz+y*cz,z
 end
end
-- A chamfered cube has six square faces, twelve edge strips and eight corners.
-- These convex surfaces have disjoint projected interiors after back-face culling,
-- so they can remain native retained paths throughout every tumble.
local bevelInset=.84
local bevels={}
for axis=1,3 do
 local a,b=axis%3+1,(axis+1)%3+1
 for _,sa in ipairs{-1,1}do for _,sb in ipairs{-1,1}do
  local n={0,0,0};n[a],n[b]=sa/math.sqrt(2),sb/math.sqrt(2)
  local points={}
  for _,entry in ipairs{{-1,1,bevelInset},{1,1,bevelInset},{1,bevelInset,1},{-1,bevelInset,1}}do
   local v={0,0,0};v[axis]=entry[1]*bevelInset;v[a]=sa*entry[2];v[b]=sb*entry[3];points[#points+1]=v
  end
  bevels[#bevels+1]={n=n,points=points}
 end end
end
for _,x in ipairs{-1,1}do for _,y in ipairs{-1,1}do for _,z in ipairs{-1,1}do
 bevels[#bevels+1]={n={x/math.sqrt(3),y/math.sqrt(3),z/math.sqrt(3)},
  points={{x,y*bevelInset,z*bevelInset},{x*bevelInset,y,z*bevelInset},{x*bevelInset,y*bevelInset,z}}}
end end end
-- A flight is evaluated directly, with constant gravity and a restitution
-- impulse at each impact. Horizontal and angular momentum lose energy at the
-- same contacts, followed by finite ground friction. No playback integration.
local function dieMotion(p,size,strength,random,index)
 local drop=size*strength*(.8+.45*P.random(random,index*71+1))
 local rest=size/2
 -- The support function of the chamfered cube is bounded by this radius.
 -- Center height, unlike surface clearance, must not depend on its rotation.
 local maximumSupport=rest*math.sqrt(1+2*bevelInset*bevelInset)
 local height=drop+maximumSupport-rest
 local gravity=48*size*strength
 local velocity=-size*strength*(.15+.30*P.random(random,index*71+2))
 local restitution=.30+.15*P.random(random,index*71+3)
 local angularDamping=.52+.08*P.random(random,index*71+4)
 local horizontalDamping=.70+.08*P.random(random,index*71+5)
 local first=(velocity+math.sqrt(velocity*velocity+2*gravity*height))/gravity
 -- Finish the full tumble while every orientation is still clear of the
 -- table. The remaining descent reaches a flat face without changing height.
 local level=(velocity+math.sqrt(velocity*velocity+2*gravity*(drop-size*.015)))/gravity
 local segments={{at=0,duration=first,height=height,velocity=velocity,impact=0}}
 local at=first;local upward=(gravity*first-velocity)*restitution
 for impact=1,5 do
  local duration=2*upward/gravity
  segments[#segments+1]={at=at,duration=duration,height=0,velocity=upward,impact=impact}
  at=at+duration;upward=upward*restitution
 end
 local ground=at
 local function momentum(damping,time)
  local distance=0
  for _,segment in ipairs(segments)do
   distance=distance+P.clamp(time-segment.at,0,segment.duration)*damping^segment.impact
  end
  -- Velocity decays quadratically to zero while the die rolls on the table.
  local u=P.clamp((time-ground)/(1-ground))
  return distance+damping^6*(1-ground)*(u-u*u+u*u*u/3)
 end
 local bounce,flight,phase=0,0,0
 for _,segment in ipairs(segments)do
  if p>=segment.at and p<segment.at+segment.duration then
   local time=p-segment.at
   bounce=math.max(0,segment.height+segment.velocity*time-.5*gravity*time*time)
   flight=segment.impact;phase=time/segment.duration;break
  end
 end
 local angularRemaining=math.max(0,momentum(angularDamping,1)-momentum(angularDamping,p))
 local u=P.clamp((p-ground)/(1-ground))
 local rock=math.sin(u*pi*(3+P.random(random,index*71+6)))*(1-u)^3*.08
 return {height=rest+bounce,airborne=p<ground,launch_height=drop,max_clearance=height,
  travel=momentum(horizontalDamping,p)/momentum(horizontalDamping,1),
  angular_remaining=angularRemaining,rock=rock,first_tilt=(1-P.clamp(p/level))^2,
  rebound_tilt=flight>0 and bounce/rest or 0,rebound_phase=phase*pi*2+flight*.7}
end
local function dieTransform(result,motion,random,index,angle)
 local angles=finalAngles[result];local base=rotation(angles[1],angles[2],0)
 local remaining=motion.angular_remaining
 local yaw=pi/4+(P.random(random,index*23+3)-.5)*.72+(index%4)*pi/2
 local function direction(offset)return P.random(random,index*47+offset)<.5 and -1 or 1 end
 local tx=motion.first_tilt*pi*(1.2+P.random(random,index*23+1)*1.8)*direction(1)
 local ty=motion.first_tilt*pi*(1.4+P.random(random,index*23+2)*1.8)*direction(2)
 -- During a rebound, |tx|+|ty| <= .8 * clearance / halfSize.
 -- Even the enclosing sharp cube therefore stays above the table. These
 -- angles vanish at both contacts, keeping center and contact height continuous.
 tx=tx+motion.rebound_tilt*.45*math.sin(motion.rebound_phase)+motion.rock
 ty=ty+motion.rebound_tilt*.35*math.cos(motion.rebound_phase)+motion.rock*.67
 local spin=rotation(tx,ty,yaw+remaining*pi*(4+P.random(random,index*23+4)*5)*direction(3))
 local view=rotation(angle,0,0)
 local function model(x,y,z)return spin(base(x,y,z))end
 local function projected(x,y,z)return view(model(x,y,z))end
 return model,projected
end
local function facePoint(face,u,v,transform,scale,cx,cy)
 local n,a,b=face.n,face.u,face.v
 local x,y=transform(n[1]+a[1]*u+b[1]*v,n[2]+a[2]*u+b[2]*v,n[3]+a[3]*u+b[3]*v)
 return cx+x*scale,cy+y*scale
end
local function pipPath(face,spots,transform,scale,cx,cy,r,offset)
 local out={};local k=.5522847498307936
 for _,spot in ipairs(spots)do
  local u,v=spot[1],spot[2]+(offset or 0)
  local function point(a,b)return facePoint(face,a,b,transform,scale,cx,cy)end
  local x,y=point(u+r,v);out[#out+1]=('M %.10g %.10g'):format(x,y)
  local curves={{u+r,v+k*r,u+k*r,v+r,u,v+r},{u-k*r,v+r,u-r,v+k*r,u-r,v},
   {u-r,v-k*r,u-k*r,v-r,u,v-r},{u+k*r,v-r,u+r,v-k*r,u+r,v}}
  for _,curve in ipairs(curves)do
   local a,b=point(curve[1],curve[2]);local c,d=point(curve[3],curve[4]);local e,f=point(curve[5],curve[6])
   out[#out+1]=('C %.10g %.10g %.10g %.10g %.10g %.10g'):format(a,b,c,d,e,f)
  end;out[#out+1]='Z'
 end;return table.concat(out,' ')
end
local function results(s)
 local values=P.array(s.results==nil and {2,5,3} or s.results,'results',1,6)
 for _,value in ipairs(values)do P.integer(value,'die result',nil,1,6)end;return values
end
local restingSlots={
 {{.58,.52}},{{.35,.25},{.72,.72}},{{.27,.30},{.53,.80},{.78,.16}},
 {{.21,.25},{.45,.78},{.68,.16},{.82,.72}},
 {{.16,.25},{.45,.10},{.77,.18},{.31,.84},{.69,.79}},
 {{.13,.22},{.48,.10},{.82,.21},{.19,.84},{.54,.73},{.88,.88}},
}
local function tableBounds(w,h)return{x=w*.055,y=h*.07,width=w*.89,height=h*.84}end
local function maximumDieSize(w,h,count)
 return math.min(w/(count<=2 and 4.3 or count<=4 and 6 or 8.4),h*(count<=3 and .19 or count==4 and .17 or .145))
end
-- Collision trajectories are cached by physical inputs, never by playback time.
-- A horizontal disc encloses every rotation of the beveled cube. Using its
-- full 3D radius is conservative for dice at different heights, but guarantees
-- separation without changing the ballistic center or prescribed top face.
local diceTracks={}
local function diceTrack(w,h,count,size,strength,random,angle)
 local key=table.concat({w,h,count,size,strength,random,angle},':')
 for _,entry in ipairs(diceTracks)do if entry.key==key then return entry.track end end
 local surface=tableBounds(w,h);local radius=math.sqrt(3)*size/2+1
 local enclosing=size/2*math.sqrt(1+2*bevelInset*bevelInset)
 local diameter=2*enclosing+size*.002
 local reserve,top=radius,surface.y
 for i=1,count do
  local motion=dieMotion(0,size,strength,random,i)
  reserve=math.max(reserve,size*(1.23+.24*motion.max_clearance/size)*1.15/2+(radius+motion.launch_height)*.055)
  top=math.max(top,surface.y+radius+(radius+motion.launch_height)*math.sin(angle))
 end
 local left,right=surface.x+reserve,surface.x+surface.width-reserve
 local bottom=surface.y+surface.height-radius;local cosine=math.cos(angle)
 assert(right>left and bottom>top,'dice cannot fit on the table at this camera angle')
 local low,high=top/cosine,bottom/cosine
 local bodies={};local track={}
 -- Try the same broadly distributed random release first. Rejection applies
 -- to the whole arrangement so one unlucky early choice cannot trap the rest.
 local placed=false
 for attempt=0,47 do
  placed=true
  for i=1,count do
   local x=(P.random(random,41+attempt*313)+(i-1)*.618033988749895+(P.random(random,i*79+attempt*317)-.5)*.08)%1
   local y=(P.random(random,53+attempt*331)+(i-1)*.414213562373095+(P.random(random,i*83+attempt*337)-.5)*.08)%1
   x,y=left+(right-left)*x,low+(high-low)*y
   for j=1,i-1 do if (x-bodies[j].x)^2+(y-bodies[j].y)^2<diameter^2 then placed=false;break end end
   bodies[i]={x=x,y=y};if not placed then break end
  end
  if placed then break end
 end
 if not placed then
  -- A deterministic lattice handles dense minimum canvases without a random
  -- placement failure. Its shuffle and reflection still depend on the seed.
  local columns=math.min(count,math.floor((right-left)/diameter)+1)
  local rows=math.ceil(count/columns)
  assert(rows==1 or (high-low)/(rows-1)>=diameter,'dice collision envelopes cannot fit on the table')
  local offset=math.floor(P.random(random,701)*count)
  for i=1,count do
   local slot=(i-1+offset)%count;local col,row=slot%columns,math.floor(slot/columns)
   local fx=columns==1 and .5 or col/(columns-1);local fy=rows==1 and .5 or row/(rows-1)
   if P.random(random,709)<.5 then fx=1-fx end;if P.random(random,719)<.5 then fy=1-fy end
   bodies[i]={x=left+(right-left)*fx,y=low+(high-low)*fy}
  end
 end
 local steps=32;local previous={};local lastTravel={}
 for i,body in ipairs(bodies)do
  local slot=restingSlots[count][i]
  local fx=P.clamp(slot[1]+(P.random(random,i*23+5)-.5)*.045,.06,.94)
  local fy=P.clamp(slot[2]+(P.random(random,i*23+6)-.5)*.07,.05,.95)
  local delta=dieMotion(1/steps,size,strength,random,i).travel
  body.vx=(left+(right-left)*fx-body.x)*delta*steps
  body.vy=(low+(high-low)*fy-body.y)*delta*steps;previous[i]=delta;lastTravel[i]=delta
 end
 local function knot(time)
  local sample={time=time}
  for i,body in ipairs(bodies)do sample[i]={body.x,body.y}end
  track[#track+1]=sample
 end
 knot(0)
 for step=1,steps do
  local start=(step-1)/steps;local remaining=1/steps;local elapsed=0
  if step>1 then
   for i,body in ipairs(bodies)do
    local travel=dieMotion(step/steps,size,strength,random,i).travel
    local delta=travel-lastTravel[i];lastTravel[i]=travel
    local damping=previous[i]>1e-12 and delta/previous[i] or 0
    body.vx,body.vy=body.vx*damping,body.vy*damping;previous[i]=delta
   end
  end
  -- Exact time of impact for linear disc motion, including wall impacts.
  -- Recording each event is essential: interpolating only fixed-step endpoints
  -- would cut across the bounce and allow penetration between samples.
  for event=1,96 do
   local time,first,second,axis=remaining,nil,nil,nil
   for i,a in ipairs(bodies)do
    for _,wall in ipairs{{a.x,a.vx,left,right,1},{a.y,a.vy,low,high,2}}do
     local hit=wall[2]>1e-9 and (wall[4]-wall[1])/wall[2] or wall[2]<-1e-9 and (wall[3]-wall[1])/wall[2] or math.huge
     if hit>=-1e-10 and hit<time then time,first,second,axis=math.max(0,hit),i,nil,wall[5]end
    end
    for j=i+1,count do
     local b=bodies[j];local dx,dy=b.x-a.x,b.y-a.y;local vx,vy=b.vx-a.vx,b.vy-a.vy
     local closing=dx*vx+dy*vy;local speed=vx*vx+vy*vy
     local gap=dx*dx+dy*dy-diameter*diameter
     if closing<-1e-8 and speed>1e-12 then
      local discriminant=closing*closing-speed*gap
      if discriminant>=0 then
       local hit=math.max(0,(-closing-math.sqrt(discriminant))/speed)
       if hit<time then time,first,second,axis=hit,i,j,nil end
      end
     end
    end
   end
   for _,body in ipairs(bodies)do body.x=body.x+body.vx*time;body.y=body.y+body.vy*time end
   remaining=remaining-time;elapsed=elapsed+time
   if first then
    local a=bodies[first]
    if second then
     local b=bodies[second];local dx,dy=b.x-a.x,b.y-a.y;local length=math.sqrt(dx*dx+dy*dy)
     local nx,ny=dx/length,dy/length;local closing=(b.vx-a.vx)*nx+(b.vy-a.vy)*ny
     -- Equal masses with inelastic normal restitution; tangential momentum is
     -- retained. Heights and angular settling are independent of this impulse.
     local impulse=-.5*(1+.56)*closing
     a.vx,a.vy=a.vx-impulse*nx,a.vy-impulse*ny;b.vx,b.vy=b.vx+impulse*nx,b.vy+impulse*ny
    elseif axis==1 then a.vx=-a.vx*.56 else a.vy=-a.vy*.56 end
    knot(start+elapsed)
   else break end
   if remaining<1e-12 then break end
   assert(event<96,'dice collision solver exhausted its contact budget')
  end
  knot(step/steps)
 end
 table.insert(diceTracks,1,{key=key,track=track});if #diceTracks>8 then table.remove(diceTracks)end
 return track
end
local function trackPosition(track,p,index)
 local lo,hi=1,#track
 while lo<hi do local mid=math.floor((lo+hi+1)/2);if track[mid].time<=p then lo=mid else hi=mid-1 end end
 local a,b=track[lo],track[math.min(lo+1,#track)]
 local u=b.time>a.time and P.clamp((p-a.time)/(b.time-a.time)) or 0
 return a[index][1]+(b[index][1]-a[index][1])*u,a[index][2]+(b[index][2]-a[index][2])*u
end
local diceOptions={results=true,seed=true,die_size=true,die_color=true,colors=true,pip_color=true,edge_color=true,
 shadow_color=true,background_color=true,border_color=true,text_color=true,show_results=true,camera_angle=true,throw_strength=true}
H.named('dice_roll',function(parent,o,t)
 local c=P.build(parent,o,t,680,360,240,180,function(s,ctx,w,h,initial)
  options(s,diceOptions)
  local values,original=results(s),results(initial);assert(#values==#original,'dice count is fixed')
  local p=P.progress(s,ctx,4,.5);local random=seed(s)
  local angle=(90-P.number(s.camera_angle,'camera_angle',66,50,80))*pi/180
  local strength=P.number(s.throw_strength,'throw_strength',1,.25,1.5)
  local ink=P.color(s.pip_color,'#172234');local edge=P.color(s.edge_color,'#b7aa91')
  local face=P.color(s.die_color,'#f3e7cf');local colors=palette(s.colors,'colors',{},0,6)
  assert(s.colors==nil or #colors==#values,'colors must have one color per die')
  local v={dice={},tray=P.color(s.background_color,t.surface),border=P.color(s.border_color,t.border),
   shadow=P.color(s.shadow_color,t.shadow),text=P.color(s.text_color,t.foreground)}
  local show=P.boolean(s.show_results,'show_results',false)
  local size=P.number(s.die_size,'die_size',maximumDieSize(w,h,#values),8,maximumDieSize(w,h,#values))
  local scale=size/2;local surface=tableBounds(w,h)
  -- One fixed safe rectangle per die reserves its highest launch, every
  -- orientation, and the widest airborne shadow. Floor trajectories therefore
  -- stay independent of height: a falling die does not drag its shadow upward.
  local radius=math.sqrt(3)*scale+1
  local bottom=surface.y+surface.height-radius
  local track=#values>1 and diceTrack(w,h,#values,size,strength,random,angle) or nil
  local total=0
  for i,result in ipairs(values)do
   total=total+result
   local motion=dieMotion(p,size,strength,random,i)
   local model,transform=dieTransform(result,motion,random,i,angle)
   local _,_,zx=model(1,0,0);local _,_,zy=model(0,1,0);local _,_,zz=model(0,0,1)
   local support=scale*(bevelInset*(math.abs(zx)+math.abs(zy)+math.abs(zz))+(1-bevelInset)*math.max(math.abs(zx),math.abs(zy),math.abs(zz)))
   local height=motion.airborne and motion.height or support
   local bounce=math.max(0,height-support)
   local reserve=math.max(radius,size*(1.23+.24*motion.max_clearance/size)*1.15/2+(radius+motion.launch_height)*.055)
   local left,right=surface.x+reserve,surface.x+surface.width-reserve
   local top=surface.y+radius+(radius+motion.launch_height)*math.sin(angle)
   assert(right>left and bottom>top,'dice cannot fit on the table at this camera angle')
   local slot=restingSlots[#values][i]
   local finalX=P.clamp(slot[1]+(P.random(random,i*23+5)-.5)*.045,.06,.94)
   local finalY=P.clamp(slot[2]+(P.random(random,i*23+6)-.5)*.07,.05,.95)
   -- Seeded low-discrepancy positions distribute a group over the table without
   -- funneling the launch through an edge. The small independent jitter keeps
   -- rows and launch directions from lining up across seeds.
   local startX=(P.random(random,41)+(i-1)*.618033988749895+(P.random(random,i*79)-.5)*.08)%1
   local startY=(P.random(random,53)+(i-1)*.414213562373095+(P.random(random,i*83)-.5)*.08)%1
   local travel=motion.travel
   local tx=left+(right-left)*(startX+(finalX-startX)*travel)
   local ty=top+(bottom-top)*(startY+(finalY-startY)*travel)
   if track then tx,ty=trackPosition(track,p,i);ty=ty*math.cos(angle)end
   local cx,cy=tx,ty-height*math.sin(angle)
   local shadowWidth=size*(1.23+.24*bounce/size);local shadowHeight=size*(.64+.16*bounce/size)
   local shadowX,shadowY=tx+height*.055,ty+height*.025
   -- ty is already projected onto the table: world Y is ty / cos(angle).
   -- Restore that scale when computing camera depth for overlapping bodies.
   local die={faces={},bevels={},root={z_index=10+ty*math.tan(angle)+height*math.cos(angle)}}
   local function shadow(expand,opacity)
    return{x=shadowX-shadowWidth*expand/2,y=shadowY-shadowHeight*expand/2,
     width=shadowWidth*expand,height=shadowHeight*expand,fill=v.shadow,opacity=opacity}
   end
   die.shadow_soft=shadow(1.15,.09/(1+bounce/size));die.shadow=shadow(1,.19/(1+bounce/size))
   die.shadow_contact=shadow(.72,.25/(1+4*bounce/size))
   local baseColor=colors[i] or face
   local function lighting(nx,ny,nz)return P.clamp(.78+.22*nz-.18*ny-.12*nx,.47,1.06)end
   for value,definition in ipairs(faces)do
    local nx,ny,nz=transform(table.unpack(definition.n));local points={}
    for _,corner in ipairs{{-1,-1},{1,-1},{1,1},{-1,1}}do
     local x,y=facePoint(definition,corner[1]*bevelInset,corner[2]*bevelInset,transform,scale,cx,cy);points[#points+1]={x,y}
    end
    local opacity=nz>1e-8 and 1 or 0;local color=shade(baseColor,lighting(nx,ny,nz))
    die.faces[value]={face={data=P.path(points,true),fill=color,opacity=opacity},
     pip_rims={data=pipPath(definition,pips[value],transform,scale,cx,cy,.159),fill=shade(color,.53),opacity=opacity},
     pip_highlights={data=pipPath(definition,pips[value],transform,scale,cx,cy,.146,.019),fill=shade(color,1.10),opacity=opacity},
     pips={data=pipPath(definition,pips[value],transform,scale,cx,cy,.124,-.010),fill=ink,opacity=opacity}}
   end
   for j,definition in ipairs(bevels)do
    local nx,ny,nz=transform(table.unpack(definition.n));local points={}
    for _,point in ipairs(definition.points)do
     local x,y=transform(table.unpack(point));points[#points+1]={cx+x*scale,cy+y*scale}
    end
    die.bevels[j]={data=P.path(points,true),fill=shade(tint(baseColor,edge,.16),lighting(nx,ny,nz)),opacity=nz>1e-8 and 1 or 0}
   end
   die.label=text(s,t,p>=1 and tostring(result) or '·',tx-size*.24,ty+size*.50,size*.48,size*.25,v.text,.78)
   die.label.opacity=show and P.smooth((p-.88)/.12)*.85 or 0
   v.dice[i]=die
  end
  v.readout=text(s,t,p>=1 and ('TOTAL  ·  '..total) or 'ROLLING',w*.1,h*.935,w*.8,h*.045,v.text,.83)
  v.readout.opacity=show and 1 or 0;return v
 end,function(n,w,h,initial)
  local p={dice={}}
  p.table_edge=n:rectangle{x=w*.025,y=h*.045,width=w*.95,height=h*.90,radius=math.min(w,h)*.065,stroke_width=1}
  p.tray=n:rectangle{x=w*.025,y=h*.025,width=w*.95,height=h*.90,radius=math.min(w,h)*.065,stroke_width=1.3}
  p.rim=n:rectangle{x=w*.045,y=h*.05,width=w*.91,height=h*.85,radius=math.min(w,h)*.05,fill='#00000000',stroke_width=.7}
  -- All three shadow layers remain on the table beneath depth-sorted bodies.
  for i=1,#results(initial)do p.dice[i]={shadow_soft=n:ellipse{},shadow=n:ellipse{},shadow_contact=n:ellipse{}}end
  for _,die in ipairs(p.dice)do
   die.root=n:group{width=w,height=h};die.bevels={}
   for i=1,#bevels do die.bevels[i]=die.root:path{}end
   die.faces={}
   for i=1,6 do die.faces[i]={face=die.root:path{},pip_rims=die.root:path{},pip_highlights=die.root:path{},pips=die.root:path{}}end
   die.label=P.label(n,t);die.label:set{z_index=5000}
  end;p.readout=P.label(n,t);p.readout:set{z_index=5000};return p
 end,function(p,bind)
  bind(p.table_edge,function(v)return{fill=shade(v.tray,.62),stroke=shade(v.border,.7)}end)
  bind(p.tray,function(v)return{fill=v.tray,stroke=v.border}end)
  bind(p.rim,function(v)return{stroke=v.border,opacity=.45}end)
  for i,die in ipairs(p.dice)do
   bind(die.root,function(v)return v.dice[i].root end)
   for _,key in ipairs{'shadow_soft','shadow','shadow_contact'}do bind(die[key],function(v)return v.dice[i][key]end)end
   for j,bevel in ipairs(die.bevels)do bind(bevel,function(v)return v.dice[i].bevels[j]end)end
   for value,face in ipairs(die.faces)do
    for _,key in ipairs{'face','pip_rims','pip_highlights','pips'}do bind(face[key],function(v)return v.dice[i].faces[value][key]end)end
   end;bind(die.label,function(v)return v.dice[i].label end)
  end;bind(p.readout,function(v)return v.readout end)
 end)
 c.layout.table_bounds=tableBounds(c.layout.width,c.layout.height)
 c.layout.die_count=#c.parts.dice;c.layout.max_die_size=maximumDieSize(c.layout.width,c.layout.height,c.layout.die_count)
 return c
end)

local galtonOptions={rows=true,balls=true,seed=true,bias=true,drop_interval=true,ball_color=true,palette=true,
 peg_color=true,bin_color=true,border_color=true,text_color=true,background_color=true,show_counts=true,title=true}
local function boardGeometry(s,w,h)
 local rows=P.integer(s.rows,'rows',7,2,12);local count=P.integer(s.balls,'balls',36,1,96)
 local g={rows=rows,count=count,cx=w/2,spacing=w*.82/(rows+1),top=h*.20,bottom=h*.60,
  source=h*.125,bin_top=h*.70,floor=h*.88,pegs={},centers={}}
 g.row_gap=(g.bottom-g.top)/(rows-1);g.peg_radius=math.min(g.spacing*.09,g.row_gap*.11,7)
 for row=1,rows do
  g.pegs[row]={};for column=1,row do g.pegs[row][column]={x=g.cx+(column-1-(row-1)/2)*g.spacing,y=g.top+(row-1)*g.row_gap}end
 end
 for bin=1,rows+1 do g.centers[bin]=g.cx+(bin-1-rows/2)*g.spacing end;return g
end
local function boardRoutes(g,random,bias)
 local routes,counts={},{};for bin=1,g.rows+1 do counts[bin]=0 end
 for i=1,g.count do
  local route={positions={},rights=0};local value=1+math.floor(P.random(random,i*37)*2147483646)
  for row=1,g.rows do
   route.positions[row]=g.pegs[row][route.rights+1]
   -- A fresh deterministic stream per ball avoids repeated identical paths.
   value=(value*48271)%2147483647
   if value/2147483647<bias then route.rights=route.rights+1 end
  end
  route.bin=route.rights+1;counts[route.bin]=counts[route.bin]+1;route.rank=counts[route.bin];routes[i]=route
 end
 return routes,counts
end
local function pileGeometry(g,counts,h)
 local maximum=1;for _,count in ipairs(counts)do maximum=math.max(maximum,count)end
 local cap=math.min(g.spacing*.13,g.row_gap*.18,h*.012)
 local radius,columns=0,1;local width=g.spacing*.90;local height=g.floor-g.bin_top-4
 for cols=1,maximum do
  local r=math.min(cap,width/(cols*2.25+.5),height/(math.ceil(maximum/cols)*2.25+.5))
  if r>radius+1e-9 then radius,columns=r,cols end
 end
 return radius,columns,maximum
end
local function ballPosition(g,route,radius,columns,flight)
 local row=math.floor((route.rank-1)/columns);local column=(route.rank-1)%columns
 local finalX=g.centers[route.bin]+(column-(columns-1)/2)*radius*2.25
 local finalY=g.floor-radius-2-row*radius*2.25
 if flight>=1 then return finalX,finalY end
 if flight<=0 then return g.cx,g.source end
 local phase=flight*(g.rows+1)
 if phase<1 then
  return g.cx,g.source+(g.top-g.peg_radius-radius-g.source)*phase*phase
 end
 local segment=math.min(g.rows,math.floor(phase));local u=phase-segment
 local from=route.positions[segment];local nextPoint=route.positions[segment+1]
 local targetX=nextPoint and nextPoint.x or finalX
 local targetY=nextPoint and nextPoint.y-g.peg_radius-radius or finalY
 local startY=from.y-g.peg_radius-radius;local drop=targetY-startY
 if not nextPoint then
  -- Enter the chosen bin through its center before spreading into its pile.
  -- A direct line to an edge slot could cut through the final peg on full bins.
  local gateX,gateY=g.centers[route.bin],g.bin_top+radius*1.2
  if u>=.66 then
   local v=(u-.66)/.34
   return gateX+(finalX-gateX)*P.smooth(v),gateY+(finalY-gateY)*v*v
  end
  u=u/.66;targetX,targetY=gateX,gateY;drop=targetY-startY
 end
 -- A downward impact is followed by an upward deflection. The parabola begins
 -- above the peg and stays clear of it before hitting the next peg's crown.
 local arc=drop*.42
 return from.x+(targetX-from.x)*u,startY+drop*u-4*arc*u*(1-u)
end
H.named('galton_board',function(parent,o,t)
 local geometry
 local c=P.build(parent,o,t,640,480,320,320,function(s,ctx,w,h)
  options(s,galtonOptions);local g=boardGeometry(s,w,h);local random=seed(s)
  local bias=P.number(s.bias,'bias',.5,0,1);local elapsed,duration=P.elapsed(s,ctx,5.2,.5)
  local interval=P.number(s.drop_interval,'drop_interval',g.count>1 and duration*.60/(g.count-1) or 0,0,86400)
  local travel=duration-interval*(g.count-1)
  assert(travel>=.001 and travel>=duration*.08,'drop_interval leaves no time for all balls to reach the bins')
  local routes,counts=boardRoutes(g,random,bias);local radius,columns,maximum=pileGeometry(g,counts,h)
  local ballColor=P.color(s.ball_color,t.accent);local colors=palette(s.palette,'palette',{ballColor},1,16)
  local v={balls={},bins={},background=P.color(s.background_color,t.background),peg=P.color(s.peg_color,t.muted),
   bin=P.color(s.bin_color,t.accent),border=P.color(s.border_color,t.border),ink=P.color(s.text_color,t.foreground)}
  local show=P.boolean(s.show_counts,'show_counts',true)
  local landed={};for bin=1,g.rows+1 do landed[bin]=0 end;local collected=0
  for i,route in ipairs(routes)do
   local delay=(i-1)*interval;local flight=P.clamp((elapsed-delay)/travel)
   local x,y=ballPosition(g,route,radius,columns,flight)
   local visible=elapsed>=delay
   if flight>=1 then landed[route.bin]=landed[route.bin]+1;collected=collected+1 end
   v.balls[i]={x=x-radius,y=y-radius,width=radius*2,height=radius*2,fill=colors[(i-1)%#colors+1],
    opacity=visible and 1 or 0,stroke=shade(colors[(i-1)%#colors+1],.65),stroke_width=math.max(.35,radius*.10)}
  end
  for bin=1,g.rows+1 do
   local height=(g.floor-g.bin_top)*.82*landed[bin]/maximum
   local counter=text(s,t,tostring(landed[bin]),g.centers[bin]-g.spacing*.44,h*.895,g.spacing*.88,h*.065,v.ink,.8)
   counter.opacity=show and 1 or 0
   v.bins[bin]={fill={x=g.centers[bin]-g.spacing*.47,y=g.floor-height,width=g.spacing*.94,height=height,
    fill=v.bin,opacity=.13},count=counter}
  end
  v.title=text(s,t,P.string(s.title,'title','GALTON BOARD'),w*.07,h*.035,w*.50,h*.06,v.ink,.8,'left')
  v.status=text(s,t,('%d / %d collected'):format(collected,g.count),w*.56,h*.035,w*.37,h*.06,v.ink,.75,'right')
  v.status.opacity=show and 1 or 0;return v
 end,function(n,w,h,initial)
  local g=boardGeometry(initial,w,h);geometry=g;local p={pegs={},bins={},balls={},rails={}}
  p.frame=n:rectangle{x=w*.025,y=h*.02,width=w*.95,height=h*.96,radius=math.min(w,h)*.035,stroke_width=1}
  p.hopper=n:path{data=P.path({{g.cx-16,h*.088},{g.cx-8,g.source-5},{g.cx+8,g.source-5},{g.cx+16,h*.088}},false),
   fill='#00000000',stroke_width=2,stroke_cap='round',stroke_join='round'}
  for row,pegs in ipairs(g.pegs)do p.pegs[row]={};for column,peg in ipairs(pegs)do
   local r=g.peg_radius
   p.pegs[row][column]={shadow=n:ellipse{x=peg.x-r,y=peg.y-r+2,width=r*2,height=r*2,fill=t.shadow},
    body=n:ellipse{x=peg.x-r,y=peg.y-r,width=r*2,height=r*2},
    shine=n:ellipse{x=peg.x-r*.45,y=peg.y-r*.55,width=r*.65,height=r*.65,fill='#ffffff',opacity=.35}}
  end end
  for i,center in ipairs(g.centers)do p.bins[i]={fill=n:rectangle{radius=2},count=P.label(n,t)}end
  for i=0,g.rows+1 do
   local x=g.cx+(i-(g.rows+1)/2)*g.spacing
   p.rails[i+1]=n:path{data=P.path({{x,g.bin_top},{x,g.floor}},false),stroke_width=1.2,stroke_cap='round'}
  end
  p.floor=n:path{data=P.path({{g.centers[1]-g.spacing/2,g.floor},{g.centers[#g.centers]+g.spacing/2,g.floor}},false),stroke_width=1.5}
  for i=1,g.count do p.balls[i]=n:ellipse{}end
  p.title=P.label(n,t);p.status=P.label(n,t);return p
 end,function(p,bind)
  bind(p.frame,function(v)return{fill=v.background,stroke=v.border}end)
  bind(p.hopper,function(v)return{stroke=v.border}end)
  for _,row in ipairs(p.pegs)do for _,peg in ipairs(row)do bind(peg.body,function(v)return{fill=v.peg}end)end end
  for i,bin in ipairs(p.bins)do bind(bin.fill,function(v)return v.bins[i].fill end);bind(bin.count,function(v)return v.bins[i].count end)end
  for _,rail in ipairs(p.rails)do bind(rail,function(v)return{stroke=v.border}end)end
  bind(p.floor,function(v)return{stroke=v.border}end)
  for i,ball in ipairs(p.balls)do bind(ball,function(v)return v.balls[i]end)end
  bind(p.title,function(v)return v.title end);bind(p.status,function(v)return v.status end)
 end,{'rows','balls'})
 local g=geometry
 c.layout.rows=g.rows;c.layout.balls=g.count;c.layout.spacing=g.spacing;c.layout.peg_radius=g.peg_radius
 c.layout.peg_positions=g.pegs;c.layout.bin_centers=g.centers;return c
end)
end
