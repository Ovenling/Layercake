-- Load each resource family through the public composition API.
local lc = Layercake
return lc.composition {
  width = 320, height = 180, fps = 30, duration_in_frames = 30,
  setup = function(scene)
    lc.components.icon(scene, {symbol = "camera", width = 48, height = 48})
    assert(lc.text.latex([[x^2]]).width > 0)
    scene.sfx:click{0.1}
  end
}
