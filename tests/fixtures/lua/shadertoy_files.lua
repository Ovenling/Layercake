return Layercake.composition {
  width = 96, height = 54, fps = 30, duration_in_frames = 1,
  setup = function(scene)
    scene:shadertoy {
      width = 96, height = 54,
      code_file = "shadertoy_image.glsl",
      common_file = "shadertoy_common.glsl",
    }
  end,
}
