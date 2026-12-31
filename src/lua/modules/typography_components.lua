
return function(M,H)
local R,finite,size,root,component=H.R,H.finite,H.size,H.root,H.component
local function positive(v,k,d)
 v=finite(v,k,d);assert(v>0 and v<=1e9,k..' must be positive and at most 1e9');return v
end
local function bounded(v,k,d,lo,hi)
 v=finite(v,k,d);assert(v>=lo and v<=hi,k..' is out of range');return v
end
local function color(v,k,d)
 if v==nil then return d end;assert(type(v)=='string' and v~='',k..' must be a color string');return v
end
local function dimensions(o,w,h)
 w,h=positive(o.width,'width',w),positive(o.height,'height',h)
 assert(w<=100000 and h<=100000,'typography dimensions exceed 100000 pixels');return w,h
end
local function fixed(s,initial,keys)
 for _,k in ipairs(keys) do assert(s[k]==initial[k],k..' is fixed at construction') end
end
local commonFixed={'width','height','name','font_family','font_weight','font_style','font_stretch'}
local function fonts(o,t,px)
 return {font_size=px,font_family=o.font_family or t.font_family,font_weight=o.font_weight or 600,
  font_style=o.font_style or 'normal',font_stretch=o.font_stretch or 100}
end
local function circle(w,h,o)
 local r=positive(o.radius,'radius',math.min(w,h)*.35)
 local cx,cy=finite(o.cx,'cx',w/2),finite(o.cy,'cy',h/2)
 local start=bounded(o.start_angle,'start_angle',-90,-360000,360000)*math.pi/180
 local p=M.path();local k=4/3*math.tan(math.pi/8)
 p:move_to(cx+r*math.cos(start),cy+r*math.sin(start))
 for j=0,3 do
  local a,b=start+j*math.pi/2,start+(j+1)*math.pi/2
  local x,y=cx+r*math.cos(a),cy+r*math.sin(a)
  local xx,yy=cx+r*math.cos(b),cy+r*math.sin(b)
  p:cubic_to(x-k*r*math.sin(a),y+k*r*math.cos(a),xx+k*r*math.sin(b),yy-k*r*math.cos(b),xx,yy)
 end
 return p:close()
