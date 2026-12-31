-- This open polyline crosses a near-collinear join while its values animate.
-- It must retain a solid round stroke when the GPU uses curve triangulation.
local M=Layercake
return M.composition{width=704,height=424,fps=30,duration_in_frames=120,
 inputs={scale=M.inputs.number{default=1,min=1,max=4}},
 setup=function(root,inputs)
  local canvas=root:group{scale_x=inputs.scale,scale_y=inputs.scale}
  canvas:rectangle{width=704,height=424,fill='#213348'}
  local g=canvas:group{x=42,y=87}
  local data=M.state.derived(function(ctx)
   local t=math.min(ctx.time/4,1);local values={10,18,14+16*t,23,26+17*t,40,48};local path={}
   for i,v in ipairs(values) do
    path[i]=(i==1 and 'M %g %g' or 'L %g %g'):format(18+(i-1)*584/6,235-(v-10)/38*106)
   end
   return table.concat(path,' ')
  end)
  g:path{data=data,stroke='#80dfbf',stroke_width=3,stroke_join='round',stroke_cap='round',fill='#00000000'}
 end}
