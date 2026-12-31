local lc=Layercake
return lc.composition{setup=function(scene)
 scene:rectangle{width=960,height=720,fill='#101827'}
 local paths={}
 local directions={'forward','reverse','center-out','center-in'}
 for col,direction in ipairs(directions)do
  scene:text{x=20+(col-1)*240,y=12,width=220,height=40,text=direction,font_size=22,color='#ffffff'}
  for row,animation in ipairs{'dashes','circle','rectangle','rhombus'}do
   local x,y=20+(col-1)*240,90+(row-1)*160
   scene:text{x=x,y=y-30,width=220,height=30,text=animation,font_size=18,color='#b8c8dd'}
   local p={from={x=x+10,y=y+20},to={x=x+195,y=y+80},animation=animation,direction=direction}
   p.line=scene:path{width=960,height=720,stroke='#45556c',stroke_width=3,fill='#00000000'}
   p.head=scene:path{width=960,height=720,stroke='#b8c8dd',stroke_width=3,fill='#00000000'}
   p.flow=scene:path{width=960,height=720,stroke='#66e4be',stroke_width=3,fill=animation=='dashes' and '#00000000' or '#66e4be'}
   paths[#paths+1]=p
  end
 end
 return function(ctx)
  for _,p in ipairs(paths)do
   local shaft,heads,flow=lc.geometry.connector(p.from,p.to,{kind='curve',arrowheads='both',animation=p.animation,direction=p.direction,time=ctx.time,period=2,size=14})
   p.line:set{data=shaft};p.head:set{data=heads};p.flow:set{data=flow}
  end
 end
end}