end
H.named('text_on_path',function(parent,o,t)
 local initial=R.resolve(o);local w,h=dimensions(initial,640,360)
 assert(type(initial.text)=='string' and initial.text:find('%S'),'text_on_path requires nonempty one-line text')
 local px=bounded(initial.font_size,'font_size',32,1,512);assert(px%1==0,'font_size must be an integer')
 assert(initial.preset==nil or initial.preset=='circle','text_on_path preset must be circle')
 assert(not (initial.path and initial.preset),'choose a path or a circle preset')
 local path
 if initial.preset=='circle' then path=circle(w,h,initial)
 else
  assert(type(initial.path)=='userdata' and getmetatable(initial.path)=='Layercake.Path','text_on_path requires a Layercake.path or preset=circle')
  path=initial.path:clone()
 end
 local length=positive(path:length(),'path length')
 local shaped=M.text.shapes(initial.text,fonts(initial,t,px))
 assert(#shaped.glyphs>0 and #shaped.glyphs<=256,'text_on_path supports 1 to 256 graphemes')
 local overflow=initial.overflow or (initial.preset=='circle' and 'wrap' or 'hide')
 assert(overflow=='wrap' or overflow=='hide' or overflow=='error','overflow must be wrap, hide or error')
 assert(initial.show_path==nil or type(initial.show_path)=='boolean','show_path must be boolean')
 local function view(s)
  fixed(s,initial,commonFixed)
  fixed(s,initial,{'text','path','preset','radius','cx','cy','start_angle','font_size','overflow','show_path','path_color','path_width'})
  local spacing=bounded(s.spacing,'spacing',0,0,1000000)
  local offset=bounded(s.offset,'offset',0,-1e9,1e9)
  local normal=bounded(s.normal_offset,'normal_offset',0,-1000000,1000000)
  local align=s.align or 'start';assert(align=='start' or align=='center' or align=='end','align must be start, center or end')
  local span=shaped.width+(#shaped.glyphs-1)*spacing
  local start=offset+(align=='center' and (length-span)/2 or align=='end' and length-span or 0)
  if overflow=='error' then assert(start>=0 and start+span<=length,'text exceeds the path; reduce spacing or font_size') end
  local out={};local fill=color(s.color,'color',t.foreground)
  for i,g in ipairs(shaped.glyphs) do
   local distance=start+g.x+g.width/2+(i-1)*spacing
   local visible=overflow~='hide' or (distance-g.width/2>=0 and distance+g.width/2<=length)
   if overflow=='wrap' then distance=distance%length end
   local point=path:sample(distance/length,{constant_speed=true})
   local radians=point.rotation*math.pi/180
   out[i]={x=point.x-math.sin(radians)*normal,y=point.y+math.cos(radians)*normal,rotation=point.rotation,opacity=visible and 1 or 0,fill=fill}
  end
  return out
 end
 -- Resolve every content constraint before attaching any retained scene nodes.
 view(initial)
 local pathColor=initial.show_path and color(initial.path_color,'path_color',t.border)
 local pathWidth=initial.show_path and positive(initial.path_width,'path_width',1)
 local n=root(parent,o,w,h);local parts={glyphs={},by_id={}}
 if initial.show_path then parts.path=n:path{data=path,fill='#00000000',stroke=pathColor,stroke_width=pathWidth} end
 for i,g in ipairs(shaped.glyphs) do
  local holder=n:group{}
  local part={root=holder,ink=holder:path{data=g.path,x=-g.width/2,y=-shaped.ascent,fill=initial.color or t.foreground},text=g.text}
  parts.glyphs[i]=part;parts.by_id[tostring(i)]=part
 end
 local c,bind=component(n,parts,o,view)
 for i,p in ipairs(parts.glyphs) do
  bind(p.root,function(v)local g=v[i];return{x=g.x,y=g.y,rotation=g.rotation,opacity=g.opacity}end)
  bind(p.ink,function(v)return{fill=v[i].fill}end)
 end
 return c
end)
local function words(a)
 assert(type(a)=='table','words must be a dense array');local count=0
 for k in pairs(a) do assert(type(k)=='number' and k%1==0 and k>=1,'words must be a dense array');count=count+1 end
 assert(count==#a and count>=1 and count<=48,'word_cloud supports 1 to 48 words in a dense array')
 local seen={}
 for _,v in ipairs(a) do
  assert(type(v)=='table' and type(v.id)=='string' and v.id~='' and not seen[v.id],'words require unique nonempty string IDs');seen[v.id]=true
  assert(type(v.text)=='string' and v.text:find('%S') and not v.text:find('[\r\n]'),'word text must be nonempty and one line')
 end
 return a
end
-- A bounded guillotine rectangle pack uses measured maximum ink envelopes.
-- Fixed envelopes keep every center stationary for all weights and seek orders.
local function pack(shapes,w,h,padding,scale,scales)
 local order={};for i,s in ipairs(shapes) do
  local b=s.ink_bounds;local factor=scales and scales[i] or scale;order[i]={index=i,w=b.width*factor+padding*2,h=b.height*factor+padding*2}
 end
 table.sort(order,function(a,b) if a.w*a.h==b.w*b.h then return a.index<b.index end;return a.w*a.h>b.w*b.h end)
 local free={{x=0,y=0,w=w,h=h}};local cells={};local usedW,usedH=0,0
 for _,item in ipairs(order) do
  local best,score=nil,math.huge
  for j,b in ipairs(free) do if item.w<=b.w+1e-8 and item.h<=b.h+1e-8 then
   local candidate=b.w*b.h-item.w*item.h
   if candidate<score then best,score=j,candidate end
  end end
  if not best then return nil end
  local b=table.remove(free,best)
  cells[item.index]={x=b.x+item.w/2,y=b.y+item.h/2}
  usedW,usedH=math.max(usedW,b.x+item.w),math.max(usedH,b.y+item.h)
  local dw,dh=b.w-item.w,b.h-item.h
  if dw>dh then
   if dw>1e-8 then free[#free+1]={x=b.x+item.w,y=b.y,w=dw,h=b.h} end
   if dh>1e-8 then free[#free+1]={x=b.x,y=b.y+item.h,w=item.w,h=dh} end
  else
   if dw>1e-8 then free[#free+1]={x=b.x+item.w,y=b.y,w=dw,h=item.h} end
   if dh>1e-8 then free[#free+1]={x=b.x,y=b.y+item.h,w=b.w,h=dh} end
  end
 end
 for _,p in ipairs(cells) do p.x=p.x+(w-usedW)/2;p.y=p.y+(h-usedH)/2 end
 return cells
end
local function nativePath(value)
 return type(value)=='userdata' and getmetatable(value)=='Layercake.Path'
end
local function ellipsePath(w,h)
 local p=M.path();local k=.5522847498307936;local rx,ry=w/2,h/2
 return p:move_to(w,ry):cubic_to(w,ry+k*ry,rx+k*rx,h,rx,h)
  :cubic_to(rx-k*rx,h,0,ry+k*ry,0,ry):cubic_to(0,ry-k*ry,rx-k*rx,0,rx,0)
  :cubic_to(rx+k*rx,0,w,ry-k*ry,w,ry):close()
end
local function rectanglePath(w,h,r)
 r=math.min(r or 0,w/2,h/2)
 return M.path():move_to(r,0):line_to(w-r,0):quad_to(w,0,w,r):line_to(w,h-r)
  :quad_to(w,h,w-r,h):line_to(r,h):quad_to(0,h,0,h-r):line_to(0,r):quad_to(0,0,r,0):close()
end
local transformKeys={'x','y','scale_x','scale_y','rotation','anchor_x','anchor_y'}
local function shapeTransform(o)
 local out={}
 for _,k in ipairs(transformKeys) do out[k]=bounded(o[k],'shape child '..k,(k=='scale_x' or k=='scale_y') and 1 or 0,-1e9,1e9) end
 assert(out.scale_x~=0 and out.scale_y~=0,'shape child transforms must not be singular')
 return out
end
local function childOutline(callback)
 assert(type(callback)=='function','shape_children must be a callback')
 local result=M.path();local count=0
 local function collector(stack)
  local api={}
  local function attributes(o,allowed)
   assert(type(o)=='table' and not R.is(o),'shape child options must be a static property table')
   assert(not R.contains(o),'shape children must be static; animate word weights instead')
   local keys={fill=true,stroke=true,stroke_width=true,name=true}
   for _,k in ipairs(transformKeys) do keys[k]=true end
   for _,k in ipairs(allowed) do keys[k]=true end
   for k in pairs(o) do assert(keys[k],'unsupported shape child property: '..tostring(k)) end
   count=count+1;assert(count<=128,'shape_children supports at most 128 children including groups')
   return shapeTransform(o)
  end
  local function add(path,transform)
   path=path:transformed(transform)
   for i=#stack,1,-1 do path=path:transformed(stack[i]) end
   result=result:united(path)
   return api
  end
  function api:ellipse(o)
   local transform=attributes(o,{'width','height'})
   return add(ellipsePath(positive(o.width,'ellipse width'),positive(o.height,'ellipse height')),transform)
  end
  function api:rectangle(o)
   local transform=attributes(o,{'width','height','radius'})
   local w,h=positive(o.width,'rectangle width'),positive(o.height,'rectangle height')
   local r=bounded(o.radius,'rectangle radius',0,0,1e9)
   return add(rectanglePath(w,h,r),transform)
  end
  function api:path(o)
   local transform=attributes(o,{'data'});local data=o.data
   assert(nativePath(data) or type(data)=='string','shape path data must be a native Path or SVG path string')
   return add(nativePath(data) and data:clone() or M._path_from_svg(data),transform)
  end
  function api:group(o)
   local transform=attributes(o,{});assert(#stack<16,'shape child groups exceed depth 16')
   local nextStack={};for i,v in ipairs(stack) do nextStack[i]=v end;nextStack[#nextStack+1]=transform
   return collector(nextStack)
  end
  return setmetatable(api,{__index=function(_,key)
   error('unsupported shape child '..tostring(key)..'; use ellipse, rectangle, path or group',0)
  end,__metatable='Layercake.WordCloudShapeCollector'})
 end
 callback(collector({}))
 return result
end
local function cloudOutline(o,w,h)
 assert(not (o.shape~=nil and o.shape_children~=nil),'choose shape or shape_children, not both')
 local source=o.shape or 'grid'
 if o.shape_children~=nil then return childOutline(o.shape_children) end
 if source=='grid' then return nil end
 if source=='ellipse' then return ellipsePath(w,h) end
 if source=='cloud' then
  local left=ellipsePath(w*.40,h*.52):transformed{x=w*.07,y=h*.34}
  local top=ellipsePath(w*.42,h*.66):transformed{x=w*.24,y=h*.08}
  local right=ellipsePath(w*.38,h*.52):transformed{x=w*.56,y=h*.34}
  local base=ellipsePath(w*.70,h*.48):transformed{x=w*.15,y=h*.43}
  return left:united(top):united(right):united(base)
 end
 assert(nativePath(source),'shape must be grid, cloud, ellipse or a native Layercake.Path')
 return source:clone()
end
-- A finite candidate lattice, visited from the center out, packs maximum ink
-- envelopes inside filled geometry. Spatial bins avoid quadratic collision
-- scans; full rectangle containment (not center/corner sampling) respects holes.
local function shapePacker(shapes,w,h,padding,outline)
 local bounds=outline:bounds()
 local left,top=math.max(0,bounds.x),math.max(0,bounds.y)
 local right,bottom=math.min(w,bounds.x+bounds.width),math.min(h,bounds.y+bounds.height)
 assert(right>left and bottom>top,'word_cloud outline must have filled area inside component bounds')
 local bw,bh=right-left,bottom-top
 local candidates={}
 local columns,rows=48,36
 for row=0,rows do for column=0,columns do
  local x,y=left+bw*column/columns,top+bh*row/rows
  candidates[#candidates+1]={x=x,y=y,score=((x-left)/bw-.5)^2+((y-top)/bh-.5)^2,index=#candidates+1}
 end end
 table.sort(candidates,function(a,b)if a.score==b.score then return a.index<b.index end;return a.score<b.score end)
 -- The lattice is fixed in component coordinates. Extra contact candidates
 -- below let rectangles share exact padded edges instead of wasting grid gaps.
 return function(scale,scales)
  local order={}
  for i,s in ipairs(shapes) do
   local b=s.ink_bounds;local factor=scales and scales[i] or scale;order[i]={index=i,w=b.width*factor+padding*2,h=b.height*factor+padding*2}
  end
  table.sort(order,function(a,b)if a.w*a.h==b.w*b.h then return a.index<b.index end;return a.w*a.h>b.w*b.h end)
  local cells,placed,bins={},{},{}
  local binW,binH=bw/8,bh/8
  local function binRange(a)
   return math.floor((a.x-left)/binW),math.floor((a.y-top)/binH),math.floor((a.x+a.w-left)/binW),math.floor((a.y+a.h-top)/binH)
  end
  local function collides(a)
   local x0,y0,x1,y1=binRange(a)
   for y=y0,y1 do for x=x0,x1 do
    local list=bins[y*16+x]
    if list then for _,b in ipairs(list) do
     if a.x<b.x+b.w-1e-8 and a.x+a.w>b.x+1e-8 and a.y<b.y+b.h-1e-8 and a.y+a.h>b.y+1e-8 then return true end
    end end
   end end
   return false
  end
  local function insert(a)
   local x0,y0,x1,y1=binRange(a)
   for y=y0,y1 do for x=x0,x1 do local key=y*16+x;bins[key]=bins[key] or {};bins[key][#bins[key]+1]=a end end
  end
  for _,item in ipairs(order) do
   if item.w>bw or item.h>bh then return nil end
   local found
   local function attempt(cx,cy)
    local a={x=cx-item.w/2,y=cy-item.h/2,w=item.w,h=item.h}
    if a.x<left-1e-8 or a.y<top-1e-8 or a.x+a.w>right+1e-8 or a.y+a.h>bottom+1e-8 or collides(a) then return false end
    if not outline:contains_rect(a.x,a.y,a.w,a.h) then return false end
    found=a;return true
   end
   -- Exact contact candidates remove artificial lattice gaps. Trying all
   -- aligned edges before the fallback lattice also fills contour pockets.
   local contacts={}
   local function contact(x,y)
    contacts[#contacts+1]={x=x,y=y,score=((x-left)/bw-.5)^2+((y-top)/bh-.5)^2,index=#contacts+1}
   end
   for _,b in ipairs(placed)do
    for _,y in ipairs{b.y+b.h/2,b.y+item.h/2,b.y+b.h-item.h/2}do contact(b.x+b.w+item.w/2,y);contact(b.x-item.w/2,y)end
    for _,x in ipairs{b.x+b.w/2,b.x+item.w/2,b.x+b.w-item.w/2}do contact(x,b.y+b.h+item.h/2);contact(x,b.y-item.h/2)end
   end
   table.sort(contacts,function(a,b)if a.score==b.score then return a.index<b.index end;return a.score<b.score end)
   for _,point in ipairs(contacts)do if attempt(point.x,point.y)then break end end
   if not found then for _,point in ipairs(candidates)do if attempt(point.x,point.y)then break end end end
   if not found then return nil end
   insert(found);placed[#placed+1]=found;cells[item.index]={x=found.x+found.w/2,y=found.y+found.h/2}
  end
  return cells
 end
end
H.named('word_cloud',function(parent,o,t)
 local initial=R.resolve(o);local declared=words(initial.words)
 local w,h=dimensions(initial,640,360)
 local minimum=bounded(initial.min_font_size,'min_font_size',16,8,512)
 local maximum=bounded(initial.max_font_size,'max_font_size',48,minimum,512)
 assert(minimum%1==0 and maximum%1==0,'cloud font sizes must be integers')
 local padding=bounded(initial.padding,'padding',5,0,1000)
 local maxWeight=positive(initial.max_weight,'max_weight',100)
 local outline=cloudOutline(initial,w,h)
 local shaped,ceilings,hasCeilings={},{},false
 for i,v in ipairs(declared) do
  ceilings[i]=bounded(v.max_weight,'word max_weight',maxWeight,0,maxWeight)
  hasCeilings=hasCeilings or ceilings[i]~=maxWeight
  bounded(v.weight,'word weight',0,0,ceilings[i])
  shaped[i]=M.text.shapes(v.text,fonts(initial,t,maximum))
  local b=shaped[i].ink_bounds
  assert(b.width>0 and b.height>0,'cloud words must have visible vector glyphs')
 end
 local shapedPlacement=outline and shapePacker(shaped,w,h,padding,outline)
 local function placement(scale)
  local scales
  if hasCeilings then scales={};for i,ceiling in ipairs(ceilings)do scales[i]=(minimum+(maximum*scale-minimum)*math.sqrt(ceiling/maxWeight))/maximum end end
  if shapedPlacement then return shapedPlacement(scale,scales)end
  return pack(shaped,w,h,padding,scale,scales)
 end
 local layoutScale=1;local cells=placement(layoutScale)
 if not cells then
  local lo,hi=minimum/maximum,1
  cells=placement(lo)
  assert(cells,'word_cloud cannot fit all words at min_font_size; enlarge the area or reduce the word count')
  -- Bounded trials retain the largest successfully packed size without relying
  -- on pack success being monotone for heuristic partitions.
  layoutScale=lo
  local trials=outline and 16 or 24
  for trial=1,trials do
   local scale=1-(1-lo)*trial/trials
   local candidate=placement(scale)
   if candidate then cells,layoutScale=candidate,scale;break end
  end
 end
 local function view(s)
  fixed(s,initial,commonFixed)
  fixed(s,initial,{'min_font_size','max_font_size','max_weight','padding','shape','shape_children'})
  local current=words(s.words);assert(#current==#declared,'word count is fixed')
  local out={}
  for i,v in ipairs(current) do
   local original=declared[i]
   assert(v.id==original.id and v.text==original.text and v.max_weight==original.max_weight,'word IDs, order, text and max_weight are fixed')
   local weight=bounded(v.weight,'word weight',0,0,ceilings[i])
   local px=minimum+(maximum*layoutScale-minimum)*math.sqrt(weight/maxWeight)
   local scale=px/maximum;local b=shaped[i].ink_bounds
   out[i]={x=cells[i].x-b.width*scale/2,y=cells[i].y-b.height*scale/2,width=b.width*scale,height=b.height*scale,
    ink_x=-b.x*scale,ink_y=-b.y*scale,scale=scale,fill=color(v.color,'word color',color(s.color,'color',t.accent))}
  end
  return out
 end
 -- Resolve every content constraint before attaching any retained scene nodes.
 view(initial)
 local n=root(parent,o,w,h);local parts={words={},by_id={},outline=outline and outline:clone() or nil}
 for i,v in ipairs(declared) do
  local holder=n:group{};local p={root=holder,ink=holder:path{data=shaped[i].path,fill=v.color or initial.color or t.accent}}
  parts.words[i]=p;parts.by_id[v.id]=p
 end
 local c,bind=component(n,parts,o,view)
 for i,p in ipairs(parts.words) do
  bind(p.root,function(v)local a=v[i];return{x=a.x,y=a.y,width=a.width,height=a.height}end)
  bind(p.ink,function(v)local a=v[i];return{x=a.ink_x,y=a.ink_y,scale_x=a.scale,scale_y=a.scale,fill=a.fill}end)
 end
 return c
end)
end
