local T=Layercake.transitions
assert(#T.names==93)
for _,kind in ipairs{"slide_away","diagonal_wipe",
  "iris_reveal","radial_wipe","squeeze","blinds","luna_wipe",
  "corner_push","blur_crossfade","film_burn"} do
  assert(type(T[kind])=="function")
end
assert(not pcall(function() T.film_burn{burn_width=0} end))
assert(not pcall(function() T.film_burn{distortion=-1} end))
assert(not pcall(function() T.film_burn{seed=1.5} end))
local items={}
for i=1,#T.names+1 do
  items[#items+1]={name="Shot "..i,duration=1,build=function(stage)
    stage:rectangle{width=96,height=54,
      fill=i%2==1 and "#c02020" or "#20c020"}
  end}
  if i<=#T.names then
    local options={duration=.4,cut_at=.2,
      direction=i%2==0 and "left" or "right"}
    items[#items+1]=T.make(T.names[i],options)
  end
end
return Layercake.edit{width=96,height=54,fps=20,scenes=items}
