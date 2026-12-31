local M=Layercake
local C=M.components.with_theme{foreground='#ffffff',background='#000000',accent='#ffffff',info='#ff0000',border='#ff0000',font_family='DejaVu Sans'}
return M.composition{width=640,height=400,fps=60,duration_in_frames=180,inputs={
  kind=M.inputs.enum{choices={'number','geometry'},default='geometry'},
  clear_labels=M.inputs.boolean{default=true},
},setup=function(scene,input)
  scene:rectangle{width=640,height=400,gradient='radial-gradient(#002233 0%, #226688 100%)',gradient_center_x=320,gradient_center_y=200,gradient_radius=380}
  local caption=M.state.derived(function(ctx)return input.clear_labels and (ctx.time<1 and 'Tag' or 'Long name') or ''end)
  local padding=M.state(3);padding:set{6,at=M.seconds(1),duration=M.seconds(1),easing='linear'}
  local c,p
  if input.kind=='geometry' then
    c=C.geometry_board(scene,{width=640,height=400,padding=20,x_min=0,x_max=10,y_min=0,y_max=6,
      label_padding=padding,
      points={{id='P',x=5,y=3,label=caption,label_dy=30,color='#ffffff'},
        {id='A',x=0,y=2.8,label=''},{id='B',x=10,y=2.8,label=''},
        {id='O',x=5,y=1.8,label='',visible=false}},
      segments={{from='A',to='B',color='#ff0000',line_width=3}},
      circles={{center='O',radius=1,color='#ff0000',line_width=3}}})
    p=c.parts.by_id.P
  else
    c=C.number_line(scene,{width=640,height=400,min=0,max=10,axis_y=190,
      label_padding=padding,points={{id='P',value=5,label=''}},
      intervals={{id='band',from=2,to=8,label=caption,color='#ffffff',offset_y=0}},
      jumps={{from=0,to=10,height=18,color='#ff0000',label=''}}})
    p=c.parts.intervals_by_id.band
  end
  p.label:set{['layer-id']='readable-label'}
  assert(p.label_background==nil,'Label has a painted background')
  local bounds=scene:group{['layer-id']='readable-bounds'}
  local box=M.state.derived(function(ctx)
    local text=caption:get();local pad=padding:get()
    local px=input.kind=='geometry' and 15 or 14
    local w,h=input.kind=='geometry' and 70 or 200,input.kind=='geometry' and 24 or 25
    local m=M.text.measure_text(text,{width=100000,font_size=px,font_family='DejaVu Sans',font_weight=500,wrap='none'})
    local ink=M.text.shapes(text,{font_size=px,font_family='DejaVu Sans',font_weight=500}).ink_bounds
    return {x=p.label.props.x+w/2-m.width/2+ink.x-pad,
      y=p.label.props.y+(h-m.height)/2+ink.y-pad,width=ink.width+2*pad,height=ink.height+2*pad}
  end)
  bounds:set{x=box.x,y=box.y,width=box.width,height=box.height}
  local marker=c.parts.by_id.P.point;marker:set{['layer-id']='readable-point'}
  for _,patch in ipairs{{label_padding=-1},{point_outline_color='bad-color'},{point_outline_width=-1}}do
    assert(not pcall(c.set_state,c,patch),'Invalid label clearance accepted')
  end
  -- Empty and hidden labels must not leave holes in the drawing.
  local empty=input.kind=='geometry' and c.parts.by_id.O or c.parts.by_id.P
  empty.label:set{['layer-id']='empty-label'}
end}
