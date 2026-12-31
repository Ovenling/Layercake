local M=Layercake
return M.composition{width=640,height=400,fps=60,duration_in_frames=120,setup=function(scene)
  local parts={};for i=1,64 do parts[i]=('\\id{term%d}{x_%d}'):format(i,i) end
  local equation=table.concat(parts,'+')
  local steps={};for i=1,8 do steps[i]={id='step'..i,latex=equation,note=''} end
  local c=M.components.math_derivation(scene,{width=640,height=400,padding=4,row_height=48,note_width=0,font_size=18,steps=steps})
  c.parts.by_id.step1.formula.parts.content:set{['layer-id']='capacity-fit'}
  local unknown={};for i=1,65 do unknown[i]=('\\id{term%d}{x}'):format(i) end
  assert(not pcall(M.text.latex,table.concat(unknown,'+')))
end}
