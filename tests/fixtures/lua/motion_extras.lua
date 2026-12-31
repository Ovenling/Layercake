local names={'coin_flip','prize_wheel','radar_scope','git_graph'}
return Layercake.composition{setup=function(scene)
 local themed=scene.add:with_theme{accent='#84d7c0'}
 for _,name in ipairs(names)do
  assert(type(Layercake.components[name])=='function'and type(scene.add[name])=='function'and type(themed[name])=='function',
   'missing motion extra: '..name)
 end
 assert(#Layercake.components.names()==303,'unexpected final component count')
end}
