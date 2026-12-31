local M=Layercake
local names={'text_on_path','credits_roll','ticker_strip','word_cloud',
  'split_flap_board','document_pages','exploded_view'}
for _,name in ipairs(names) do
  assert(type(M.components[name])=='function','Missing motion-graphics builder: '..name)
end
return M.composition {width=640,height=360,fps=30,duration_in_frames=210,
  setup=function(scene)
    local group=scene.add:group {width=640,height=360}
    local factory=group.add:with_theme {accent='#d9ac70',foreground='#faf0df'}
    local available={};for _,name in ipairs(factory:names()) do available[name]=true end
    for _,name in ipairs(names) do
      assert(available[name] and type(factory[name])=='function','Missing bound builder: '..name)
      assert(factory.charts[name]==nil and factory.diagrams[name]==nil and factory.math[name]==nil,
        'Motion-graphics builder appeared in an unrelated namespace: '..name)
    end
    group:rectangle {width=32,height=32,fill='#d9ac70'}
  end,
}
