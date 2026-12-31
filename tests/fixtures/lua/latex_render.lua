local M=Layercake
local C=M.components.with_theme{foreground='#ffffff',background='#000000',warning='#ffff00',error='#ff0000'}
return M.composition{width=640,height=400,fps=60,duration_in_frames=180,setup=function(scene)
  local cancel=M.state(0);cancel:set{1,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
  C.formula_block(scene,{x=20,y=20,width=280,height=90,font_size=40,latex=[[\id{value}{x}+3=9]],cancel='value',cancel_progress=cancel,fit=true})
  C.formula_block(scene,{x=340,y=20,width=280,height=90,font_size=40,latex=[[y=\frac{x}{2}=\frac{6}{2}=3]],fit=true})
  C.formula_block(scene,{x=20,y=140,width=280,height=100,font_size=40,latex=[[\begin{pmatrix}1&2\\3&4\end{pmatrix}]],fit=true})
  C.formula_block(scene,{x=340,y=140,width=280,height=100,font_size=36,latex=[[\int_0^\infty e^{-x^2}\,dx=\frac{\sqrt\pi}{2}]],fit=true})
  C.math_derivation(scene,{x=20,y=280,width=600,height=110,row_height=90,note_width=100,font_size=30,steps={{latex=[[\textcolor{green}{\sum_{i=1}^n i}=\frac{n(n+1)}{2}]],at=1,duration=.5,note='Series'}}})
end}
