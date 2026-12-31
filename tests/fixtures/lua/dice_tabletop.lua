local M,C=Layercake,Layercake.components
local samples,snapshots={},{}
local checkedSeed=false
local contactSeen=false
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function shadowCenter(die)
 return get(die.shadow,'x')+get(die.shadow,'width')/2,get(die.shadow,'y')+get(die.shadow,'height')/2
end
local function checkPath(part,bounds)
 if get(part,'opacity')<=0 then return end
 local values={};for n in get(part,'data'):gmatch('[%+%-]?%d*%.?%d+[eE]?[%+%-]?%d*')do values[#values+1]=tonumber(n)end
 for i=1,#values,2 do
  assert(values[i]>=bounds.x-.01 and values[i]<=bounds.x+bounds.width+.01 and
   values[i+1]>=bounds.y-.01 and values[i+1]<=bounds.y+bounds.height+.01,'projected die left the table surface')
 end
end
local function bodyCenter(die)
 local x,y,count=0,0,0
 for _,face in ipairs(die.faces)do
  for px,py in get(face.face,'data'):gmatch('[ML]%s+([%d%.eE%+%-]+)%s+([%d%.eE%+%-]+)')do
   x=x+tonumber(px);y=y+tonumber(py);count=count+1
  end
 end
 return x/count,y/count
end
local function centerHeight(die,camera)
 local _,cy=bodyCenter(die);local _,shadowY=shadowCenter(die)
 local angle=(90-camera)*math.pi/180
 return (shadowY-cy)/(math.sin(angle)+.025)
end
local function checkDepth(die,camera)
 -- Recover world height and floor Y from independently projected body/shadow
 -- centers. Sorting by screen Y, or using cos(angle) for floor depth, fails.
 local _,cy=bodyCenter(die);local _,shadowY=shadowCenter(die)
 local angle=(90-camera)*math.pi/180
 local height=(shadowY-cy)/(math.sin(angle)+.025)
 local floorY=shadowY-height*.025
 local expected=10+floorY*math.tan(angle)+height*math.cos(angle)
 assert(math.abs(get(die.root,'z_index')-expected)<.0001,'projected die depth does not match its world height and floor position')
end
-- Recover floor coordinates from the independently rendered body and shadows.
-- This radius encloses every vertex of the beveled native cube, even while
-- rotating; disjoint floor discs therefore imply disjoint bodies at all heights.
local function floorCenter(die,camera)
 local height=centerHeight(die,camera);local sx,sy=shadowCenter(die)
 return sx-height*.055,(sy-height*.025)/math.cos((90-camera)*math.pi/180)
end
local function checkPairs(c,camera)
 local diameter=c.layout.max_die_size*math.sqrt(1+2*.84^2)
 for i=1,#c.parts.dice do
  local ax,ay=floorCenter(c.parts.dice[i],camera)
  for j=i+1,#c.parts.dice do
   local bx,by=floorCenter(c.parts.dice[j],camera)
   assert((ax-bx)^2+(ay-by)^2>=(diameter-.001)^2,
    'rotating dice overlap: pair '..i..'/'..j..' distance '..math.sqrt((ax-bx)^2+(ay-by)^2)..' required '..diameter)
  end
 end
end
local function checkGround(die,camera,size)
 -- Reconstruct the projection basis from opposite cube faces. Each native
 -- face supplies its own actual vertices, so this catches penetration without
 -- reusing the production support-height or clearance formulas.
 local cx,cy=bodyCenter(die);local scale=size/2;local faceCenters={}
 for i,face in ipairs(die.faces)do
  local x,y,count=0,0,0
  for px,py in get(face.face,'data'):gmatch('[ML]%s+([%d%.eE%+%-]+)%s+([%d%.eE%+%-]+)')do
   x=x+tonumber(px);y=y+tonumber(py);count=count+1
  end
  faceCenters[i]={(x/count-cx)/scale,(y/count-cy)/scale}
 end
 local x={faceCenters[2][1],faceCenters[3][1],faceCenters[1][1]}
 local y={faceCenters[2][2],faceCenters[3][2],faceCenters[1][2]}
 local depth={x[2]*y[3]-x[3]*y[2],x[3]*y[1]-x[1]*y[3],x[1]*y[2]-x[2]*y[1]}
 local angle=(90-camera)*math.pi/180;local z={}
 for i=1,3 do z[i]=depth[i]*math.cos(angle)-y[i]*math.sin(angle)end
 local height=centerHeight(die,camera)
 for i,plane in ipairs{{3,1},{1,1},{2,1},{2,-1},{1,-1},{3,-1}}do
  local axis,sign=plane[1],plane[2];local a,b=axis%3+1,(axis+1)%3+1
  local determinant=x[a]*y[b]-x[b]*y[a]
  if math.abs(determinant)>.0001 then
   for px,py in get(die.faces[i].face,'data'):gmatch('[ML]%s+([%d%.eE%+%-]+)%s+([%d%.eE%+%-]+)')do
    local u=(tonumber(px)-cx)/scale-x[axis]*sign
    local v=(tonumber(py)-cy)/scale-y[axis]*sign
    local va=(u*y[b]-v*x[b])/determinant;local vb=(v*x[a]-u*y[a])/determinant
    local worldZ=height+scale*(z[axis]*sign+z[a]*va+z[b]*vb)
    assert(worldZ>=-.001,'native cube vertex penetrated the table: '..worldZ)
   end
  end
 end
end
local function topResult(die)
 local top,highest=0,math.huge
 for value,face in ipairs(die.faces)do
  if get(face.face,'opacity')>0 then
   local y,count=0,0
   for _,py in get(face.face,'data'):gmatch('[ML]%s+([%d%.eE%+%-]+)%s+([%d%.eE%+%-]+)')do y=y+tonumber(py);count=count+1 end
   if y/count<highest then top,highest=value,y/count end
   local _,count=get(face.pips,'data'):gsub('M','');assert(count==value,'projected die has the wrong pip count')
  end
 end
 return top
end
local function checkBounds(c)
 local tableBounds=c.layout.table_bounds
 assert(tableBounds,'dice layout must expose the table surface bounds')
 for _,die in ipairs(c.parts.dice)do
  for _,part in ipairs{die.shadow,die.shadow_soft,die.shadow_contact}do
   assert(get(part,'x')>=tableBounds.x-.01 and get(part,'y')>=tableBounds.y-.01 and
    get(part,'x')+get(part,'width')<=tableBounds.x+tableBounds.width+.01 and
    get(part,'y')+get(part,'height')<=tableBounds.y+tableBounds.height+.01,'die shadow left the table')
  end
  for _,entry in ipairs(die.faces)do
   for _,part in ipairs{entry.face,entry.pip_rims,entry.pip_highlights,entry.pips}do
    checkPath(part,tableBounds)
   end
  end
  for _,bevel in ipairs(die.bevels)do assert(bevel.type=='Path','dice bevel must use native geometry');checkPath(bevel,tableBounds)end
 end
end
local function snapshot(c)
 local out={}
 for _,die in ipairs(c.parts.dice)do
  local x,y=shadowCenter(die);out[#out+1]=x;out[#out+1]=y;out[#out+1]=get(die.root,'z_index')
  for _,face in ipairs(die.faces)do out[#out+1]=get(face.face,'data');out[#out+1]=get(face.pips,'data')end
 end
 return table.concat(out,'|')
end
local demo=M.composition{width=960,height=540,fps=60,duration_in_frames=480,
 inputs={case=M.inputs.enum{choices={'default','minimum','single','two','three','four','five','occlusion','collision'},default='default'},
  seed=M.inputs.number{default=31},count=M.inputs.number{default=6},camera=M.inputs.number{default=50},strength=M.inputs.number{default=1.5}},setup=function(scene,inputs)
 local cases={
  default={width=680,height=360,results={1,2,3,4,5,6},seed=31},
  occlusion={width=680,height=360,results={1,2,3,4,5,6},seed=41,camera_angle=50,throw_strength=1.5},
  minimum={width=240,height=180,results={6,5,4,3,2,1},seed=99,camera_angle=50,throw_strength=1.5},
  two={width=240,height=180,results={2,6},seed=17,camera_angle=50,throw_strength=1.5},
  three={width=240,height=180,results={3,4,1},seed=31,camera_angle=50,throw_strength=1.5},
  four={width=240,height=180,results={2,1,6,4},seed=99,camera_angle=80},
  five={width=240,height=180,results={1,4,2,6,5},seed=31,camera_angle=50,throw_strength=1.5},
  single={width=240,height=180,results={4},seed=7,camera_angle=80,throw_strength=.25},
 }
 if inputs.case=='collision'then
  local chosen={};for i=1,inputs.count do chosen[i]=i end
  cases.collision={width=240,height=180,results=chosen,seed=inputs.seed,camera_angle=inputs.camera,throw_strength=inputs.strength}
 end
 for _,o in ipairs{cases[inputs.case]}do
  o.at=0;o.duration=4;local c=C.dice_roll(scene,o);local positions={}
  for i,die in ipairs(c.parts.dice)do local x,y=shadowCenter(die);positions[i]={x,y}end
  samples[#samples+1]={component=c,start=positions,results=o.results,seed=o.seed,camera=o.camera_angle or 66}
 end
 local c=samples[1].component
 -- These native shadows encode the falling clearance independently of the
 -- displayed orientation. A release starts above the table and accelerates down.
 local function clearance(die)
  local size=c.layout.max_die_size
  return size/4*(.25/get(die.shadow_contact,'opacity')-1)
 end
 for _,die in ipairs(c.parts.dice)do
  assert(clearance(die)>c.layout.max_die_size*.15,'die must begin above the tabletop')
  assert(get(die.label,'opacity')==0,'dice must not display result captions by default')
 end
 if inputs.case=='single'then
  for _,seed in ipairs{99,7}do
   local falls={};local step=.01
   for _,progress in ipairs{0,step,step*2,step*3}do
    c:set_state{seed=seed,throw_strength=1,progress=progress}
    falls[#falls+1]=centerHeight(c.parts.dice[1],80)
   end
   assert(falls[2]<falls[1] and falls[3]<falls[2],'actual die center must immediately fall: seed '..seed)
   local a=falls[1]-2*falls[2]+falls[3]
   local b=falls[2]-2*falls[3]+falls[4]
   assert(a<-.0001*c.layout.max_die_size and math.abs(a-b)<.00001,'actual airborne center must have constant downward acceleration: seed '..seed)
   local gravity=-a/(step*step)
   local velocity=(falls[2]-falls[1]+.5*gravity*step*step)/step
   local rest=c.layout.max_die_size/2
   local impact=(velocity+math.sqrt(velocity*velocity+2*gravity*(falls[1]-rest)))/gravity
   c:set_state{progress=impact}
   assert(math.abs(centerHeight(c.parts.dice[1],80)-rest)<.0001,'ballistic center did not reach its contact height: '..centerHeight(c.parts.dice[1],80)..' / '..rest..' at '..impact)
   local epsilon=.005;c:set_state{progress=impact+epsilon}
   local first=centerHeight(c.parts.dice[1],80)-rest;c:set_state{progress=impact+2*epsilon}
   local second=centerHeight(c.parts.dice[1],80)-rest
   local rebound=(first+.5*gravity*epsilon*epsilon)/epsilon
   assert(rebound>0 and rebound<gravity*impact-velocity,'impact must lose center-of-mass energy through restitution')
   assert(math.abs(second-(rebound*2*epsilon-.5*gravity*(2*epsilon)^2))<.0001,'rebounding center changed gravity')
  end
  c:set_state{seed=7,throw_strength=.25}
 end
 if #c.parts.dice>=5 then
  local minX,maxX=math.huge,-math.huge
  for _,position in ipairs(samples[1].start)do minX=math.min(minX,position[1]);maxX=math.max(maxX,position[1])end
  assert(maxX-minX>c.layout.width*.35,'seeded dice starts are still concentrated at one edge')
 end
 samples[1].clock=M.state.derived(function(ctx)return math.max(0,math.min(1,ctx.time/4))end)
 c:set_state{progress=samples[1].clock}
 local before=snapshot(c);local first=c.parts.dice[1].root
 for _,patch in ipairs{{camera_angle=49},{camera_angle=81},{throw_strength=0},{throw_strength=1.6}}do
  assert(not pcall(function()c:set_state(patch)end),'dice accepted an invalid tabletop camera or throw')
  assert(snapshot(c)==before and first==c.parts.dice[1].root,'invalid tabletop state changed retained dice')
 end
 for _,bad in ipairs{{camera_angle=0/0},{throw_strength=math.huge}}do
  local count=#scene.children;assert(not pcall(function()C.dice_roll(scene,bad)end),'invalid tabletop construction accepted')
  assert(#scene.children==count,'invalid tabletop construction allocated nodes')
 end
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition);local out={}
 if inputs.case=='occlusion'then
  local entry=samples[1];local c=entry.component
  local diameter=c.layout.max_die_size*math.sqrt(1+2*.84^2)
  for i=1,#c.parts.dice do
   local ax,ay=floorCenter(c.parts.dice[i],entry.camera)
   for j=i+1,#c.parts.dice do
    local bx,by=floorCenter(c.parts.dice[j],entry.camera)
    if (ax-bx)^2+(ay-by)^2<(diameter+c.layout.max_die_size*.12)^2 then contactSeen=true end
   end
  end
  if frame>=240 then assert(contactSeen,'collision regression did not exercise any close die contacts')end
 end
 if inputs.case=='collision' and frame>0 and frame<240 then
  -- Probe between display frames as well as on them, then restore the local
  -- clock. This exercises continuous contact paths and seeking independently
  -- of the cadence at which the native host requests frames.
  local entry=samples[1];local c=entry.component
  for _,offset in ipairs{.51}do
   c:set_state{progress=math.min(1,(frame+offset)/240)}
   checkPairs(c,entry.camera);checkBounds(c)
   for _,die in ipairs(c.parts.dice)do checkGround(die,entry.camera,c.layout.max_die_size)end
  end
  c:set_state{progress=entry.clock}
 end
 if frame>=240 and not checkedSeed then
  local c=samples[1].component;local before=snapshot(c)
  c:set_state{seed=113};assert(snapshot(c)~=before,'different seeds produced identical tabletop throws')
  c:set_state{seed=samples[1].seed};assert(snapshot(c)==before,'restoring the seed did not restore the tabletop throw')
  checkedSeed=true
 end
 for _,entry in ipairs(samples)do
  local c=entry.component;checkBounds(c);checkPairs(c,entry.camera);out[#out+1]=snapshot(c)
  for _,die in ipairs(c.parts.dice)do
   checkDepth(die,entry.camera);checkGround(die,entry.camera,c.layout.max_die_size)
   assert(get(die.label,'opacity')==0,'result captions became visible')
  end
  if frame>=240 then
   local minY,maxY=math.huge,-math.huge;local movement=0
   for i,die in ipairs(c.parts.dice)do
    assert(topResult(die)==entry.results[i],'requested result did not settle on the visible top face')
    local x,y=shadowCenter(die);minY=math.min(minY,y);maxY=math.max(maxY,y)
    movement=movement+math.sqrt((x-entry.start[i][1])^2+(y-entry.start[i][2])^2)
   end
   assert(movement/#c.parts.dice>c.layout.width*.02,'falling dice lost all horizontal momentum')
   if #c.parts.dice>1 and inputs.case~='collision'then assert(maxY-minY>c.layout.height*.10,'settled dice form a gallery row instead of a table scatter')end
  end
 end
 local state=table.concat(out,'//')
 if snapshots[frame]then assert(state==snapshots[frame],'tabletop dice changed after reverse or repeated seeking')else snapshots[frame]=state end
 return tree
end
return demo
