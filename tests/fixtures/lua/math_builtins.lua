-- Catch missing native registrations, incorrect scalar math, and accidental
-- replacement of Lua's existing math library or Layercake animation helpers.
local names={'clamp','prog','lerp','expo','expin','cubic','quart','spring',
  'snap','soft','pulse','f32','mul','add','hash','fract','beat','frame'}
for _,name in ipairs(names) do
  assert(type(math[name])=='function','missing built-in math.'..name)
  assert(debug.getinfo(math[name]).what=='C','math.'..name..' must execute natively')
end
local function near(value,want)
  assert(math.abs(value-want)<1e-9,('expected %.12g, got %.12g'):format(want,value))
end
assert(math.clamp==Layercake.math.clamp and math.lerp==Layercake.math.lerp)
assert(math.random~=Layercake.math.random)
near(math.sin(0),0); near(math.sqrt(9),3)
near(math.clamp(-1),0); near(math.clamp(2),1); near(math.clamp(-5,-2,3),-2)
near(math.prog(5,0,10),.5); near(math.prog(-1,0,10),0); near(math.prog(11,0,10),1)
near(math.prog(2,2,2),1); near(math.lerp(10,20,.25),12.5)
for _,name in ipairs({'expo','expin','cubic','quart'}) do
  near(math[name](-1),0); near(math[name](2),1)
end
near(math.expo(.5),.96875); near(math.expin(.5),.03125)
near(math.cubic(.25),.0625); near(math.cubic(.75),.9375); near(math.quart(.5),.9375)
near(math.spring(-1,4,0),0); near(math.spring(math.pi/2,4,0),2)
near(math.spring(.5,4,4),.26424111765711533)
near(math.spring(.5,4,8),.26424111765711533)
near(math.snap(0),0); near(math.soft(0),0)
near(math.snap(1,.454522),.9926418259282758)
near(math.soft(1,.454522),1.0185875499449408)
near(math.pulse(2,4),1); near(math.pulse(-.25,4),.049787068367863944)
near(math.fract(-.25),.75); near(math.fract(3.25),.25)
near(math.f32(16777217),16777216)
near(math.mul(16777217,1),16777216); near(math.add(16777216,1),16777216)
for _,seed in ipairs({-17,0,.5,1,3333}) do
  local value=math.hash(seed)
  assert(value>=0 and value<1 and value==math.hash(seed),'hash must be stable and in [0,1)')
end
near(math.beat(20,.5,2),36); near(math.beat(20),20)
near(math.frame(36,.5,2,60),1200); near(math.frame(.5,1,0,30),15)
for _,call in ipairs({
  function() math.clamp(1,2,1) end,
  function() math.prog(1,2,1) end,
  function() math.spring(1,0,1) end,
  function() math.spring(1,1,-1) end,
  function() math.snap(1,0) end,
  function() math.soft(1,-1) end,
  function() math.pulse(1,-1) end,
  function() math.beat(1,0) end,
  function() math.frame(1,1,0,0) end,
  function() math.hash(0/0) end,
}) do assert(not pcall(call),'invalid math parameters were accepted') end
assert(Layercake.animation.spring~=math.spring and Layercake.animation.pulse~=math.pulse)
near(Layercake.animation.spring(0),0); near(Layercake.animation.pulse(.1,1,.5),1)
return Layercake.composition {setup=function(scene)
  local dot=scene:rectangle {width=10,height=10}
  return function(ctx) dot:set {x=math.lerp(0,100,math.prog(ctx.frame,0,20))} end
end}
