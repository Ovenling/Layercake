local T=Layercake.transitions
local names={"shatter","sand","ribbons","weave","zipper","brush","cube",
  "tear","curtain","frost","waterline","crt","shuffle","film_strip","jigsaw",
    "pinwheel","accordion","raindrop","smoke","cross_zoom","scanline","hex_flip","roller",
    "burn_away","lightning","radar","shred","chevron","liquid","halftone","petals","shutter_dive","frame_pullback","whip_pan","lens_focus","chrome_sweep","prism_panels","satin_curtain",
    "mirror_shards","triangle_tunnel","blink_cut","ribbon_thread","slash_split",
    "paper_bloom","fluted_wipe","panel_cascade","cross_push","step_wipe",
    "tail_light_wipe","tunnel_rush","magenta_flame"}
local angles={triangle_tunnel=-18,blink_cut=14,ribbon_thread=23,slash_split=19,fluted_wipe=-22,tail_light_wipe=-12}
local scenes={}
for i=1,#names+1 do
  scenes[#scenes+1]={duration=1,build=function(stage,inputs)
    stage:image {width=80,height=128,src=i%2==1 and inputs.from_image or inputs.to_image}
  end}
  if i<=#names then
    scenes[#scenes+1]=T[names[i]] {duration=.8,easing="linear",seed=55,
      columns=3,rows=4,center_x=.2,center_y=.7,direction="up",angle=angles[names[i]],
      intensity=.65,frequency=3.5,curl_radius=.2,stagger=.55,
      perspective=.25,roughness=.8,glow=1.4,border_width=.12,tab_size=.25,color="#a030ddbe"}
  end
end
return Layercake.edit {width=80,height=128,fps=20,incremental=true,scenes=scenes,
  inputs={from_image=Layercake.inputs.string {default=""},to_image=Layercake.inputs.string {default=""}}}
