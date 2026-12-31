local T=Layercake.transitions
local names={"ink","ripple","aperture","voronoi","contour","dots",
  "noise","luma","wind","grid_flip","page_curl","glitch",
  "shatter","sand","ribbons","weave","zipper","brush","cube",
  "tear","curtain","frost","waterline","crt","shuffle","film_strip","jigsaw",
    "pinwheel","accordion","raindrop","smoke","cross_zoom","scanline","hex_flip","roller",
    "burn_away","lightning","radar","shred","chevron","liquid","halftone","petals","shutter_dive","frame_pullback","whip_pan","lens_focus","chrome_sweep","prism_panels","satin_curtain",
    "mirror_shards","triangle_tunnel","blink_cut","ribbon_thread","slash_split",
    "paper_bloom","fluted_wipe","panel_cascade","cross_push","step_wipe",
    "tail_light_wipe","tunnel_rush","magenta_flame"}
for _,name in ipairs {"ribbon_thread","slash_split","paper_bloom","fluted_wipe"} do
  assert(type(T[name])=="function","missing transition: "..name)
end
for _,name in ipairs(names) do
  assert(type(T[name])=="function","missing transition: "..name)
  for key,value in pairs {frequency=0,intensity=3,columns=0,rows=65,
      blade_count=2,curl_radius=0,seed=65536,reverse="yes",cell_size=.001,
      stagger=.81,perspective=1.01,roughness=1.1,glow=2.1,border_width=.21,tab_size=.31,
      edge_smoothness=1.1,center_x=-.1,center_y=1.1,angle=math.huge} do
    assert(not pcall(T[name],{[key]=value}),name.." accepted "..key)
  end
  for _,key in ipairs {"frequency","intensity","columns","rows","blade_count","curl_radius","seed",
      "stagger","perspective","roughness","glow","border_width","tab_size"} do
    assert(not pcall(T[name],{[key]=0/0}),name.." accepted NaN "..key)
  end
end
assert(#T.names==93 and #names==63)
assert(not pcall(T.grid_flip,{columns=2.5}))
assert(not pcall(T.aperture,{blade_count=3.5}))
assert(not pcall(T.page_curl,{corner="middle"}))
assert(T.satin_curtain{}.direction=="down" and T.satin_curtain{}.duration==.8)
assert(T.panel_cascade{}.direction=="down" and T.panel_cascade{}.duration==.9)
assert(T.cross_push{}.direction=="right" and T.cross_push{}.duration==.8)
assert(T.step_wipe{}.direction=="right" and T.step_wipe{}.duration==.9)
assert(not pcall(T.step_wipe,{rows=2.5}))
assert(not pcall(T.satin_curtain,{color="invalid"}))
for _,name in ipairs {"tail_light_wipe","tunnel_rush","magenta_flame"} do
  assert(T[name]{}.isolated_transition and T[name]{duration=1.2,cut_at=.4}.cut_at==.4)
  assert(not pcall(T[name],{color="invalid"}))
end
for _,name in ipairs {"triangle_tunnel","blink_cut","ribbon_thread","slash_split"} do
  local entry=T[name]{}
  assert(entry.isolated_transition and entry.duration==(name=="blink_cut" and .55 or .8) and entry.cut_at==entry.duration/2)
end
local scenes={}
for i=1,#names+1 do
  scenes[#scenes+1]={name="Scene "..i,duration=1,build=function(stage,inputs)
    local image=i%2==1 and inputs.from_image or inputs.to_image
    if image~="" then
      stage:image {width=128,height=80,src=image}
    else
      stage:rectangle {width=128,height=80,fill=i%2==1 and "#d02030" or "#2070d0"}
      for x=0,3 do stage:rectangle {x=x*32,y=24,width=32,height=32,z_index=5,
        fill=({"#ffffff","#aaaaaa","#444444","#111111"})[(x+i-1)%4+1]} end
    end
  end}
  if i<=#names then
    local transition=T[names[i]] {duration=.8,easing="linear",seed=19,edge_smoothness=.3,
      stagger=.2,perspective=.8,roughness=.65,glow=.8,border_width=.09,tab_size=.22}
    transition.build=function(stage,inputs)
      if inputs.overlay then stage:rectangle {x=24,y=4,width=12,height=8,fill="#ff00ff"} end
    end
    scenes[#scenes+1]=transition
  end
end
return Layercake.edit {width=128,height=80,fps=20,incremental=true,scenes=scenes,
  inputs={from_image=Layercake.inputs.string {default=""},
    to_image=Layercake.inputs.string {default=""},overlay=Layercake.inputs.boolean {default=true}},
  overlay=function(root,inputs)
    if inputs.overlay then root:rectangle {x=4,y=4,width=12,height=8,fill="#00ffff"} end
  end}
