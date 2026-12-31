local lc=Layercake
local function near(a,b)assert(math.abs(a-b)<1e-9,tostring(a).." ~= "..tostring(b))end
for _,fn in pairs(lc.layout)do assert(debug.getinfo(fn).what=="C")end
local items={{width=20,height=10},{width=40,height=20},{width=30,height=15}}
local boxes,bounds=lc.layout.stack(items,{direction="row",gap=5,padding=10,align="center"})
near(bounds.width,120);near(bounds.height,40)
near(boxes[1].x,10);near(boxes[1].y,15);near(boxes[2].x,35);near(boxes[3].x,80)
assert(items[1].x==nil and items[2].width==40)
local column=lc.layout.stack(items,{gap=2,width=100,align="end"})
near(column[1].x,80);near(column[2].y,12);near(column[3].y,34)
local distributed=lc.layout.distribute(items,{direction="row",width=190})
near(distributed[1].x,0);near(distributed[2].x,70);near(distributed[3].x,160)
local around=lc.layout.distribute({{width=10,height=10},{width=10,height=10}},
 {direction="row",width=100,justify="space_around"})
near(around[1].x,20);near(around[2].x,70)
local evenly=lc.layout.distribute({{width=10},{width=10}},{direction="row",width=110,justify="space_evenly"})
near(evenly[1].x,30);near(evenly[2].x,70)
local one=lc.layout.distribute({{width=20}},{direction="row",width=100})
near(one[1].x,0)
local grid=lc.layout.grid(items,{columns=2,width=120,height=80,gap=10,align_x="center",align_y="end"})
near(grid[1].x,17.5);near(grid[1].y,25);near(grid[2].x,72.5);near(grid[3].y,65)
local fixed=lc.layout.grid({{width=20,height=10}},{columns=3,width=120,align_x="stretch"})
near(fixed[1].width,40)
local stretched=lc.layout.grid(items,{columns=2,width=100,height=100,align_x="stretch",align_y="stretch"})
near(stretched[1].width,50);near(stretched[3].height,50)
local aligned=lc.layout.align(items,{x=10,y=20,width=100,height=80,padding=10,align_x="end",align_y="center"})
near(aligned[1].x,80);near(aligned[1].y,55);near(aligned[2].x,60)
local zero=lc.layout.stack({{width=0,height=0}},{width=100,align="stretch"})
near(zero[1].width,100);near(zero[1].height,0)
for _,name in ipairs{'grid','stack','align','distribute'}do
 local fn=lc.layout[name]
 local opts=fn==lc.layout.distribute and {height=100}or{}
 local empty=fn({},opts);assert(#empty==0)
 assert(not pcall(fn,{{width=-1}},opts))
 assert(not pcall(fn,{{width=math.huge}},opts))
 assert(not pcall(fn,items,{padding=-1}))
end
assert(not pcall(lc.layout.grid,items,{columns=1.5}))
assert(not pcall(lc.layout.grid,items,{columns=2,width=1,gap=10}))
assert(not pcall(lc.layout.stack,items,{align="typo"}))
assert(not pcall(lc.layout.align,items,{width=5,padding=10}))
assert(not pcall(lc.layout.distribute,items,{}))
-- Repeated passes use sizes, not prior positions, and do not accumulate offsets.
return lc.composition{setup=function(scene)
 local group=scene:group{}
 for i=1,3 do group:rectangle{width=i*10,height=10,fill="#ff0000"}end
 return function(ctx)
  group:layout("distribute",{direction="row",width=120+ctx.frame,gap=5})
 end
end}
