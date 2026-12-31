local M=Layercake
for _,case in ipairs{
  {function() return false end,'property table'},
  {function() return {x=math.huge} end,'finite'},
  {function() return {opacity=2} end,'out of range'},
  {function() return {scale=-1} end,'out of range'},
  {function() return {typo=0} end,'unknown custom sample property'},
  {function() return {image_index=1} end,'out of range'},
} do
  local bad=M.composition {width=100,height=80,fps=60,duration_in_frames=120,setup=function(scene)
    scene:particles {width=100,height=80,style=M.particles.custom {count=1,emission='burst',sample=case[1]}}
  end}
  local metadata={width=100,height=80,fps=60,durationInFrames=120}
  local ok,err=pcall(bad.render,30,{},metadata)
  assert(not ok and tostring(err):find(case[2],1,true),tostring(err))
  assert(pcall(bad.render,0,{},metadata),'custom sample error poisoned backward seeking')
end
return M.composition {width=100,height=80,fps=60,duration_in_frames=360,setup=function(scene)
  scene:rectangle {width=100,height=80,fill='#FFFFFF'}
end}
