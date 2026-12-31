local M=Layercake
local C=M.components.with_theme{foreground='#ffffff',warning='#ffff00'}
return M.composition{width=640,height=400,fps=60,duration_in_frames=180,setup=function(scene)
  scene:rectangle{width=640,height=400,fill='#101820'}
  local equation=[[\id{x}{x}+\id{y}{y}+\id{z}{z}]]
  C.formula_block(scene,{x=20,y=20,width=600,height=80,font_size=48,latex=equation,highlight={x={background_color='#ff0000'},y={background_color='#00ff00'},z={}},highlight_style={background_color='#0000ff',opacity=1,padding_x=8,padding_y=5}})
  local selected=M.state{x='#ff0000',y='#00ff00',z={}}
  selected:set{{x='#0000ff',z='#ff0000'},at=M.seconds(1)}
  C.formula_block(scene,{x=20,y=120,width=600,height=80,font_size=48,latex=equation,highlight=selected,highlight_style={text_color='#ffffff',background_color='#000000',opacity=1,padding_x=8,padding_y=5,radius=4}})
  C.math_derivation(scene,{x=20,y=220,width=600,height=160,font_size=44,row_height=75,note_width=0,padding=0,show_numbers=false,highlight_style={text_color='#ffffff',background_color='#0000ff',opacity=1},steps={
    {id='latex',latex=[[\id{x}{\frac{\textcolor{#ff0000}{x}}{2}}+\id{y}{y}]],highlight={x='#00ff00',y={background_color='#ff0000'}},note=''},
    {id='legacy',terms={{type='fraction',id='x',numerator='x',denominator='2'},'+',{id='y',text='y'}},highlight={x='#00ff00',y={background_color='#ff0000'}},note=''},
  }})
end}
