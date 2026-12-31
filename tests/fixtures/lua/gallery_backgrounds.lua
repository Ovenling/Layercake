local presets = {
  {"alpine_glow", "sky"}, {"moonlit_tide", "ocean"}, {"firefly_garden", "grass"},
  {"cloud_sea", "sunlight"}, {"city_rain", "neon"}, {"ribbon_canyon", "coral"},
  {"bauhaus_mobile", "paper"}, {"star_nursery", "gas"}, {"soap_bubbles", "deep"},
  {"light_tracks", "warm"},
}

return Layercake.composition {
  width=192, height=108, fps=30, duration_in_frames=90,
  setup=function(scene)
    local phase = Layercake.state.tween {from=0, to=1, duration=Layercake.seconds(2)}
    for _,preset in ipairs(presets) do
      local name, color = table.unpack(preset)
      local source = assert(Layercake.bg[name], name)
      assert(Layercake.fx[name] == nil)
      for _,params in ipairs {{unknown=1}, {speed=false}, {time_offset=math.huge},
                              {[color]="invalid"}, {[color]={0/0,0,0}}} do
        assert(not pcall(source, params), name)
      end
      local node = scene:shader {width=192, height=108,
        source=source {[color]={0.1,phase,0.8}}}
      node:set_params {seed=22}
      node:set_params {time_offset=phase}
      assert(not pcall(function() node:set_params {speed="bad"} end))
    end
  end,
}
