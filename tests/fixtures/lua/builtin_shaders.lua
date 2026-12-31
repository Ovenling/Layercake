return Layercake.composition {
  width = 64, height = 64, fps = 30, duration_in_frames = 90,
  setup = function(scene)
    local count = 0
    for _, name in ipairs {'ink_weather', 'aurora', 'velvet_light', 'silk_current',
      'dune_light', 'prism_drift', 'eclipse_halo', 'chromatic_weave', 'paper_fold',
      'alpine_glow', 'moonlit_tide', 'firefly_garden', 'cloud_sea', 'city_rain',
      'ribbon_canyon', 'bauhaus_mobile', 'star_nursery', 'soap_bubbles', 'light_tracks',
      'maple_grove', 'snow_cabin', 'boreal_night', 'coral_reef', 'wildflower_hills',
      'ringed_planet', 'rose_window', 'pendulum_wave', 'dotted_wave', 'truchet_paths',
      'wheat_field', 'volcanic_island', 'night_train', 'clock_tower',
      'jellyfish_bloom', 'spiral_galaxy', 'solar_flares',
      'porcelain_pulse', 'pentagon_tunnel', 'synthwave', 'swirly_tunnel', 'topographic_drift', 'lava_lagoon', 'orbiting_arcs'} do
      assert(type(Layercake.bg[name]) == 'function')
      assert(Layercake.fx[name] == nil)
      local descriptor = Layercake.bg[name] {}
      assert(descriptor.__layercake_type == 'builtin-shader' and descriptor.shader == name)
      count = count + 1
    end
    local registered = 0
    for _ in pairs(Layercake.bg) do registered = registered + 1 end
    assert(registered == count)
    local ink = scene:shader {
      source = Layercake.bg.ink_weather {spread = 1.4},
      width = 32, height = 64,
    }
    local aurora = scene:shader {
      source = Layercake.bg.aurora {glow = 0.8},
      x = 32, width = 32, height = 64,
    }
    return function(ctx)
      if ctx.frame < 30 then
        ink:set_params {glow = 1.4}
        aurora:set_params {speed = 0.6}
      elseif ctx.frame < 60 then
        ink:set_params {detail = 1.7}
        aurora:set_params {wave_amplitude = 0.2}
      else
        ink:set {uniforms = {glow = 0.4}}
        aurora:set {uniforms = {speed = 0.9}}
      end
    end
  end,
}
