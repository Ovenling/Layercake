local M=Layercake
local cases={}
local names={entrance={'fade','slide','scale','flip','reveal','collapse'},
  exit={'fade','slide','scale','flip','reveal','collapse'},
  emphasis={'pulse','shake','bounce','flash','spotlight'},
  loop={'float','breathe','orbit','sway','scroll'}}
local function add(family,name,p,extra)
  for _,elapsed in ipairs{-.1,0,.125,.5,1,1.5,3} do
    local case={family=family,name=name,p=p or {},elapsed=elapsed,duration=1,
      period=.75,curve=M.animation.easing.linear,width=120,height=80}
    for key,value in pairs(extra or {}) do case[key]=value end
    cases[#cases+1]=case
  end
end
for _,family in ipairs{'entrance','exit','emphasis','loop'} do
  for _,name in ipairs(names[family]) do add(family,name) end
end
for _,family in ipairs{'entrance','exit'} do
  add(family,'slide',{x=-32,y=0},{curve=M.animation.easing.out_back})
  add(family,'scale',{scale=0})
  add(family,'flip',{axis='y',angle=30})
  for _,direction in ipairs{'right','top','bottom'} do add(family,'reveal',{direction=direction,feather=3}) end
  for _,axis in ipairs{'x','y'} do add(family,'collapse',{axis=axis}) end
  add(family,'reveal',{direction='bottom'},{duration=0})
  add(family,'fade',{}, {custom={x={-12,40},opacity={.2,.8},scale={2,.5}}})
  add(family,'fade',{}, {curve=function(q) return q*1.4-.2 end})
end
add('emphasis','pulse',{amount=0,cycles=4})
add('emphasis','shake',{x=0,y=24,cycles=3})
add('emphasis','bounce',{height=0,bounces=5})
add('emphasis','flash',{opacity=0,cycles=2})
add('emphasis','spotlight',{radius=0,strength=0,color='#44DDFF'})
add('loop','float',{x=-32,y=0,phase=-.25},{duration=1.5})
add('loop','breathe',{amount=.5,phase=.25},{duration=false})
add('loop','orbit',{radius_x=80,radius_y=0,phase=-.25},{duration=1.5})
add('loop','sway',{angle=20,phase=.5},{duration=1.5})
add('loop','scroll',{x=-64,y=40,phase=-.25},{duration=1.5})
-- Indefinite loops exercise elapsed times beyond the normal held endpoint.
for _,case in ipairs(cases) do if case.duration==false then case.duration=nil end end
return cases
