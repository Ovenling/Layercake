return Layercake.composition{setup=function(scene)
 local C=Layercake.components
 C.qr_code(scene,{value='hello',width=290,foreground='#010101'})
 C.qr_code(scene,{value='hello',width=290,foreground='#020202',cell_rounding=3})
 C.qr_code(scene,{value='hello',width=290,foreground='#030303',cell_rounding=30})
end}
