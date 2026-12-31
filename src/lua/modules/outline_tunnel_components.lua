
return function(M,H)
local function number(v,d,key,lo,hi,integer)
  if v==nil then v=d end
  assert(type(v)=='number' and v==v and math.abs(v)<math.huge and v>=lo and v<=hi and
    (not integer or v%1==0),'invalid outline_tunnel '..key)
  return v
end
local allowed={text=true,x=true,y=true,width=true,font_family=true,font_size=true,font_weight=true,
  color=true,outline_color=true,echoes=true,spread=true,strength=true,stroke_width=true,period=true,start=true,
  fit=true,text_align=true,opacity=true,name=true,layer_id=true}
local function create(parent,o,theme)
  for k in pairs(o)do assert(allowed[k],'unsupported outline_tunnel option: '..tostring(k))end
  assert(type(o.text)=='string' and o.text:find('%S') and not o.text:find('[\r\n]') and
    not o.text:find('\u{2028}',1,true) and not o.text:find('\u{2029}',1,true),
    'outline_tunnel text must be nonempty and one line')
  local w=number(o.width,960,'width',1,100000)
  local px=number(o.font_size,96,'font_size',1,512,true)
  local weight=number(o.font_weight,500,'font_weight',1,1000,true)
  local count=number(o.echoes,4,'echoes',1,8,true)
  local spread=number(o.spread,1.6,'spread',0,4)
  local strength=number(o.strength,.45,'strength',0,1)
  local stroke=number(o.stroke_width,1.5,'stroke_width',.1,20)
  local period=number(o.period,4,'period',.001,1e9)
  local start=number(o.start,0,'start',0,1e9)
  local rootX=number(o.x,0,'x',-1e9,1e9)
  local rootY=number(o.y,0,'y',-1e9,1e9)
  local rootOpacity=number(o.opacity,1,'opacity',0,1)
  assert(o.fit==nil or type(o.fit)=='boolean','outline_tunnel fit must be boolean')
  local align=o.text_align==nil and 'left' or o.text_align
  assert(align=='left' or align=='center' or align=='right','invalid outline_tunnel text_align')
  local family=o.font_family==nil and theme.font_family or o.font_family
  assert(type(family)=='string' and family:find('%S'),'invalid outline_tunnel font_family')
  local color=M.text._math_color(o.color==nil and theme.foreground or o.color)
  local outline=M.text._math_color(o.outline_color==nil and color or o.outline_color)
  local shape=M.text.shapes(o.text,{font_family=family,font_size=px,font_weight=weight})
  local b=shape.ink_bounds
  assert(b.width>0 and b.height>0,'outline_tunnel requires visible glyph outlines')
  local scale=o.fit~=false and math.min(1,w/b.width) or 1
  local iw,h=b.width*scale,b.height*scale
  local offset=align=='center' and (w-iw)/2 or align=='right' and w-iw or 0
  local cx,cy=b.x+b.width/2,b.y+b.height/2
  parent=parent.root or parent
  local root=parent:group{x=rootX,y=rootY,width=w,height=h,opacity=rootOpacity,name=o.name,layer_id=o.layer_id}
  local parts={echoes={},outlines={}}
  local clock=M.state.time()
  for i=1,count do
    local function phase(t)return (math.max(0,t-start)/period+(i-1)/count)%1 end
    local zoom=clock:map(function(t)return 1+spread*phase(t)end)
    local echo=root:group{x=offset+iw/2,y=h/2,scale=zoom,
      opacity=clock:map(function(t)
        local u=phase(t)
        return strength*math.min(1,math.max(0,t-start)/(.2*period))*(1-u)^2*math.min(1,u*8)
      end)}
    parts.echoes[i]=echo
    parts.outlines[i]=echo:path{data=shape.path,x=-cx*scale,y=-cy*scale,scale=scale,
      fill='#00000000',stroke=outline,stroke_width=zoom:map(function(z)return stroke/(scale*z)end)}
  end
  -- Original shaped coordinates and node transforms preserve native coverage.
  parts.title=root:path{data=shape.path,x=offset-b.x*scale,y=-b.y*scale,scale=scale,fill=color}
  return {root=root,parts=parts,layout={width=w,height=h,ink_width=iw,font_size=px*scale}}
end
H.named('outline_tunnel',function(parent,o,theme)
  return M._component_in_context(parent,function()return create(parent,o,theme)end)
end)
end
