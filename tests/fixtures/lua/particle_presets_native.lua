local M=Layercake --[[@as Layercake.FixtureApi]]
assert(type(M.particles._sample_preset)=='function','missing native particle preset sampler')
assert(debug.getinfo(M.particles._sample_preset).what=='C','particle preset math must execute natively')
local circle='M -.5 0 C -.5 -.276142 -.276142 -.5 0 -.5 C .276142 -.5 .5 -.276142 .5 0 C .5 .276142 .276142 .5 0 .5 C -.276142 .5 -.5 .276142 -.5 0 Z'
local particleDefaults={confetti={count=72,size=6,lifetime=2.8},sparks={count=48,size=3,lifetime=.8},
  dust={count=36,size=3,lifetime=2.8},snow={count=64,size=4,lifetime=4},
  trails={count=40,size=12,lifetime=.8},burst={count=48,size=7,lifetime=1.2},
  smoke={count=32,size=44,lifetime=3},custom={}}
local palettes={confetti={'#FFCF66','#FD7EA6','#78DACC','#9AABFF'},sparks={'#FFF2B4','#FFCB65','#F58B4C'},
  dust={'#E9DDBE','#CBDADB'},snow={'#FFFFFF','#CBE8FF'},trails={'#78DACC','#93A9FF'},burst={'#FFCF66','#FD7EA6','#78DACC'},
  smoke={'#A8AFB9','#CDD2D8'}}
local cases={}
for _,name in ipairs{'confetti','sparks','dust','snow','trails','burst','smoke'} do
  for _,time in ipairs{0,.01,.5,1.2,3.9,4} do
    cases[#cases+1]={name=name,time=time,p={count=4,seed='fixed:seed',size=6,lifetime=1.2,
      colors={'#FF0000','#00FF00','#0000FF'}}}
  end
end
cases[#cases+1]={name='trails',time=2,p={count=4,seed=8.5,size=9,lifetime=.8,
  path=M.path():move_to(0,20):cubic_to(10,80,100,-40,120,30)}}
cases[#cases+1]={name='confetti',time=.5,p={count=4,seed=8,size=8,lifetime=2,speed=0,spread=0,gravity=-40}}
cases[#cases+1]={name='smoke',time=.5,p={count=4,seed='unicode-猫\0seed',size=30,lifetime=2,speed=20,spread=0,turbulence=0,density=.5}}

local expected=require('particle_presets_expected')
local function sample(name,p,time,duration,width,height,capacity)
  local colors=p.colors or palettes[name];local gradients
  if name=='smoke' then
    gradients={};for i,color in ipairs(colors) do gradients[i]=M.particles._smoke_gradient(color) end
  end
  return M.particles._sample_preset(name,p,time,duration,width,height,capacity,particleDefaults[name],circle,colors,gradients)
end
return M.composition {setup=function(scene)
  for i,case in ipairs(cases) do
    local values=sample(case.name,case.p,case.time,4,200,100,5)
    assert(#values==5,'native sampler changed the bounded pool')
    for j,value in ipairs(values) do
      local want=expected[(i-1)*5+j]
      for key,v in pairs(want) do
        if type(v)=='number' then
          assert(type(value[key])=='number' and math.abs(value[key]-v)<1e-9+math.abs(v)*1e-12,
            case.name..' '..case.time..' '..j..' '..key..': '..tostring(value[key])..' ~= '..v)
        else assert(value[key]==v,case.name..' paint/default differs: '..key) end
      end
      for key in pairs(value) do assert(want[key]~=nil,'unexpected sampler output '..key) end
    end
  end
  for _,case in ipairs{
    {'unknown',{count=4},1,4,200,100,5,'unknown particle preset'},
    {'burst',{count=4},0/0,4,200,100,5,'must be finite'},
    {'burst',{count=4},1,-1,200,100,5,'duration or capacity'},
    {'burst',{count=4},1,4,0,100,5,'field dimensions'},
    {'burst',{count=4},1,4,200,100,1.5,'duration or capacity'},
    {'burst',{count=6},1,4,200,100,5,'count is out of range'},
    {'burst',{count=4,lifetime=0},1,4,200,100,5,'lifetime is out of range'},
    {'burst',{count=4,speed=math.huge},1,4,200,100,5,'must be finite'},
    {'burst',{count=4,colors={}},1,4,200,100,5,'colors must have'},
    {'trails',{count=4,path={}},1,4,200,100,5,'Layercake.Path'},
  } do
    local ok,err=pcall(sample,table.unpack(case,1,7))
    assert(not ok and tostring(err):find(case[8],1,true),'wrong particle validation: '..tostring(err))
  end
  scene:rectangle {width=1,height=1}
end}
