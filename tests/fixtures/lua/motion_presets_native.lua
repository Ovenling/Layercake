local M=Layercake --[[@as Layercake.FixtureApi]]
local sample=M.animation._sample_motion
assert(type(sample)=='function','missing native motion preset sampler')
assert(debug.getinfo(sample).what=='C','motion preset formulas must execute natively')
local function resolve(value) return value end
local function compare(actual,want,path)
  assert(type(actual)==type(want),path..' type differs')
  if type(want)=='table' then
    for key,value in pairs(want) do compare(actual[key],value,path..'.'..key) end
    for key in pairs(actual) do assert(want[key]~=nil,path..' has unexpected '..key) end
  elseif type(want)=='number' then
    assert(math.abs(actual-want)<1e-9+math.abs(want)*1e-12,path..': '..actual..' ~= '..want)
  else assert(actual==want,path..' differs') end
end
return M.composition {setup=function(scene)
  local expected=require('motion_presets_expected')
  for i,case in ipairs(require('motion_presets_cases')) do
    compare(sample(case.family,case.name,case.p,case.elapsed,case.duration,case.period,
      case.curve,case.custom,case.width,case.height,resolve),expected[i],case.family..'.'..case.name..':'..i)
  end
  local function fails(message,fn)
    local ok,err=pcall(fn)
    assert(not ok and tostring(err):find(message,1,true),'wrong motion validation: '..tostring(err))
  end
  fails('unknown motion family',function() sample('unknown','fade',{},.5,1) end)
  fails('unknown motion preset',function() sample('entrance','unknown',{},.5,1) end)
  fails('finite',function() sample('entrance','fade',{},math.huge,1) end)
  fails('duration',function() sample('entrance','fade',{},.5,-1) end)
  fails('duration',function() sample('emphasis','pulse',{},0,0) end)
  fails('period',function() sample('loop','float',{},.5,nil,0) end)
  fails('finite',function() sample('entrance','slide',{x=math.huge},.5,1,nil,M.animation.easing.linear) end)
  fails('easing result',function() sample('entrance','fade',{},.5,1,nil,function() return 0/0 end) end)
  fails('callback failed',function() sample('entrance','fade',{},.5,1,nil,function() error('callback failed') end) end)
  fails('reveal width',function() sample('entrance','reveal',{},.5,1,nil,M.animation.easing.linear,nil,0,80,resolve) end)
  local calls=0
  compare(sample('loop','float',{},-.1,nil,nil),{offset={},factor={},absolute={}},'inactive loop')
  local function forbidden() calls=calls+1;error('endpoint called easing or bounds') end
  sample('entrance','reveal',{},1,1,nil,forbidden,nil,nil,nil,forbidden)
  sample('entrance','fade',{},0,1,nil,forbidden)
  sample('exit','fade',{},1,1,nil,forbidden)
  assert(calls==0,'exact endpoints must bypass custom easing and settled reveal bounds')
  scene:rectangle {width=1,height=1}
end}
