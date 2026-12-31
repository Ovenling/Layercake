local M,C=Layercake,Layercake.components
return M.composition{duration_in_frames=240,setup=function(scene)
  local v=M.state(0);v:set{1,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
  local rows={};for i=1,64 do rows[i]={id=tostring(i),cells={'Row '..i,i*10+v*((65-i)^2/40-i*10)}} end
  C.data_table(scene,{columns={{title='Name'},{title='Value'}},rows=rows,sort={column=2,descending=true}})
end}
