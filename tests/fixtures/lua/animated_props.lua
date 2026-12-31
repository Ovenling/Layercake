local names={'poker_chip_stacks','balloon_cluster','megaphone'}
return Layercake.composition{setup=function(scene)
 local themed=scene.add:with_theme{accent='#84d7c0'}
 local component_theme=Layercake.components.with_theme{accent='#84d7c0'}
 local definitions={}
 for _,name in ipairs(names)do
  assert(type(Layercake.components[name])=='function' and type(scene.add[name])=='function'
   and type(themed[name])=='function' and type(component_theme[name])=='function'
   and type(Layercake.add[name])=='function','missing animated prop: '..name)
  definitions[#definitions+1]=Layercake.add[name](Layercake.add,{ref=name,width=240,height=200,progress=.5})
 end
 local group=scene.add:group{x=10000,children=definitions}
 for _,name in ipairs(names)do
  local c=group.children[name]
  assert(c.root and c.parts and c.layout and c.add and type(c.set_state)=='function',
   'deferred prop lost its component handle: '..name)
 end
 assert(#Layercake.components.names()==303,'expected 303 components')
end}
