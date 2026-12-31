local M=Layercake
local demo=M.composition {width=640,height=360,fps=60,duration_in_frames=360,setup=function(scene)
  scene:particles {name='maximum',width=640,height=360,duration=M.seconds(5),style=M.particles.custom {
    count=512,seed='capacity',size=4,lifetime=10,emission='burst',speed=0,images={'../particles/red.png'},
    sample=function(p) return {x=(p.index-1)%32*20+10,y=math.floor((p.index-1)/32)*20+10} end,
  }}
end}
local render=demo.render
demo.render=function(frame,props,format)
  local tree=render(frame,props,format);local field=tree.children[1]
  assert(#field.children==512,'maximum pool grew or lost particles')
  if frame>0 and frame<300 then
    assert(field.children[512].props.x==630 and field.children[512].props.y==310)
    assert(field.children[512].children[2].props.src:find('red.png',1,true))
  end
  return tree
end
return demo
