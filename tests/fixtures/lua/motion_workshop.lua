local names={'mechanical_odometer','tally_marks','burning_fuse'}
return Layercake.composition{setup=function(scene)
 local themed=scene.add:with_theme{accent='#84d7c0'}
 for _,name in ipairs(names)do
  assert(type(Layercake.components[name])=='function'and type(scene.add[name])=='function'and type(themed[name])=='function',
   'missing motion workshop component: '..name)
 end
 assert(#Layercake.components.names()==303,'unexpected final component count')
end}
