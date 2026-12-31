
return function(M,H)
local function number(v,d,key,lo,hi,integer)
  if v==nil then v=d end
  assert(type(v)=='number' and v==v and math.abs(v)<math.huge and v>=lo and v<=hi and
    (not integer or v%1==0),'invalid orbit_rings '..key)
  return v
end
local function boolean(v,d,key)
  if v==nil then return d end
  assert(type(v)=='boolean','orbit_rings '..key..' must be boolean');return v
end
local allowed={text=true,x=true,y=true,width=true,height=true,font_family=true,font_size=true,font_weight=true,
  radius=true,inner_radius=true,rings=true,period=true,start=true,start_angle=true,clockwise=true,alternate=true,
  color=true,ring_colors=true,entrance_duration=true,opacity=true,name=true,layer_id=true}
local function create(parent,o,theme)
  for k in pairs(o)do assert(allowed[k],'unsupported orbit_rings option: '..tostring(k))end
  assert(type(o.text)=='string' and o.text:find('%S') and not o.text:find('[\r\n]'),
    'orbit_rings text must be nonempty and one line')
  local w,h=number(o.width,640,'width',1,100000),number(o.height,640,'height',1,100000)
  local radius=number(o.radius,math.min(w,h)*.44,'radius',.01,100000)
  local inner=number(o.inner_radius,radius*.4,'inner_radius',.01,radius)
  local count=number(o.rings,3,'rings',1,8,true)
  local period=number(o.period,12,'period',.001,1e9)
  local start=number(o.start,0,'start',0,1e9)
  local entrance=number(o.entrance_duration,.8,'entrance_duration',0,1e9)
  local angle=number(o.start_angle,-90,'start_angle',-1e9,1e9)%360
  local clockwise=boolean(o.clockwise,true,'clockwise') and 1 or -1
  local alternate=boolean(o.alternate,true,'alternate')
  local size=number(o.font_size,40,'font_size',1,512,true)
  local weight=number(o.font_weight,500,'font_weight',1,1000,true)
  local family=o.font_family or theme.font_family
  assert(type(family)=='string' and family:find('%S'),'invalid orbit_rings font_family')
  local color=M.text._math_color(o.color or theme.foreground)
  if o.ring_colors~=nil then
    assert(type(o.ring_colors)=='table','orbit_rings ring_colors must be an array')
    local entries=0
    for k in pairs(o.ring_colors)do
      assert(type(k)=='number' and k%1==0 and k>=1 and k<=count,'invalid orbit_rings ring color index')
      M.text._math_color(o.ring_colors[k]);entries=entries+1
    end
    assert(entries==#o.ring_colors,'orbit_rings ring_colors must be a dense array')
  end
  local records={}
  -- Measure every complete phrase before attaching any native nodes. Repeated
  -- phrases never collide across the seam and retain their original shaping.
  for i=1,count do
    local r=count==1 and radius or inner+(radius-inner)*(i-1)/(count-1)
    local px=math.max(1,math.floor(size*r/radius))
    local function shape(text)
      return M.text.shapes(text,{font_family=family,font_size=px,font_weight=weight})
    end
    local phrase=o.text..'   '
    local measured=shape(phrase)
    local circumference=2*math.pi*r
    if measured.width>circumference*.96 then
      px=math.max(1,math.floor(px*circumference*.96/measured.width));measured=shape(phrase)
    end
    assert(measured.width>0 and measured.width<=circumference,'orbit_rings text cannot fit the smallest ring')
    local copies=math.max(1,math.floor(circumference/measured.width))
    assert(#measured.glyphs*copies<=256,'orbit_rings supports at most 256 glyphs per ring')
    local text=phrase:rep(copies)
    local final=shape(text)
    assert(#final.glyphs<=256,'orbit_rings supports at most 256 glyphs per ring')
    records[i]={radius=r,font_size=px,text=text,spacing=math.max(0,(circumference-final.width)/math.max(1,#final.glyphs)),
      color=M.text._math_color(o.ring_colors and o.ring_colors[i] or color)}
  end
  parent=parent.root or parent
  local root=parent:group{x=o.x or 0,y=o.y or 0,width=w,height=h,opacity=o.opacity,name=o.name,layer_id=o.layer_id}
  local parts={rings={},text={}}
  local clock=M.state.time()
  for i,record in ipairs(records)do
    local direction=clockwise*(alternate and i%2==0 and -1 or 1)
    local ring=root:group{width=w,height=h,anchor_x=w/2,anchor_y=h/2,
      rotation=clock:map(function(t)return angle+direction*360*(math.max(0,t-start)/period%1)end),
      scale=clock:map(function(t)
        local p=entrance==0 and (t>=start and 1 or 0) or math.max(0,math.min(1,(t-start)/entrance))
        return .3+.7*(1-(1-p)^3)
      end),opacity=clock:map(function(t)
        return entrance==0 and (t>=start and 1 or 0) or math.max(0,math.min(1,(t-start)/entrance))
      end)}
    parts.rings[i]=ring
    parts.text[i]=M.components.text_on_path(ring,{text=record.text,width=w,height=h,preset='circle',
      radius=record.radius,start_angle=0,font_family=family,font_size=record.font_size,font_weight=weight,
      color=record.color,spacing=record.spacing,overflow='wrap'})
  end
  return {root=root,parts=parts,layout={width=w,height=h,radius=radius,inner_radius=inner,rings=count}}
end
H.named('orbit_rings',function(parent,o,theme)
  return M._component_in_context(parent,function()return create(parent,o,theme)end)
end)
end
