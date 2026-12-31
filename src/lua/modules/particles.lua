
return function(M,R,hooks)
local P={defaults={count=32,size=12,lifetime=2}}
local function finite(v,key,low,high)
  assert(type(v)=='number' and v==v and math.abs(v)<math.huge,key..' must be finite')
  assert((not low or v>=low) and (not high or v<=high),key..' is out of range');return v
end
local function text(v,key) assert(type(v)=='string' and v:find('%S'),key..' must be a non-empty string') end
local function dense(v,key,maximum)
  assert(type(v)=='table' and #v>0 and #v<=maximum,key..' must be a non-empty dense array (max '..maximum..')')
  local n=0;for k in pairs(v) do assert(type(k)=='number' and k%1==0 and k>=1 and k<=#v,key..' must be dense');n=n+1 end
  assert(n==#v,key..' must be dense')
end
local function number(v,key,low,high,defer)
  if defer and R.is(v) then return end
  return finite(v,key,low,high)
end
local function range(v,key,low,high,defer)
  if type(v)=='table' and not R.is(v) then
    dense(v,key,2);assert(#v==2,key..' requires {minimum, maximum}')
    number(v[1],key,low,high,defer);number(v[2],key,low,high,defer)
    if not R.is(v[1]) and not R.is(v[2]) then assert(v[1]<=v[2],key..' minimum exceeds maximum') end
  else number(v,key,low,high,defer) end
end
local emitterKeys={point={x=true,y=true},line={x=true,y=true,x2=true,y2=true},
  box={x=true,y=true,width=true,height=true},circle={x=true,y=true,radius=true,edge=true},
  path={x=true,y=true,path=true}}
local function emitterOptions(kind,e,defer)
  assert(type(e)=='table' and not R.is(e),'emitter options must be a fixed table')
  local keys=assert(emitterKeys[kind],'unknown emitter type: '..tostring(kind))
  for key,v in pairs(e) do
    assert(keys[key],'unknown '..kind..' emitter parameter: '..tostring(key))
    if key=='path' then assert(getmetatable(v)=='Layercake.Path','path emitter requires a native Path')
    elseif key=='edge' then assert(type(v)=='boolean','emitter edge must be boolean')
    else number(v,'emitter '..key,(key=='width' or key=='height' or key=='radius') and 0 or nil,nil,defer) end
  end
  if kind=='path' then
    assert(getmetatable(e.path)=='Layercake.Path','path emitter requires a native Path')
    assert(e.path:length()>0,'path emitter requires a non-empty Path')
  end
end
M.emitter={}
for _,kind in ipairs{'point','line','box','circle','path'} do
  M.emitter[kind]=function(options)
    if options==nil then options={} end
    emitterOptions(kind,options,true)
    local params=R.copy(options)
    if kind=='path' then params.path=params.path:clone() end
    return {__layercake_type='particle-emitter',type=kind,params=params}
  end
end
local function emitter(e,defer)
  assert(type(e)=='table' and not R.is(e) and e.__layercake_type=='particle-emitter',
    'emitter must be a Layercake.emitter descriptor')
  for key in pairs(e) do
    assert(key=='__layercake_type' or key=='type' or key=='params','unknown emitter descriptor field: '..tostring(key))
  end
  emitterOptions(e.type,e.params,defer)
end
local function imageList(images)
  dense(images,'images',64);local total=0
  for _,image in ipairs(images) do
    if type(image)=='string' then text(image,'image source');total=total+1
    else
      assert(type(image)=='table' and not R.is(image),'image must be a source string or {src, probability}')
      for key in pairs(image) do assert(key=='src' or key=='probability','unknown image parameter: '..tostring(key)) end
      text(image.src,'image source');total=total+finite(image.probability==nil and 1 or image.probability,'image probability',0,1)
    end
  end
  assert(total>0,'image probabilities must have a positive total')
end
P.spec={count={1,512,'integer'},seed='seed',size={.1,128},lifetime={.05,60},colors='colors',
  emitter='emitter',emission={'continuous','burst'},rate={.01,4096,'fixed'},images='images',create='callback',sample='callback',
  speed={0,4096,'range'},direction={-360,360},spread={0,180},gravity_x={-4096,4096},gravity_y={-4096,4096},
  rotation={-360,360,'range'},spin={-4096,4096,'range'},scale={0,16,'range'},end_scale={0,16},
  opacity={0,1,'range'},fade_in={0,1},fade_out={0,1}}
function P.validate(p,defer)
  assert(type(p)=='table','custom particle options must be a table')
  for key,v in pairs(p) do
    local rule=assert(P.spec[key],'unknown custom style parameter: '..tostring(key))
    if rule=='callback' then assert(type(v)=='function',key..' must be a Lua function')
    elseif rule=='emitter' then emitter(v,defer)
    elseif rule=='images' then imageList(v)
    elseif rule=='colors' then dense(v,key,16);for _,color in ipairs(v) do text(color,key) end
    elseif rule=='seed' then
      assert(type(v)=='string' or type(v)=='number','seed must be a string or number');if type(v)=='number' then finite(v,key) end
    elseif type(rule[1])=='string' then
      local valid=false;for _,choice in ipairs(rule) do valid=valid or v==choice end;assert(valid,'invalid '..key)
    elseif rule[3]=='range' then range(v,key,rule[1],rule[2],defer)
    elseif rule[3]=='integer' or rule[3]=='fixed' then
      finite(v,key,rule[1],rule[2]);if rule[3]=='integer' then assert(v%1==0,key..' must be an integer') end
    else number(v,key,rule[1],rule[2],defer) end
  end
  assert(not (p.images and p.create),'custom particles accept images or create, not both')
  assert(not (p.emission=='burst' and p.rate~=nil),'rate only applies to continuous emission')
end
function P.prepare(p,meta)
  assert(not p.create or p.create==meta.create,'custom create must match the field\'s initial style')
  local prepared={images={},total=0}
  for _,image in ipairs(p.images or {}) do
    local src=hooks.asset(type(image)=='string' and image or image.src)
    local info=M._image_info(src);assert(type(info)=='table',info)
    local extent=math.max(info.width,info.height)
    prepared.total=prepared.total+(type(image)=='string' and 1 or image.probability==nil and 1 or image.probability)
    prepared.images[#prepared.images+1]={src=src,threshold=prepared.total,width=info.width/extent,height=info.height/extent}
  end
  return prepared
end
local function random(seed)
  return function(key,low,high)
    text(key,'random key');low=low==nil and 0 or finite(low,'random minimum');high=high==nil and 1 or finite(high,'random maximum')
    assert(low<=high,'random minimum exceeds maximum')
    return low+(high-low)*M.math.random(seed,key)
  end
end
function P.create(parent,p,index,capacity,width,height)
  p.create(parent,{index=index,count=p.count or P.defaults.count,capacity=capacity,width=1,height=1,
    field_width=width,field_height=height,seed=p.seed or 'particles',
    random=random(tostring(p.seed or 'particles')..':custom:create:'..index)})
  assert(#parent.children>0,'custom create must add particle content')
end
local function draw(v,key,fallback,rand)
  local value=v[key];if value==nil then return fallback end
  return type(value)=='table' and rand(key,value[1],value[2]) or value
end
local function origin(descriptor,w,h,rand)
  local kind=descriptor and descriptor.type or 'point'
  local e=descriptor and descriptor.params or {}
  if kind=='line' then
    local q=rand('origin');local x,y=e.x or 0,e.y or h/2
    return x+((e.x2 or w)-x)*q,y+((e.y2 or h/2)-y)*q
  elseif kind=='box' then return (e.x or 0)+rand('origin-x')*(e.width or w),(e.y or 0)+rand('origin-y')*(e.height or h)
  elseif kind=='circle' then
    local angle=rand('origin-angle',0,math.pi*2);local radius=(e.radius or math.min(w,h)/2)*(e.edge and 1 or math.sqrt(rand('origin-radius')))
    return (e.x or w/2)+math.cos(angle)*radius,(e.y or h/2)+math.sin(angle)*radius
  elseif kind=='path' then
    local point=e.path:sample(rand('origin'));return (e.x or 0)+point.x,(e.y or 0)+point.y
  end
  return e.x or w/2,e.y or h/2
end
local overrides={x=true,y=true,rotation=true,scale=true,scale_x=true,scale_y=true,opacity=true,fill=true,image_index=true}
function P.sample(b,p,elapsed,span,circle,tolerance)
  local meta=b.meta;local count=p.count or P.defaults.count;local size=p.size or P.defaults.size
  local life=p.lifetime or P.defaults.lifetime;local rate=p.rate or count/life
  -- Work in emission ticks so decimal timestamps select the new slot at a
  -- boundary (for example, 0.3 seconds at 10 Hz). Preserve fractional seeks.
  local ticks=elapsed*rate
  local nearest=math.floor(ticks+.5)
  if math.abs(ticks-nearest)<=math.min(1e-7,tolerance*rate) then ticks=nearest end
  local latest=math.floor(ticks)
  local colors=p.colors or {'#FFFFFF'};local prepared=b.custom;local values={}
  for i=1,meta.capacity do
    local v={x=0,y=0,rotation=0,scale=size,scale_x=1,scale_y=1,opacity=0,data=circle,fill=colors[1],gradient='',
      body_opacity=1,image_opacity=0,custom_opacity=0,src='',image_width=1,image_height=1};values[i]=v
    if i<=count and elapsed>0 and elapsed<span then
      local birth,cycle=0,0
      if p.emission~='burst' then
        cycle=math.floor((latest-(i-1))/count)
        birth=(i-1+cycle*count)/rate
      end
      local age=math.max(0,elapsed-birth)
      if birth>=0 and age<life-math.min(life*1e-7,tolerance) then
        local id=cycle*count+i;local rand=random(tostring(p.seed or 'particles')..':custom:'..id)
        local q=age/life;local x,y=origin(p.emitter,meta.width,meta.height,rand)
        local angle=math.rad((p.direction or -90)+rand('direction',-(p.spread or 0),p.spread or 0))
        local speed=draw(p,'speed',40,rand);local vx,vy=math.cos(angle)*speed,math.sin(angle)*speed
        v.x=x+vx*age+.5*(p.gravity_x or 0)*age*age;v.y=y+vy*age+.5*(p.gravity_y or 0)*age*age
        v.rotation=draw(p,'rotation',0,rand)+draw(p,'spin',0,rand)*age
        v.scale=size*draw(p,'scale',1,rand)*(1+((p.end_scale or 1)-1)*q)
        local fadeIn,fadeOut=p.fade_in or .1,p.fade_out or .3
        v.opacity=draw(p,'opacity',1,rand)*math.min(fadeIn>0 and math.min(1,q/fadeIn) or 1,fadeOut>0 and math.min(1,(1-q)/fadeOut) or 1)
        v.fill=colors[math.min(#colors,math.floor(rand('color',0,#colors))+1)]
        local imageIndex
        if #prepared.images>0 then
          local choice=rand('image',0,prepared.total)
          for index,image in ipairs(prepared.images) do if choice<image.threshold then imageIndex=index;break end end
        end
        if p.sample then
          local info={id=id,index=i,cycle=cycle,count=count,age=age,progress=q,lifetime=life,birth=birth,
            elapsed=elapsed,duration=span,width=meta.width,height=meta.height,origin_x=x,origin_y=y,
            velocity_x=vx+(p.gravity_x or 0)*age,velocity_y=vy+(p.gravity_y or 0)*age,
            size=size,x=v.x,y=v.y,rotation=v.rotation,scale=v.scale,scale_x=1,scale_y=1,opacity=v.opacity,fill=v.fill,
            image_index=imageIndex,image=imageIndex and prepared.images[imageIndex].src or nil,random=rand}
          local result=R.resolve(p.sample(info));assert(type(result)=='table','custom sample must return a property table')
          for key,value in pairs(result) do
            assert(overrides[key],'unknown custom sample property: '..tostring(key))
            if key=='fill' then text(value,key);v.fill=value
            elseif key=='image_index' then
              finite(value,key,1,#prepared.images);assert(value%1==0,'image_index must be an integer');imageIndex=value
            else
              finite(value,key,(key=='opacity' or key=='scale' or key=='scale_x' or key=='scale_y') and 0 or nil,key=='opacity' and 1 or nil)
              v[key]=value
            end
          end
        end
        for _,key in ipairs{'x','y','rotation','scale','scale_x','scale_y','opacity'} do finite(v[key],'particle '..key) end
        v.opacity=v.opacity*math.min(1,elapsed/.12,(span-elapsed)/.2)
        if imageIndex then
          local image=prepared.images[imageIndex];v.src=image.src;v.image_width=image.width;v.image_height=image.height
          v.body_opacity=0;v.image_opacity=1
        elseif p.create then v.body_opacity=0;v.custom_opacity=1 end
      end
    end
  end
  return values
end
return P
end
