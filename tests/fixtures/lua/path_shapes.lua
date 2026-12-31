local M=Layercake --[[@as Layercake.FixtureApi]]
local function rect(x,y,w,h)
 return M.path():move_to(x,y):line_to(x+w,y):line_to(x+w,y+h):line_to(x,y+h):close()
end
local function near(a,b) assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b)) end
local p=rect(10,20,100,80)
local b=p:bounds();near(b.x,10);near(b.y,20);near(b.width,100);near(b.height,80)
assert(p:contains_rect(11,21,98,78))
assert(not p:contains_rect(0,0,20,30))
local holed=p:subtracted(rect(40,40,30,30))
assert(not holed:contains_rect(20,30,80,60),'interior holes must be checked, not just rectangle corners')
assert(holed:contains_rect(12,22,20,70))
local united=p:united(rect(200,20,20,80))
assert(united:contains_rect(202,22,16,76))
assert(not united:contains_rect(120,22,70,70),'union must not fill the bounding-box gap')
local notch=p:subtracted(rect(45,20,20,40))
assert(not notch:contains_rect(20,30,80,60),'concave cuts must survive containment checks')
local moved=p:transformed{x=20,y=30,anchor_x=60,anchor_y=60,rotation=90,scale_x=2,scale_y=.5}
b=moved:bounds();near(b.x,60);near(b.y,-10);near(b.width,40);near(b.height,200)
assert(not holed:transformed{x=10}:contains_rect(30,30,80,60),'transforms must preserve holes')
b=p:bounds();near(b.x,10);near(b.width,100)
local svg=M._path_from_svg('M 0 0 H 100 V 100 H 0 Z M 30 30 H 70 V 70 H 30 Z')
assert(svg:contains_rect(5,5,10,10) and not svg:contains_rect(10,10,80,80))
assert(not pcall(M._path_from_svg,'not a path'))
local clipped=p:clip_rect(50,0,100,50)
b=clipped:bounds();near(b.x,50);near(b.y,20);near(b.width,60);near(b.height,30)
near(p:clip_rect(0,0,0,0):length(),0)
assert(not pcall(p.clip_rect,p,0,0,-1,2))
assert(not pcall(p.contains_rect,p,0,0,1,0/0))
assert(not pcall(p.transformed,p,{rotation=math.huge}))
local line=M.path():move_to(30,40):line_to(50,60)
local projected=line:rotate_x(60,10,20,400,5,-3):sample(0)
local c,s=math.cos(math.pi/3),math.sin(math.pi/3)
local d=1-((40-20)*s+5*c-3)/400
near(projected.x,10+(30-10)/d);near(projected.y,20+((40-20)*c-5*s)/d)
local unchanged=line:rotate_x(0,10,20,400,5,-5):sample(0)
near(unchanged.x,30);near(unchanged.y,40)
for _,t in ipairs{0,.25,.5,.75,1} do
 local old=line:rotate_x(30,10,20,400):sample(t)
 local zero=line:rotate_x(30,10,20,400,0,0):sample(t)
 near(old.x,zero.x);near(old.y,zero.y)
end
assert(not pcall(line.rotate_x,line,90,10,20,10,1,0),'projection through the camera plane must be rejected')
return M.composition{width=320,height=240,fps=30,duration_in_frames=240,setup=function(scene)
 scene:path{data=holed,fill='#ffffff'}
end}
