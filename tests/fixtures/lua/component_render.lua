-- One component per transparent frame. The surrounding margin exposes overflow.
return function(spec)
  local variants = spec.components
  local charts = spec.charts or {}
  local names = {}
  for name in pairs(variants) do names[#names+1] = name end
  for name in pairs(charts) do names[#names+1] = name end
  table.sort(names)
  return Layercake.composition {
    width=704, height=424, fps=30, duration_in_frames=spec.frames,
    inputs={component=Layercake.inputs.enum {choices=names, default=spec.default}},
    setup=function(scene, inputs)
      local name = inputs.component
      local options = (variants[name] or charts[name])(640, 360)
      options.width = options.width or 640
      options.height = options.height or 360
      options.x = 32 + (640 - options.width) / 2
      options.y = 32 + (360 - options.height) / 2
      local theme = {font_family='DejaVu Sans', mono_family='DejaVu Sans Mono'}
      if spec.unbound then
        local library = Layercake.components.with_theme(theme)
        library[name](scene, options)
        return
      end
      local factory = scene.add:with_theme(theme)
      if charts[name] then factory = factory.charts end
      local instance = factory[name](factory, options)
      assert(instance.root.type == 'Group' and type(instance.set_state) == 'function')
      assert(instance.add == instance.root.add and instance.root == scene.children[#scene.children],
             'Bound builder lost its parent or constructor namespace')
    end,
  }
end
