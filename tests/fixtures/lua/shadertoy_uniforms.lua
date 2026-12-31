return Layercake.composition {
  width = 96, height = 54, fps = 30, duration_in_frames = 60,
  setup = function(scene)
    local toy = scene:shadertoy {
      width = 96, height = 54,
      uniforms = {gain = 0.25, tint = {1.0, 0.2, 0.1}, enabled = true},
      code = [=[
void mainImage(out vec4 fragColor, in vec2 fragCoord)
{
    vec3 color = iParams.enabled ? iParams.tint * iParams.gain : vec3(0.0);
    fragColor = vec4(color, 1.0);
}
]=],
    }
    return function(ctx)
      toy:set {uniforms = {gain = 0.25 + 0.5 * ctx.frame / 30}}
    end
  end,
}
