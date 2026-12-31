
return function(M,H)
local function number(v,d,key,lo,hi,integer)
  if v==nil then v=d end
  assert(type(v)=='number' and v==v and math.abs(v)<math.huge and v>=lo and v<=hi and
    (not integer or v%1==0),'invalid glint_text '..key)
  return v
end
local allowed={text=true,x=true,y=true,width=true,font_family=true,font_size=true,font_weight=true,
  color=true,shine_color=true,start=true,period=true,strength=true,band_width=true,angle=true,
  sparkles=true,sparkle_size=true,fit=true,text_align=true,opacity=true,name=true,layer_id=true}
local function create(parent,o,theme)
  for k in pairs(o)do assert(allowed[k],'unsupported glint_text option: '..tostring(k))end
  assert(type(o.text)=='string' and o.text:find('%S') and not o.text:find('[\r\n]') and
    not o.text:find('\u{2028}',1,true) and not o.text:find('\u{2029}',1,true),
    'glint_text text must be nonempty and one line')
  local w=number(o.width,960,'width',1,100000)
  local px=number(o.font_size,96,'font_size',1,512,true)
  local weight=number(o.font_weight,500,'font_weight',1,1000,true)
  local start,period=number(o.start,0,'start',0,1e9),number(o.period,3,'period',.001,1e9)
  local strength=number(o.strength,.8,'strength',0,1)
  local angle=number(o.angle,-20,'angle',-60,60)*math.pi/180
  local count=number(o.sparkles,4,'sparkles',0,16,true)
  assert(o.fit==nil or type(o.fit)=='boolean','glint_text fit must be boolean')
  local align=o.text_align or 'left'
  assert(align=='left' or align=='center' or align=='right','invalid glint_text text_align')
  local family=o.font_family or theme.font_family
  assert(type(family)=='string' and family:find('%S'),'invalid glint_text font_family')
  local color=M.text._math_color(o.color or theme.foreground)
  local shine=M.text._math_color(o.shine_color==nil and '#ffffff' or o.shine_color)
  local shape=M.text.shapes(o.text,{font_family=family,font_size=px,font_weight=weight})
  local bounds=shape.ink_bounds
  assert(bounds.width>0 and bounds.height>0,'glint_text requires visible glyph outlines')
  local scale=o.fit~=false and math.min(1,w/bounds.width) or 1
  local iw,h=bounds.width*scale,bounds.height*scale
  local band=number(o.band_width,px*scale*.4,'band_width',.001,100000)
  local radius=number(o.sparkle_size,px*scale*.12,'sparkle_size',.001,10000)
  local offset=align=='center' and (w-iw)/2 or align=='right' and w-iw or 0
  local nx,ny=math.cos(angle),math.sin(angle)
  local extent=nx*iw/2+math.abs(ny)*h/2
  local alpha=tonumber(color:sub(2,3),16)
  local function mixed(amount)
    amount=amount*strength*tonumber(shine:sub(2,3),16)/255
    local c={alpha}
    for i=4,8,2 do
      local a,b=tonumber(color:sub(i,i+1),16),tonumber(shine:sub(i,i+1),16)
      c[#c+1]=math.floor(a+(b-a)*amount+.5)
    end
    return ('#%02x%02x%02x%02x'):format(table.unpack(c))
  end
  -- One painted path keeps coverage, counters and antialiased edge alpha intact.
  local gradient=('linear-gradient(%s 0%%, %s 25%%, %s 50%%, %s 75%%, %s 100%%)')
    :format(color,mixed(.35),mixed(1),mixed(.35),color)
  local visible={}
  for _,g in ipairs(shape.glyphs)do if g.path:length()>0 then visible[#visible+1]=g end end
  local stars={}
  for i=1,count do
    local g=visible[math.min(#visible,1+math.floor((i-.5)*#visible/count))]
    local point=g.path:sample(.12+.6*(i-1)/math.max(1,count-1))
    stars[i]={x=(g.x+point.x-bounds.x)*scale,y=(point.y-bounds.y)*scale}
  end
  parent=parent.root or parent
  local root=parent:group{x=o.x or 0,y=o.y or 0,width=w,height=h,opacity=o.opacity,name=o.name,layer_id=o.layer_id}
  local parts={sparkles={}}
  local clock=M.state.time()
  local function position(t)return -(extent+band)+2*(extent+band)*(math.max(0,t-start)/period%1)end
  -- Retain the original shaped coordinates: baking a translation into Bezier
  -- control points can change edge coverage in the GPU root solver.
  parts.ink=root:path{data=shape.path,x=offset-bounds.x*scale,y=-bounds.y*scale,
    scale=scale,fill=color,gradient=gradient,
    gradient_start_x=clock:map(function(t)return bounds.x+(iw/2+nx*(position(t)-band/2))/scale end),
    gradient_start_y=clock:map(function(t)return bounds.y+(h/2+ny*(position(t)-band/2))/scale end),
    gradient_end_x=clock:map(function(t)return bounds.x+(iw/2+nx*(position(t)+band/2))/scale end),
    gradient_end_y=clock:map(function(t)return bounds.y+(h/2+ny*(position(t)+band/2))/scale end)}
  local star=M._path_from_svg('M 0 -1 Q 0 0 -1 0 Q 0 0 0 1 Q 0 0 1 0 Q 0 0 0 -1 Z')
  for i,point in ipairs(stars)do
    local function pulse(t)
      if t<start then return 0 end
      local distance=nx*(point.x-iw/2)+ny*(point.y-h/2)-position(t)
      return math.max(0,1-math.abs(distance)/(band*.6+radius))^2
    end
    parts.sparkles[i]=root:path{data=star,x=offset+point.x,y=point.y,fill=shine,
      scale=clock:map(function(t)return radius*(.2+.8*pulse(t))end),
      opacity=clock:map(function(t)return strength*alpha/255*pulse(t)end)}
  end
  return {root=root,parts=parts,layout={width=w,height=h,ink_width=iw,font_size=px*scale}}
end
H.named('glint_text',function(parent,o,theme)
  return M._component_in_context(parent,function()return create(parent,o,theme)end)
end)
end
