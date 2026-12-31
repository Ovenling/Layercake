local M=Layercake
return M.composition{
 inputs={case=M.inputs.enum{choices={'geometry','layering','tight'},default='geometry'}},
 setup=function(scene,inputs)
  local qr=scene.add:qr_code{value='https://layercake.test',width=280,
   foreground='#070707',cell_rounding=3,center_image='logo.png',center_size=30,center_padding=2}
  if inputs.case=='layering' then
   local indices={}
   for i,node in ipairs(qr.root.children) do indices[node]=i end
   assert(indices[qr.parts.center_surface]<indices[qr.parts.path],
     'logo background erases rounded QR corner fillets')
   assert(indices[qr.parts.center_image]>indices[qr.parts.path],'logo image must stay above QR ink')
  elseif inputs.case=='tight' then
   local q=scene.add:qr_code{value='https://layercake.test',width=370,
    cell_rounding=5,center_image='logo.png',center_size=46,center_padding=2,
    cell_border_color='#080808',cell_border_width=4}
   assert(q.center_bounds.modules>=7,'tight logo clearance needs room for rounding and borders')
   assert(pcall(M.components.qr_code,scene,{value='hello',width=290,center_image='logo.png',
    center_size=40,center_padding=2,cell_border_width=250}),
    'inactive cell border width enlarges the logo clearance')
   assert(pcall(M.components.qr_code,scene,{value='hello',width=290,center_image='logo.png',
    center_size=40,center_padding=2,cell_image='cell.png',cell_border_color='#080808',cell_border_width=250}),
    'image cells have no outline to enlarge logo clearance')
  end
 end}
