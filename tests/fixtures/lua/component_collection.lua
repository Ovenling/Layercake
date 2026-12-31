local M=Layercake
local groups={
  charts={'lollipop_chart','slope_chart','dumbbell_chart','population_pyramid','bump_chart','flame_graph'},
  add={'analog_clock','thermometer','battery_indicator','compass','segmented_display','metric_card','poll_results','scoreboard'},
}
local samples={
  poll_results={options={{id='a',votes=1}}},
  scoreboard={teams={{id='a'},{id='b'}}},
  flame_graph={spans={{id='root',start=0,duration=10}}},
}
for _,names in pairs(groups) do for _,name in ipairs(names) do
  assert(type(M.components[name])=='function','Missing built-in component: '..name)
end end
return M.composition {width=640,height=360,fps=30,duration_in_frames=120,
  setup=function(scene)
    local themed=scene.add:with_theme {accent='#12ab34',foreground='#fedcba',font_family='DejaVu Sans'}
    local instances={}
    for category,names in pairs(groups) do
      local factory=category=='add' and themed or themed[category]
      local listed={};for _,name in ipairs(factory:names()) do listed[name]=true end
      for _,name in ipairs(names) do
        assert(listed[name] and type(factory[name])=='function','Missing bound component: '..name)
        if category~='add' then assert(themed[name]==nil,'Component leaked out of its namespace: '..name) end
        local options=samples[name] or {}
        options.x=10000;options.width=640;options.height=360;options.name='catalog-'..name
        local ok,c=pcall(factory[name],factory,options)
        assert(ok,name..': '..tostring(c))
        assert(c.root.type=='Group' and type(c.parts)=='table' and type(c.set_state)=='function',name)
        assert(c.add==c.root.add and scene.children[#scene.children]==c.root,'Wrong bound component parent: '..name)
        instances[#instances+1]=c
      end
    end
    assert(#instances==14,'Incomplete component collection')
  end,
}
