local M=Layercake
return M.composition {width=600,height=400,fps=30,duration_in_frames=90,setup=function(scene)
  assert(type(scene.add)=='table', 'container.add must be a bound constructor namespace')
  local card=scene.add:group {x=20,y=20,width=500,height=340}
  local label=card.add:text {text='Bound to the card',width=300,height=50,font_size=24}
  assert(card.children[1]==label)
  assert(scene.add==scene.add and card.add~=scene.add)
  local themed=card.add:with_theme {accent='#12ab34'}
  local button=themed:button {text='Bound theme',width=180,height=48}
  assert(card.children[2]==button.root and button.parts.face.props.fill=='#12ab34')
  assert(button.add==button.root.add,'Component handles must expose their root constructors')
  local inherited=themed:with_theme {foreground='#fedcba'}
  assert(inherited:button {x=10000}.parts.face.props.fill=='#12ab34','Nested themes must preserve existing overrides')
  local surface=scene.add:surface {x=10000,width=300,height=200,content=function(slot)
    slot.add:text {text='Slot',width=200,height=40}
  end}
  assert(surface.parts.content.children[#surface.parts.content.children].props.text=='Slot')
  local imported=card:import {type='Group',props={},children={{type='Text',props={text='Imported'}}}}
  assert(imported.children[1].props.text=='Imported')
  local code=card.add:code {x=10000,code='return 42',language='lua'}
  assert(type(code.add)=='table')
  local childCount=#card.children
  assert(not pcall(function() card.add:code {width=-1} end))
  assert(#card.children==childCount,'A failed Code constructor must not attach a child')
  local captions=card.add:captions({{start=0,['end']=2,text='Native captions'}},{x=10000})
  assert(captions.type=='RichText')
  assert(scene.add.three_d.mesh==nil and scene.add.three_d.camera==nil)
  local world=scene.add.three_d:scene {x=10000,width=400,height=300}
  assert(world.add.text==nil and world.add.button==nil)
  local spatial=world.add.three_d:group {}
  assert(spatial.type=='Group3D')
  spatial.add.three_d:mesh {geometry='box'}
  world.add.three_d:camera {position={0,0,600},look_at={0,0,0}}
  world.add.three_d:light {kind='directional'}
  assert(type(world.add.three_d.mesh)=='function' and world.add.with_theme==nil)
  local names=scene.add:names()
  local available={};for _,name in ipairs(names) do available[name]=card.add end
  for _,family in ipairs{'charts','diagrams','math'} do
    for _,name in ipairs(card.add[family]:names()) do available[name]=card.add[family] end
  end
  for _,name in ipairs(M.components.names()) do
    assert(available[name] and type(available[name][name])=='function',name..' missing from bound constructors')
  end
  assert(available.text and available.sequence and available.code and not available.mesh)
  for _,name in ipairs{'vector','lottie','animated_image'} do
    assert(available[name] and type(available[name][name])=='function',name..' missing from bound constructors')
  end
  card.add:vector {x=10000,width=80,height=80,src='<svg xmlns="http://www.w3.org/2000/svg" width="80" height="80"><circle cx="40" cy="40" r="30" fill="#ffffff"/></svg>'}
  card.add:lottie {x=10000,src='../animated/moving.json',width=80,height=80}
  card.add:animated_image {x=10000,src='../animated/orbit.gif',width=80,height=80,loop=true}
  local annotation=card.add:annotation {kind='highlight',width=80,height=40,reveal_content_after_draw=true}
  local annotationCount=#annotation.children
  assert(not pcall(function() annotation.add:code {width=-1} end))
  assert(#annotation.children==annotationCount,'Failed annotation content must not attach a reveal group')
  local annotated=annotation.add:text {text='Reveal after draw'}
  assert(annotation.children[#annotation.children].children[1]==annotated,
    'Bound annotation constructors must route children through their content gate')
  local skeleton=card.add:skeleton_group {x=10000,items={{width=80,height=20}}}
  assert(type(skeleton.add)=='table' and type(skeleton.add_skeleton)=='function')
  skeleton:add_skeleton {width=100,height=20,y=40}
  assert(#skeleton.parts.skeletons==2)
  local direct=M.components.skeleton_group(card,{x=10000})
  assert(type(direct.add)~='function' and type(direct.add_skeleton)=='function')
  local field=card.add:particles {ref='field',width=30,height=30,capacity=1}
  assert(card.children.field==field and field.type=='Clip')
  local emitter=card.add:particle_emitter({rate=1,capacity=1},{ref='emitter'})
  assert(card.children.emitter==emitter and emitter.type=='Group')
  scene.add:sequence {start=.5,duration=2,setup=function(stage)
    local time=M.state.derived(function(ctx)return ctx.time end)
    stage.add:text {name='local-clock',text=time:map(function(v)return string.format('%.2f',v) end)}
  end}
end}
