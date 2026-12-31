-- Introduce a scaled shader + 3D scene after ordinary 2D frames, change overlay
-- topology while it is live, hide it, then bring a different 3D scene back.
return Layercake.composition{setup=function(scene)
 scene:rectangle{width=1920,height=1080,fill='#101827'}
 local root=scene:group{scale=1.5,anchor_x=0,anchor_y=0}
 for _,start in ipairs{.1,.4} do
  local seq=root:sequence{start=start,duration=.15}
  local shader=seq:shader{source='../shaders/scene3d-transition.frag',width=1280,height=720}
  shader:rectangle{width=1280,height=720,fill='#101827'}
  local world=seq.add.three_d:scene{width=1280,height=720,transparent=true}
  world.add.three_d:camera{position={0,70,610},look_at={0,0,0}}
  local mesh=world.add.three_d:mesh{geometry=start==.1 and 'sphere' or 'box',
    material={color='#ff3399',roughness=.3}}
  seq:on_frame(function(ctx) mesh:set{rotation={0,ctx.time*120,0}} end)
  local overlay=seq:sequence{start=0,duration=.05}
  overlay:rectangle{x=30,y=30,width=100,height=60,fill='#eaff57'}
 end
end}
