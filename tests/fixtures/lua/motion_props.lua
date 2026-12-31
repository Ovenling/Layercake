local M=Layercake
local names={'gesture_demonstrator','keyboard_visualizer','voice_note',
 'paper_shredder',
 'playing_card_hand','dice_roll','galton_board'}
for _,name in ipairs(names)do assert(type(M.components[name])=='function','missing motion prop: '..name)end
return M.composition{width=640,height=360,fps=60,duration_in_frames=480,setup=function(scene)
 for _,name in ipairs(names)do
  local c=M.components[name](scene,{x=10000})
  assert(c.root and c.parts and c.layout and c.add and c.set_state,'incomplete component handle: '..name)
 end
end}
