local lc=Layercake
return lc.composition{setup=function(scene)
 local world=scene.add.three_d:scene{width=960,height=540,background='#172034'}
 world.add.three_d:camera{position={350,220,600},look_at={0,0,0},fov=45,near=1,far=4000}
 world.add.three_d:light{kind='directional',rotation={-40,-35,0},intensity=1.4,ambient='#303040',shadows=true}
 world.add.three_d:light{kind='point',position={-200,150,150},color='#73adff',intensity=2}
 local group=world.add.three_d:group{position={0,0,0}}
 local box=group.add.three_d:mesh{geometry='box',position={-100,0,0},scale={1.4,1.4,1.4},material={color='#ff9866',roughness=.3,metalness=.2}}
 group.add.three_d:mesh{geometry='sphere',position={110,0,0},scale=1.6,material={color='#67dfbd',roughness=.2,metalness=.5}}
 world.add.three_d:mesh{geometry='plane',position={0,-90,0},rotation={-90,0,0},scale={7,7,7},material={color='#69758e',roughness=.8,double_sided=true}}
 scene:text{x=28,y=22,width=900,height=50,text='Layercake · native 3D',color='#ffffff',font_size=30}
 return function(ctx)
  group:set{rotation={0,ctx.time*30,0}}
  box:set{rotation={ctx.time*20,ctx.time*35,0}}
 end
end}
