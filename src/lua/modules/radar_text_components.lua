
return function(M,H)
local tau=2*math.pi
local function number(value,fallback,label,lo,hi,integer)
  if value==nil then value=fallback end
  assert(type(value)=='number' and value==value and math.abs(value)<math.huge and
    (lo==nil or value>=lo) and (hi==nil or value<=hi) and (not integer or value%1==0),
    'invalid radar_text '..label)
  return value
end
local function boolean(value,fallback,label)
  if value==nil then return fallback end
  assert(type(value)=='boolean','radar_text '..label..' must be boolean')
  return value
end
local allowed={words=true,x=true,y=true,width=true,height=true,font_family=true,font_size=true,font_weight=true,
  color=true,accent=true,start=true,period=true,fade_duration=true,max_blur=true,center_x=true,center_y=true,
  start_angle=true,clockwise=true,show_scan=true,sweep_color=true,rings=true,extend_scan=true,opacity=true,name=true,layer_id=true}
local wordFields={text=true,x=true,y=true,font_size=true,font_weight=true,color=true,rotation=true}
local function create(parent,o,theme)
  for key in pairs(o) do assert(allowed[key],'unsupported radar_text option: '..tostring(key)) end
  parent=parent.root or parent
  assert(type(parent.group)=='function','radar_text requires a scene parent')
  local width,height=number(o.width,960,'width',1),number(o.height,540,'height',1)
  local fontSize=number(o.font_size,48,'font_size',1,4096,true)
  local fontWeight=number(o.font_weight,600,'font_weight',1,1000,true)
  local family=o.font_family or theme.font_family
  assert(type(family)=='string' and family:find('%S'),'invalid radar_text font_family')
  local start,period=number(o.start,0,'start',0),number(o.period,3,'period',0)
  assert(period>0,'radar_text period must be positive')
  local fade=number(o.fade_duration,.75*period,'fade_duration',0,period)
  assert(fade>0,'radar_text fade_duration must be positive')
  local maxBlur=number(o.max_blur,14,'max_blur',0,64)
  local cx=number(o.center_x,.5,'center_x',0,1)*width
  local cy=number(o.center_y,.5,'center_y',0,1)*height
  local startAngle=number(o.start_angle,-90,'start_angle')%360
  local direction=boolean(o.clockwise,true,'clockwise') and 1 or -1
  local show=boolean(o.show_scan,true,'show_scan')
  local rings=number(o.rings,3,'rings',0,8,true)
  local extended=boolean(o.extend_scan,false,'extend_scan')
  local outerRadius=math.min(width,height)*.45
  local color=M.text._math_color(o.color or theme.foreground)
  local sweep=M.text._math_color(o.sweep_color or o.accent or o.color or theme.accent)
  assert(type(o.words)=='table' and #o.words>=1 and #o.words<=128,'radar_text requires 1-128 words')
  local records={}
  for key in pairs(o.words) do
    assert(type(key)=='number' and key%1==0 and key>=1 and key<=#o.words,'radar_text words must be a dense array')
  end
  -- Validate and shape the whole layout before allocating retained scene nodes.
  for i=1,#o.words do
    local word=o.words[i]
    assert(type(word)=='table','radar_text word must be a record')
    for key in pairs(word) do assert(wordFields[key],'unsupported radar_text word option: '..tostring(key)) end
    assert(type(word.text)=='string' and word.text:find('%S'),'radar_text word text must be nonempty')
    local x,y=number(word.x,nil,'word x',0,width),number(word.y,nil,'word y',0,height)
    local shape=M.text.shapes(word.text,{font_family=family,
      font_size=number(word.font_size,fontSize,'word font_size',1,4096,true),
      font_weight=number(word.font_weight,fontWeight,'word font_weight',1,1000,true)})
    local theta=(x==cx and y==cy) and startAngle*math.pi/180 or math.atan(y-cy,x-cx)
    local phase=((direction*(theta-startAngle*math.pi/180))%tau)/tau
    if phase<1e-12 or phase>1-1e-12 then phase=0 end
    records[i]={x=x,y=y,path=shape.path,bounds=shape.path:bounds(),phase=phase,
      detected=extended or (x-cx)^2+(y-cy)^2<=outerRadius^2+1e-9,
      rotation=number(word.rotation,0,'word rotation')%360,
      color=word.color~=nil and M.text._math_color(word.color) or color}
  end
  local root=parent:group{x=o.x or 0,y=o.y or 0,width=width,height=height,opacity=o.opacity,name=o.name,layer_id=o.layer_id}
  local parts={words={},rings={},trail={}}
  local clock=M.state.time()
  local function bind(fn)return clock:map(fn)end
  local epsilon=math.min(1e-9,period*1e-7)
  local function age(t,phase)
    local elapsed,first=t-start,phase*period
    if elapsed<0 or elapsed+epsilon<first then return nil end
    local value=(elapsed-first)%period
    if value<epsilon or value>period-epsilon then return 0 end
    return value
  end
  local viewport=root:clip{width=width,height=height}
  for i=1,rings do
    local radius=outerRadius*i/rings
    parts.rings[i]=viewport:ellipse{x=cx-radius,y=cy-radius,width=2*radius,height=2*radius,
      fill='#00000000',stroke=sweep,stroke_width=1,opacity=show and .1 or 0}
  end
  local radius=extended and math.sqrt(math.max(cx,width-cx)^2+math.max(cy,height-cy)^2) or outerRadius
  local scan=viewport:group{x=cx,y=cy,anchor_x=0,anchor_y=0,
    rotation=bind(function(t)return startAngle+direction*360*(math.max(0,(t-start)/period)%1)end)}
  parts.scan=scan
  for i=1,12 do
    local a,b=-direction*(i-1)*math.pi/60,-direction*i*math.pi/60
    parts.trail[i]=scan:path{data=('M 0 0 L %.10g %.10g L %.10g %.10g Z')
      :format(radius*math.cos(a),radius*math.sin(a),radius*math.cos(b),radius*math.sin(b)),fill=sweep,
      opacity=bind(function(t)return show and t>=start and .18*(1-(i-1)/12)^1.6 or 0 end)}
  end
  parts.beam=scan:path{data=('M 0 0 L %.10g 0'):format(radius),stroke=sweep,stroke_width=2,
    opacity=bind(function(t)return show and t>=start and .9 or 0 end)}
  for i,word in ipairs(records) do
    local blurValue=bind(function(t)
      local value=age(t,word.phase)
      return value and maxBlur*math.min(1,value/fade) or 0
    end)
    local node=root:group{x=word.x-word.bounds.width/2,y=word.y-word.bounds.height/2,
      anchor_x=word.bounds.width/2,anchor_y=word.bounds.height/2,rotation=word.rotation,
      width=word.bounds.width,height=word.bounds.height,
      opacity=bind(function(t)
        local value=age(t,word.phase)
        return word.detected and value and value<fade and (1-value/fade)^2 or 0
      end),blur=blurValue,effects={{type='blur',radius=blurValue}}}
    node:path{data=word.path,x=-word.bounds.x,y=-word.bounds.y,fill=word.color}
    parts.words[i]=node
  end
  return {root=root,parts=parts,layout={width=width,height=height,center_x=cx,center_y=cy,
    radius=outerRadius,scan_radius=radius,word_count=#records}}
end
H.named('radar_text',function(parent,o,theme)
  return M._component_in_context(parent,function()return create(parent,o,theme)end)
end)
end
