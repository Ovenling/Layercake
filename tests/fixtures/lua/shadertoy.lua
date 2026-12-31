return Layercake.composition {
  width = 96, height = 54, fps = 30, duration_in_frames = 60,
  setup = function(scene)
    scene:shadertoy {
      width = 96, height = 54,
      channels = {"channel.ppm", "channel.ppm", "channel.ppm", "channel.ppm"},
      common = [=[
vec3 passthrough(vec3 color) { return color; }
]=],
      code = [=[
void mainImage(out vec4 fragColor, in vec2 fragCoord)
{
    vec2 uv = fragCoord / iResolution.xy;
    vec3 ink = (texture(iChannel0, uv).rgb + texture(iChannel1, uv).rgb
              + texture(iChannel2, uv).rgb + texture(iChannel3, uv).rgb) * 0.25;
    float scale = iChannelResolution[3].x / 2.0;
    float wave = 0.5 + 0.5 * sin(iTime + float(iFrame) * iTimeDelta);
    fragColor = vec4(passthrough(mix(vec3(uv, wave), ink, scale)), 1.0);
}
]=],
    }
  end,
}
