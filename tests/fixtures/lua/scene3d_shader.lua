return Layercake.composition {
  setup = function(scene)
    local post = scene:shadertoy {
      width = 320, height = 240,
      code = [=[
void mainImage(out vec4 color, in vec2 coord) {
    vec2 uv = coord / iResolution.xy;
    uv.y = 1.0 - uv.y;
    color = texture(iChannel0, uv).bgra;
}
]=],
    }
    local world = post.add.three_d:scene {
      x = 40, y = 20, width = 240, height = 200, background = "#000000",
    }
    world.add.three_d:camera {
      projection = "orthographic", position = {0, 0, 600}, zoom = 1,
    }
    local tile = world.add.three_d:mesh {
      geometry = "plane", scale = 0.5, material = {color = "#ff0000", unlit = true},
    }
    return function(ctx)
      tile:set {position = {ctx.frame == 0 and -60 or 60, 50, 0}}
    end
  end,
}
