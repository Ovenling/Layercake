local T = Layercake.transitions
local names = {"fade", "wipe", "disc", "stripes", "zoom", "honeycomb",
  "vortex", "pixel", "diamond", "golden", "melt"}
for _, name in ipairs(names) do
  assert(type(T[name]) == "function", "missing transition: " .. name)
end
for key, value in pairs {edge_smoothness=-.1, center_x=1.1, center_y=-.1,
    stripe_count=0, angle=math.huge, cell_size=0} do
  assert(not pcall(T.disc, {[key]=value}), "invalid transition option: " .. key)
end
assert(not pcall(T.pixel, {edge_smoothness=0/0}))
assert(not pcall(T.stripes, {stripe_count=2.5}))
assert(not pcall(T.disc, {center_x="center"}))
assert(not pcall(T.melt, {angle=-math.huge}))
local scenes = {}
for i = 1, #names + 1 do
  scenes[#scenes+1] = {name="Shot " .. i, duration=1, build=function(stage)
    stage:rectangle {x=-2,y=-2,width=164, height=100,
      fill=i%2==1 and "#e02020" or "#20e020"}
    -- Separate children must be composited before applying the reveal.
    stage:rectangle {x=64, y=16, width=32, height=64,z_index=5,
      fill=i%2==1 and "#ffff00" or "#0000ff"}
  end}
  if i <= #names then
    local transition = T[names[i]] {duration=.8, easing="linear",
      edge_smoothness=.3, center_x=.5, center_y=.5, stripe_count=8,
      angle=25, cell_size=.12}
    transition.build=function(stage)
      stage:rectangle {x=30,y=4,width=12,height=8,fill="#ff00ff"}
    end
    scenes[#scenes+1]=transition
  end
end
return Layercake.edit {width=160, height=96, fps=20, scenes=scenes,
  setup=function(root)
    root:rectangle {width=160,height=96,fill="#ffffff"}
  end,
  overlay=function(root)
    root:rectangle {x=4,y=4,width=12,height=8,fill="#00ffff"}
    root:rectangle {x=76,y=20,width=8,height=8,fill="#00ffff"}
  end}
