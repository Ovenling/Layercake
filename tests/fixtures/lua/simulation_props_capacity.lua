local M,C=Layercake,Layercake.components
local boards={}
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local demo=M.composition{width=1024,height=640,fps=60,duration_in_frames=480,setup=function(scene)
 for _,case in ipairs{{rows=12,bias=1,width=640,height=600,x=0},{rows=2,bias=0,width=320,height=320,x=680}}do
  local rows=case.rows
  local c=C.galton_board(scene,{x=case.x,width=case.width,height=case.height,rows=rows,balls=96,
   bias=case.bias,seed=73,drop_interval=0,duration=4,
   progress=M.state.derived(function(ctx)return rows/(rows+1)+math.max(0,math.min(1,ctx.time/4))/(rows+1)end)})
  boards[#boards+1]={component=c,rows=rows,target=case.bias==0 and 1 or rows+1,first=c.parts.balls[1]}
 end
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition)
 for _,entry in ipairs(boards)do
  local c=entry.component;assert(c.parts.balls[1]==entry.first and #c.parts.balls==96,'capacity animation changed ball identities')
  for _,ball in ipairs(c.parts.balls)do
   local r=get(ball,'width')/2;local x=get(ball,'x')+r;local y=get(ball,'y')+r
   assert(x-r>=0 and x+r<=c.layout.width and y-r>=0 and y+r<=c.layout.height,'capacity ball left the fixed canvas')
   for _,peg in ipairs(c.layout.peg_positions[entry.rows])do
    assert((x-peg.x)^2+(y-peg.y)^2>=(c.layout.peg_radius+r)^2-.01,'edge pile slot sent a ball through the last peg')
   end
   if frame>=240 then
    local center=c.layout.bin_centers[entry.target]
    assert(x-r>center-c.layout.spacing/2 and x+r<center+c.layout.spacing/2,'forced-bias ball settled in the wrong bin')
    assert(get(ball,'opacity')==1,'maximum population lost a settled ball')
   end
  end
  if frame>=240 then
   for index,bin in ipairs(c.parts.bins)do
    assert(tonumber(get(bin.count,'text'))==(index==entry.target and 96 or 0),'maximum bin count disagrees with the settled population')
   end
  end
 end
 return tree
end
return demo
