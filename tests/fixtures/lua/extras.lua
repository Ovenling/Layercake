local lc=Layercake
assert(debug.getinfo(lc.utils.truthy).what=="C" and debug.getinfo(lc.utils.slice).what=="C")
assert(not lc.utils.truthy(nil) and not lc.utils.truthy(false) and not lc.utils.truthy(0) and not lc.utils.truthy(-0.0) and not lc.utils.truthy(""))
for _,value in ipairs{true,1,-1,"0","false",{},function()end,0/0} do assert(lc.utils.truthy(value)) end
local item={};local input={10,false,item,40}
local part=lc.utils.slice(input,1,3)
assert(#part==2 and part[1]==false and part[2]==item and #input==4)
assert(#lc.utils.slice(input,0)==4 and #lc.utils.slice(input,0,false)==4)
assert(#lc.utils.slice(input,3,1)==0 and #lc.utils.slice(input,4,8)==0)
local sparse=lc.utils.slice({[1]=10,[3]=30},0,3)
assert(#sparse==2 and sparse[1]==10 and sparse[2]==30)
assert(#lc.utils.slice(input,-2,1)==1)
assert(not pcall(lc.utils.slice,input,0,100001))
assert(not pcall(lc.utils.slice,input,.5,2))
for _,fn in ipairs{lc.text.format_number,lc.text.counter,lc.math.noise,lc.animation.shake}do assert(debug.getinfo(fn).what=="C")end
assert(lc.text.format_number(1234567)=="1,234,567")
assert(lc.text.format_number(-1234.5,{decimals=2})=="-1,234.50")
assert(lc.text.format_number(999.999,{decimals=2})=="1,000.00")
assert(lc.text.format_number(2.5)=="3" and lc.text.format_number(-2.5)=="-3")
assert(lc.text.format_number(-.0001,{decimals=2})=="0.00")
assert(lc.text.format_number(1234.5,{decimals=2,grouping=false})=="1234.50")
assert(lc.text.format_number(1234.5,{decimals=2,group_separator=" ",decimal_separator=",",suffix=" €"})=="1 234,50 €")
assert(lc.text.format_number(.1234,{percent=true,decimals=1})=="12.3%")
assert(lc.text.format_number(12,{prefix="$",decimals=2})=="$12.00")
assert(lc.text.format_number(.5,{percent=true,suffix=" percent"})=="50 percent")
local count={start=1,duration=2,from=100,to=2100,easing="linear",decimals=1}
assert(lc.text.counter(0,count)=="100.0" and lc.text.counter(2,count)=="1,100.0" and lc.text.counter(4,count)=="2,100.0")
lc.text.counter(4,count);assert(lc.text.counter(2,count)=="1,100.0")
assert(lc.text.counter(1,{start=1,duration=0,to=42})=="42")
assert(lc.text.counter(.9,{start=1,duration=0,to=42})=="0")
assert(lc.text.counter(.5,{to=100,easing=function(p)return p*p end})=="25")
for _,bad in ipairs{{decimals=-1},{decimals=13},{decimals=.5},{grouping=1}}do assert(not pcall(lc.text.format_number,1,bad))end
assert(not pcall(lc.text.format_number,math.huge));assert(not pcall(lc.text.format_number,1e308,{percent=true}))
assert(not pcall(lc.text.counter,1,{duration=-1}));assert(not pcall(lc.text.counter,1,{easing="missing"}))
local settings={seed="motion",frequency=2,octaves=3}
local sample=lc.math.noise(.37,settings)
lc.math.noise(999,settings);assert(lc.math.noise(.37,settings)==sample)
assert(lc.math.noise(.37,{seed="other",frequency=2,octaves=3})~=sample)
for i=-100,100 do
 local t=i/100
 local n=lc.math.noise(t,settings);assert(n>=-1 and n<=1)
 assert(math.abs(n-lc.math.noise(t+1e-5,settings))<.001)
end
-- Smooth through both positive and negative lattice boundaries.
for _,t in ipairs{-1,0,1}do assert(math.abs(lc.math.noise(t-1e-5)-lc.math.noise(t+1e-5))<1e-8)end
local shake={seed="impact",start=1,duration=2,amplitude=20,rotation=4,fade_in=.1,decay=2}
for _,t in ipairs{0,1,3,100}do local p=lc.animation.shake(t,shake);assert(p.x==0 and p.y==0 and p.rotation==0)end
local original=lc.animation.shake(1.25,shake)
assert(original.x~=original.y)
lc.animation.shake(2.5,shake);local again=lc.animation.shake(1.25,shake)
assert(original.x==again.x and original.y==again.y and original.rotation==again.rotation)
for i=0,199 do
 local t=1+i/100;local p=lc.animation.shake(t,shake)
 local bound=math.min(1,(t-1)/.1)*(1-(t-1)/2)^2
 assert(math.abs(p.x)<=20*bound+1e-12 and math.abs(p.y)<=20*bound+1e-12 and math.abs(p.rotation)<=4*bound+1e-12)
end
for _,bad in ipairs{{frequency=0},{octaves=9},{octaves=1.5},{persistence=2},{lacunarity=.5},{seed=12}}do assert(not pcall(lc.math.noise,1,bad))end
assert(not pcall(lc.math.noise,1e100))
assert(not pcall(lc.animation.shake,1,{duration=0}));assert(not pcall(lc.animation.shake,1,{amplitude=-1}))
return lc.composition{setup=function(scene)
 local group=scene:group{}
 local label=group:text{}
 return function(ctx)group:set(lc.animation.shake(ctx.time,{duration=4}));label:set{text=lc.text.counter(ctx.time,count)}end
end}
