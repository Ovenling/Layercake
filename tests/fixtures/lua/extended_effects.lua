local names = {
  "color_key", "duotone", "exposure", "levels", "lut",
  "shadows_highlights", "tint", "white_balance", "vibrance",
  "thermal_vision", "region_blur", "linear_progressive_blur",
  "radial_progressive_blur", "outline", "light_trail", "halftone",
  "paper", "roughen_edges", "pixel_dissolve", "speckle", "shine",
  "shrinkwrap", "linear_progressive_pixelate",
  "radial_progressive_pixelate", "liquid_contours",
  "gridlines", "light_leak", "starburst", "starburst_stripes",
  "starburst_glow", "tv_signal_off", "film_burn",
}
assert(#names == 32)
local cube = "LUT_3D_SIZE 2\n0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n"
assert(not pcall(function() Layercake.fx.lut{} end))
assert(not pcall(function() Layercake.fx.paper{amount="much"} end))
assert(not pcall(function() Layercake.fx.shine{unknown=1} end))
assert(not pcall(function() Layercake.fx.film_burn{origin=4} end))
assert(not pcall(function() Layercake.fx.film_burn{origin="middle"} end))
assert(not pcall(function() Layercake.fx.film_burn{canvas=1} end))
assert(not pcall(function() Layercake.fx.starburst_stripes{rays=2.5} end))
assert(not pcall(function() Layercake.fx.starburst_glow{rays=129} end))
assert(not pcall(function() Layercake.fx.starburst_glow{length_variation=1.1} end))
assert(not pcall(function() Layercake.fx.starburst_glow{ray_width=0} end))
assert(not pcall(function() Layercake.fx.starburst_glow{blend="multiply"} end))
assert(not pcall(function() Layercake.fx.starburst_glow{ray_settings={{length=-1}}} end))
assert(not pcall(function() Layercake.fx.starburst_glow{ray_settings={{unknown=1}}} end))
local glow=Layercake.fx.starburst_glow{
  rays=28,rotation=12,color="#ffd263",second_color="#fff5c7",
  core_color="#ffffff",halo_color="#b45d24",length=.5,
  length_variation=.4,ray_width=2,width_variation=.3,
  angle_jitter=.1,intensity=1,intensity_variation=.5,
  end_fade=.3,core_radius=.05,core_intensity=1.2,
  halo_radius=.25,halo_intensity=.4,amount=.8,seed=42,blend="screen",
  ray_settings={{length=.6,intensity=1.5,width=3,angle_offset=4,
                 color="#ffb000"}},
}
assert(glow.type=="starburst-glow" and glow["second-color"]=="#fff5c7" and
       glow["ray-width"]==2 and glow.seed==42 and
       glow["ray-settings"][1]["angle-offset"]==4)

return Layercake.composition {
  width=64, height=64, fps=30,
  setup=function(scene)
    for i, name in ipairs(names) do
      local options = name == "lut" and {content=cube} or
                      name == "exposure" and {stops=1} or {}
      local effect = Layercake.fx[name](options)
      assert(effect.type == name:gsub("_", "-"))
      scene:rectangle {
        x=(i-1)%8*8, y=math.floor((i-1)/8)*8,
        width=8, height=8, fill="#ff7942", effects={effect},
      }
    end
  end,
}
