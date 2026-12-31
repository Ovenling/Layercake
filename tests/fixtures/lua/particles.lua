assert(debug.getinfo(Layercake.particles.particle_emitter).what == "C")
local function close(a,b) assert(math.abs(a-b)<1e-9, tostring(a).." ~= "..tostring(b)) end
local function equal(a,b)
  for k,v in pairs(a) do
    if type(v)=="table" then assert(type(b[k])=="table"); equal(v,b[k]) else assert(v==b[k]) end
  end
  for k in pairs(b) do assert(a[k]~=nil) end
end
for _, options in ipairs {
  {rate=0}, {rate=-1}, {lifetime=0}, {capacity=0}, {capacity=10001}, {capacity=1.5},
  {start=0/0}, {rate=math.huge}, {duration=-1}, {duration=math.huge}, {speed={3,2}},
  {speed={1}}, {scale=-1}, {fade_in=2}, {fade_out=-1}, {opacity={0,2}},
  {colors={}}, {colors={12}}, {seed={}}, {spread=-1}, {size=0}, {typo=1},
} do assert(not pcall(Layercake.particles.particle_emitter,options)) end
local options={seed="physics",start=1,duration=.5,rate=2,lifetime=2,capacity=3,
  x=5,y=6,direction=0,speed=10,rotation=20,spin=30,scale=1,end_scale=.5,
  opacity=.8,fade_in=0,fade_out=0,gravity_x=2,gravity_y=4,colors={"red"}}
local physics=Layercake.particles.particle_emitter(options)
assert(debug.getinfo(physics.sample).what == "C" and debug.getinfo(physics.update).what == "C")
options.colors[1]="blue"; options.speed=999
local p=physics:sample(2)[1]
assert(p.active and p.fill=="red"); close(p.x,16);close(p.y,8);close(p.rotation,50);close(p.scale,.75);close(p.opacity,.8)
assert(not physics:sample(1.5)[2].active) -- Emission end is exclusive.
assert(not physics:sample(3)[1].active) -- Lifetime end is exclusive.
assert(not physics:sample(.5)[1].active)
-- Exact decimal boundaries must not add an extra emission or keep a dead particle.
local decimal=Layercake.particles.particle_emitter{duration=.2,rate=10,lifetime=.2,capacity=3}
assert(decimal:sample(.3-1e-8)[2].active)
assert(not decimal:sample(.3)[2].active)
local short=Layercake.particles.particle_emitter{duration=.07,rate=100,lifetime=1,capacity=8}
assert(short:sample(.07)[7].active and not short:sample(.07)[8].active)
local delayed=Layercake.particles.particle_emitter{start=.1,rate=10,lifetime=1,capacity=4}
assert(not delayed:sample(.3-1e-8)[3].active)
assert(delayed:sample(.3)[3].active)
assert(Layercake.particles.particle_emitter{rate=100,lifetime=.07}:capacity()==8)
for _, time in ipairs{0/0,math.huge,1e100} do assert(not pcall(physics.sample,physics,time)) end
assert(not pcall(physics.update,physics,2,{}))
local overflow=Layercake.particles.particle_emitter{x=1e308,speed=1e308,direction=0,lifetime=4,rate=1,capacity=2}
assert(not pcall(overflow.sample,overflow,1))
assert(Layercake.particles.particle_emitter{duration=0}:sample(0)[1].active==false)
local capped=Layercake.particles.particle_emitter{rate=10,lifetime=100,capacity=2,fade_in=0,fade_out=0}
local late=capped:sample(100)
assert(#late==2 and late[1].id==999 and late[2].id==1000)
local first=physics:sample(2);physics:sample(0);equal(first,physics:sample(2))
local other=Layercake.particles.particle_emitter{seed="other",rate=10,lifetime=100,capacity=2}
assert(other:sample(100)[1].x~=late[1].x or other:sample(100)[1].y~=late[1].y)
-- Preserve the ad's prior keyed random values and analytic motion.
local colors={"#d7b46b","#82beb0","#f4f0e6"}
local ad=Layercake.particles.particle_emitter{seed="vicinae-flow",rate=22,lifetime=2,capacity=70,
  x=640,y=340,spread_x=380,spread_y=160,direction=-90,spread=40,speed={12,45},
  rotation={0,360},spin={-90,90},scale={.6,1.2},end_scale=.1,opacity={.75,1},
  fade_in=.2,fade_out=.6,colors=colors}
for _,frame in ipairs{0,1,60,90,119,120,190,240,269,90} do
  local values=ad:sample(frame/60)
  local last=math.floor(frame/(60/22))
  for i,p in ipairs(values) do
    local id=math.max(0,last-70+1)+i-1
    local age=frame-id*(60/22)
    local active=id<=last and age>=0 and age<120
    assert(p.id==id and p.active==active)
    if active then
      local seed="vicinae-flow:particle:"..id
      local function r(key,a,b) return a+(b-a)*Layercake.math.random(seed,key) end
      local seconds,progress=age/60,age/120
      local angle,speed=math.rad(-90+r("direction",-40,40)),r("speed",12,45)
      close(p.x,640+r("origin-x",-380,380)+math.cos(angle)*speed*seconds)
      close(p.y,340+r("origin-y",-160,160)+math.sin(angle)*speed*seconds)
      close(p.rotation,r("rotation",0,360)+r("spin",-90,90)*seconds)
      close(p.scale,r("scale",.6,1.2)*(1-.9*progress))
      close(p.opacity,r("opacity",.75,1)*math.min(Layercake.math.clamp(progress/.2),Layercake.math.clamp((1-progress)/.6)))
      assert(p.fill==colors[math.floor(Layercake.math.random(seed,"color")*3)+1])
    end
  end
end
return Layercake.composition {setup=function(scene)
  scene:particle_emitter{seed="root",start=1,rate=4,lifetime=1,capacity=8,fade_in=0,fade_out=0,speed=10,direction=0}
  local parent=scene:sequence{start=1,duration=3}
  local child=parent:sequence{start=.5,duration=1.5}
  child:particle_emitter{seed="nested",rate=2,lifetime=1,capacity=3,fade_in=0,fade_out=0,speed=10,direction=0}
  local late=scene:sequence{start=4,duration=1}
  late:particle_emitter{rate=10,lifetime=.1,capacity=2,fade_in=0,fade_out=0,x=42,speed=10,direction=0}
  local one={rate=1,duration=.001,capacity=1,lifetime=.1}
  local a,b=late:particle_emitter(one),late:particle_emitter(one)
  assert(a~=b and a.type=='Group' and b.type=='Group' and a.children[1]~=b.children[1])
  a:show(false)
  assert(not b._layercake_hidden)
end}
