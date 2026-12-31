
return function(M,H)
local function number(v,d,key,lo,hi,integer)
  if v==nil then v=d end
  assert(type(v)=='number' and v==v and math.abs(v)<math.huge and v>=lo and v<=hi and
    (not integer or v%1==0),'invalid mirror_title '..key)
  return v
end
local allowed={text=true,x=true,y=true,width=true,font_family=true,font_size=true,font_weight=true,
  color=true,gap=true,reflection_opacity=true,reflection_scale=true,drift=true,period=true,start=true,
  fit=true,text_align=true,opacity=true,name=true,layer_id=true}
local function create(parent,o,theme)
  for k in pairs(o)do assert(allowed[k],'unsupported mirror_title option: '..tostring(k))end
  assert(type(o.text)=='string' and o.text:find('%S') and not o.text:find('[\r\n]') and
    not o.text:find('\u{2028}',1,true) and not o.text:find('\u{2029}',1,true),
    'mirror_title text must be nonempty and one line')
  local w=number(o.width,960,'width',1,100000)
  local px=number(o.font_size,96,'font_size',1,512,true)
  local weight=number(o.font_weight,500,'font_weight',1,1000,true)
  local gap=number(o.gap,8,'gap',0,100000)
  local opacity=number(o.reflection_opacity,.35,'reflection_opacity',0,1)
  local compression=number(o.reflection_scale,.75,'reflection_scale',.1,1)
  local drift=number(o.drift,2,'drift',0,64)
  local period=number(o.period,4,'period',.001,1e9)
  local start=number(o.start,0,'start',0,1e9)
  local rootX=number(o.x,0,'x',-1e9,1e9)
  local rootY=number(o.y,0,'y',-1e9,1e9)
  local rootOpacity=number(o.opacity,1,'opacity',0,1)
  assert(o.fit==nil or type(o.fit)=='boolean','mirror_title fit must be boolean')
  local align=o.text_align or 'left'
  assert(align=='left' or align=='center' or align=='right','invalid mirror_title text_align')
  local family=o.font_family or theme.font_family
  assert(type(family)=='string' and family:find('%S'),'invalid mirror_title font_family')
  local color=M.text._math_color(o.color==nil and theme.foreground or o.color)
  local shape=M.text.shapes(o.text,{font_family=family,font_size=px,font_weight=weight})
  local b=shape.ink_bounds
  assert(b.width>0 and b.height>0,'mirror_title requires visible glyph outlines')
  local scale=o.fit~=false and math.min(1,w/b.width) or 1
  local iw,h=b.width*scale,b.height*scale
  local offset=align=='center' and (w-iw)/2 or align=='right' and w-iw or 0
  local x=offset-b.x*scale
  local clear='#00'..color:sub(4)
  parent=parent.root or parent
  local root=parent:group{x=rootX,y=rootY,width=w,height=h+gap+h*compression,
    opacity=rootOpacity,name=o.name,layer_id=o.layer_id}
  local clock=M.state.time()
  -- Keep the original Bezier coordinates for identical settled edge coverage.
  local title=root:path{data=shape.path,x=x,y=-b.y*scale,scale=scale,fill=color}
  local reflection=root:path{data=shape.path,fill=color,scale_x=scale,scale_y=-scale*compression,
    x=clock:map(function(t)return x+drift*math.sin(2*math.pi*math.max(0,t-start)/period)end),
    y=h+gap+(b.y+b.height)*scale*compression,opacity=opacity,
    gradient=('linear-gradient(%s 0%%, %s 100%%)'):format(clear,color),
    gradient_start_x=b.x,gradient_end_x=b.x,gradient_start_y=b.y,gradient_end_y=b.y+b.height}
  return {root=root,parts={title=title,reflection=reflection},
    layout={width=w,height=h+gap+h*compression,ink_width=iw,font_size=px*scale,gap=gap,reflection_height=h*compression}}
end
H.named('mirror_title',function(parent,o,theme)
  return M._component_in_context(parent,function()return create(parent,o,theme)end)
end)
end
