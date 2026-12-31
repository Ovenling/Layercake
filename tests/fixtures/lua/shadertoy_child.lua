return Layercake.composition {
  width = 96, height = 54, fps = 30, duration_in_frames = 1,
  setup = function(scene)
    local toy = scene:shadertoy {
      width = 96, height = 54,
      code = [=[
void mainImage(out vec4 fragColor, in vec2 fragCoord)
{
    fragColor = texture(iChannel0, fragCoord / iResolution.xy);
}
]=],
    }
    toy:image {src = "channel.ppm", width = 96, height = 54}
  end,
}
