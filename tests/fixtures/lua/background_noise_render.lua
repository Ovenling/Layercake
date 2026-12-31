-- Render the shared field across positive and negative lattice coordinates.
return Layercake.composition {
  width=192,height=128,fps=60,duration_in_frames=60,
  setup=function(scene)
    scene:shadertoy {width=192,height=128,
      common_file='../../../src/shaders/background_noise.glsl',
      code=[[
        void mainImage(out vec4 color, in vec2 pixel) {
          vec2 p = (pixel - iResolution.xy * 0.5) / iResolution.y;
          color = vec4(vec3(backgroundNoise(p * 4.0, 11.0)), 1.0);
        }
      ]],
    }
  end,
}
