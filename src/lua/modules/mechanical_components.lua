
return function(M,H)
local R=H.R
local named,finite,size,rect,label,root,component=H.named,H.finite,H.size,H.rect,H.label,H.root,H.component
local function dense(a,k,limit)
 assert(type(a)=='table',k..' must be a dense array');local count=0
 for i in pairs(a) do assert(type(i)=='number' and i%1==0 and i>=1 and i<=#a,k..' must be a dense array');count=count+1 end
 assert(count==#a and count<=(limit or 64),k..' exceeds capacity or is sparse');return a
end
local function str(v,k,d) if v==nil then return d or '' end;assert(type(v)=='string',k..' must be a string');return v end
local function pos(v,k,d) v=finite(v,k,d);assert(v>=0,k..' must be nonnegative');return v end
local function clamp(v) return math.max(0,math.min(1,v)) end
local function fixed(s,o,w,h,keys)
 assert((s.width==nil or s.width==w) and (s.height==nil or s.height==h),'layout dimensions are fixed')
 for _,k in ipairs(keys or {}) do assert(s[k]==o[k],k..' is fixed at construction') end
end
local function characters(s,limit)
 local out={};assert(utf8.len(s),'board text must be valid UTF-8')
 for _,cp in utf8.codes(s) do assert(cp>=32 and cp~=127,'board text cannot contain control characters');out[#out+1]=utf8.char(cp) end
 assert(#out<=limit,'board text exceeds its fixed cell capacity');return out
end
named('split_flap_board',function(parent,o,t)
 local columns=H.integer(o.columns,'columns',8,64);local rows=H.integer(o.rows,'rows',1,16)
 local count=columns*rows;assert(count<=256,'split_flap_board supports at most 256 cells')
 local function values(s,ctx)
  local from=characters(str(s.from,'from'),count);local to=characters(str(s.to,'to',s.from or ''),count)
  local start=finite(s.start,'start',0);local duration=finite(s.duration,'duration',.6);assert(duration>0,'duration must be positive')
  local stagger=pos(s.stagger,'stagger',.05);local span=finite(duration+stagger*(count-1),'board transition span')
  local elapsed=s.progress~=nil and clamp(finite(s.progress,'progress'))*span or (ctx.time or 0)-start
  return from,to,duration,stagger,elapsed,str(s.caption,'caption')
 end
 values(R.resolve(o),{time=0})
 local captionH=size(o,'caption_height',26)
 local w,h=size(o,'width',480),size(o,'height',rows*88+captionH)
 local gap=size(o,'gap',5);local padding=size(o,'padding',10)
 local cw,ch=(w-padding*2-gap*(columns-1))/columns,(h-padding*2-captionH-gap*(rows-1))/rows
 assert(cw>=12 and ch>=20,'split_flap_board cells require at least 12 by 20 pixels')
 local hinge=ch/2;local px=math.floor(size(o,'font_size',math.min(cw*.85,ch*.65)))
 assert(px>=1 and px<=4096,'font_size must be 1 to 4096')
 local family=str(o.font_family,'font_family',t.mono_family)
 local weight=finite(o.font_weight,'font_weight',600)
 assert(weight%1==0 and weight>=1 and weight<=1000,'font_weight must be an integer from 1 to 1000')
 -- Validate native shaping before any root or cell is attached to the parent.
 M.text.shapes(' ',{font_family=family,font_size=px,font_weight=weight})
 local perspective=size(o,'perspective',math.max(1024,ch*8));assert(perspective>ch,'perspective must exceed cell height')
 local color=o.color or t.foreground;local fill=o.cell_color or '#242a34'
 local function depth(s)
  local thickness=finite(s.flap_thickness,'flap_thickness',math.max(.6,math.min(4,ch*.028,cw*.12)))
  assert(thickness>0 and thickness<=math.min(cw,hinge)*.25,'flap_thickness must be positive and at most one quarter of the smaller flap dimension')
  local shadow=finite(s.shadow_strength,'shadow_strength',.65);assert(shadow>=0 and shadow<=1,'shadow_strength must be between 0 and 1')
  return thickness,shadow
 end
 depth(R.resolve(o))
 local n=root(parent,o,w,h);local parts={cells={}}
 parts.background=rect(n,0,0,w,h,o.background_color or t.surface,10)
 parts.caption=label(n,'',padding,h-captionH-3,w-2*padding,captionH,t,o.caption_font_size or 12,t.muted)
 parts.viewport=n:clip{width=w,height=h-captionH}
 local upperPath=M.geometry.polyline({0,0,cw,0,cw,hinge,0,hinge},true)
 local lowerPath=M.geometry.polyline({0,hinge,cw,hinge,cw,ch,0,ch},true)
 local glyphCache,cacheOrder={},{}
 local function glyph(char)
  if glyphCache[char] then return glyphCache[char] end
  local shape=M.text.shapes(char,{font_family=family,font_size=px,font_weight=weight})
  local bounds=shape.ink_bounds
  local x,y=(cw-bounds.width)/2-bounds.x,(ch-bounds.height)/2-bounds.y
  local result={path=shape.path,x=x,y=y,
   top=shape.path:clip_rect(-x,-y,cw,hinge),bottom=shape.path:clip_rect(-x,hinge-y,cw,hinge)}
  if #cacheOrder>=256 then glyphCache[table.remove(cacheOrder,1)]=nil end
  glyphCache[char]=result;cacheOrder[#cacheOrder+1]=char;return result
 end
 for i=1,count do
  local g=parts.viewport:group{x=padding+((i-1)%columns)*(cw+gap),y=padding+math.floor((i-1)/columns)*(ch+gap),width=cw,height=ch}
  local p={root=g}
  rect(g,0,0,cw,ch,fill,3)
  p.upper_clip=g:clip{width=cw,height=hinge}
  p.lower_clip=g:clip{y=hinge,width=cw,height=hinge}
  p.upper=p.upper_clip:path{fill=color}
  p.lower=p.lower_clip:path{fill=color}
  -- Compartments borrow one quarter of each existing gap per side. The
  -- remaining half-gap stays clear even during simultaneous raised turns.
  p.compartment=g:clip{x=-gap/4,y=-gap/4,width=cw+gap/2,height=ch+gap/2}
  p.depth_layer=p.compartment:group{x=gap/4,y=gap/4,width=cw,height=ch}
  local layer=p.depth_layer
  p.shadow_soft=layer:path{fill='#000000'};p.shadow=layer:path{fill='#000000'}
  p.contact_shadow=rect(layer,0,hinge-3,cw,6,'#000000',1,{opacity=0})
  -- The moving slabs are outside the fixed leaf clips. Their object-space
  -- glyph halves share the exact same projective transform as their faces.
  p.front=layer:group{width=cw,height=ch};p.back=layer:group{width=cw,height=ch}
  for _,side in ipairs{'front','back'} do
   local holder=p[side]
   p[side..'_left']=holder:path{fill='#111824'}
   p[side..'_right']=holder:path{fill='#425064'}
   p[side..'_edge']=holder:path{fill=side=='front' and '#66778e' or '#3d4b61'}
   p[side..'_surface']=holder:path{fill=fill}
   p[side..'_glyph']=holder:path{fill=color}
   p[side..'_shade']=holder:path{fill='#000000'}
   p[side..'_glint']=holder:path{fill='#ffffff'}
  end
  p.settled_clip=g:clip{width=cw,height=ch}
  p.settled=p.settled_clip:path{fill=color}
  p.hinge=rect(g,0,hinge-.65,cw,1.3,o.hinge_color or '#10151d',0)
  p.pin_left=rect(g,0,hinge-2,2,4,o.pin_color or t.muted,1)
  p.pin_right=rect(g,cw-2,hinge-2,2,4,o.pin_color or t.muted,1)
  parts.cells[i]=p
 end
 local function polygon(points)
  local commands={};for i,p in ipairs(points)do commands[i]=(i==1 and 'M %.6f %.6f' or 'L %.6f %.6f'):format(p.x,p.y)end
  return table.concat(commands,' ')..' Z'
 end
 local function slab(angle,lower,thickness)
  local a=math.rad(angle);local sn,cs=math.sin(a),math.cos(a);local half=thickness/2
  local function point(x,y,z)
   local yy=(y-hinge)*cs-z*sn;local zz=(y-hinge)*sn+z*cs-half
   local scale=perspective/(perspective-zz)
   return {x=cw/2+(x-cw/2)*scale,y=hinge+yy*scale,z=zz,world_x=x,world_y=hinge+yy}
  end
  local free=lower and ch or 0
  local f={point(0,free,half),point(cw,free,half),point(cw,hinge,half),point(0,hinge,half)}
  local b={point(0,free,-half),point(cw,free,-half),point(cw,hinge,-half),point(0,hinge,-half)}
  local shade=(lower and .27 or .70)*math.abs(sn)
  return {edge=polygon{f[1],f[2],b[2],b[1]},left=polygon{f[4],f[1],b[1],b[4]},right=polygon{f[2],f[3],b[3],b[2]},
   shade=shade,glint=(lower and .07 or .025)*math.abs(sn),points=f}
 end
 local function shadowOf(face,spread)
  local points={};for i,p in ipairs(face.points)do local z=math.max(0,p.z)
   points[i]={x=p.world_x+z*.20+((i==1 or i==4) and -spread or spread),
    y=p.world_y+z*.52+((i<=2) and spread or -spread)}
  end;return polygon(points)
 end
 local c,bind=component(n,parts,o,function(s,ctx)
  fixed(s,o,w,h,{'columns','rows','gap','padding','caption_height','font_size','font_family','font_weight','perspective'})
  local from,to,duration,stagger,elapsed,caption=values(s,ctx)
  local thickness,shadow=depth(s)
  local out={cells={},caption=caption}
  for i=1,count do
   local a,b=from[i] or ' ',to[i] or ' ';local p=a==b and 1 or clamp((elapsed-(i-1)*stagger)/duration)
   local ga,gb=glyph(a),glyph(b)
   local angleFront=-math.min(1,p*2)*90;local angleBack=(1-math.max(0,p*2-1))*90
   local fs,bs=slab(angleFront,false,thickness),slab(angleBack,true,thickness)
   local active=p<.5 and fs or bs;local raised=p>0 and p<1 and math.sin(math.pi*p) or 0
   out.cells[i]={old=a,new=b,ga=ga,gb=gb,front=p<.5 and 1 or 0,back=p>=.5 and 1 or 0,
    edge_opacity=p>0 and p<1 and 1 or 0,fs=fs,bs=bs,moving=p>0 and p<1 and 1 or 0,settled=p==0 and ga or gb,
    shadow=shadowOf(active,0),soft_shadow=shadowOf(active,2+raised*3),
    shadow_opacity=shadow*.52*raised,soft_opacity=shadow*.20*raised,contact=shadow*.27*raised,
    front_surface=upperPath:rotate_x(angleFront,cw/2,hinge,perspective,thickness/2,-thickness/2),
    back_surface=lowerPath:rotate_x(angleBack,cw/2,hinge,perspective,thickness/2,-thickness/2),
    front_path=ga.top:rotate_x(angleFront,cw/2-ga.x,hinge-ga.y,perspective,thickness/2,-thickness/2),
    back_path=gb.bottom:rotate_x(angleBack,cw/2-gb.x,hinge-gb.y,perspective,thickness/2,-thickness/2)}
  end;return out
 end)
 bind(parts.caption,function(v)return{text=v.caption}end)
 for i,p in ipairs(parts.cells) do
  bind(p.upper,function(v)local a=v.cells[i];return{data=a.gb.path,x=a.gb.x,y=a.gb.y,opacity=a.moving}end)
  bind(p.lower,function(v)local a=v.cells[i];return{data=a.ga.path,x=a.ga.x,y=a.ga.y-hinge,opacity=a.moving}end)
  bind(p.settled,function(v)local a=v.cells[i];return{data=a.settled.path,x=a.settled.x,y=a.settled.y,opacity=1-a.moving}end)
  bind(p.front,function(v)return{opacity=v.cells[i].front}end);bind(p.back,function(v)return{opacity=v.cells[i].back}end)
  bind(p.shadow,function(v)local a=v.cells[i];return{data=a.shadow,opacity=a.shadow_opacity}end)
  bind(p.shadow_soft,function(v)local a=v.cells[i];return{data=a.soft_shadow,opacity=a.soft_opacity}end)
  bind(p.contact_shadow,function(v)return{opacity=v.cells[i].contact}end)
  for _,side in ipairs{'front','back'}do
   local key=side=='front' and 'fs' or 'bs'
   bind(p[side..'_surface'],function(v)return{data=v.cells[i][side..'_surface']}end)
   bind(p[side..'_shade'],function(v)local a=v.cells[i];return{data=a[side..'_surface'],opacity=a[key].shade}end)
   bind(p[side..'_glint'],function(v)local a=v.cells[i];return{data=a[side..'_surface'],opacity=a[key].glint}end)
   for _,edge in ipairs{'edge','left','right'}do
    bind(p[side..'_'..edge],function(v)local a=v.cells[i];return{data=a[key][edge],opacity=a.edge_opacity}end)
   end
  end
  bind(p.front_glyph,function(v)local a=v.cells[i];return{data=a.front_path,x=a.ga.x,y=a.ga.y,opacity=a.moving}end)
  bind(p.back_glyph,function(v)local a=v.cells[i];return{data=a.back_path,x=a.gb.x,y=a.gb.y,opacity=a.moving}end)
 end
 return c
end)
local function records(v)
 local seen={};for _,a in ipairs(dense(v,'parts',64)) do
  assert(type(a)=='table' and type(a.id)=='string' and a.id~='' and not seen[a.id],'parts require unique nonempty string IDs');seen[a.id]=true
 end;assert(#v>0,'exploded_view needs at least one authored part');return v
end
local function pose(v,k)
 assert(v==nil or type(v)=='table',k..' must be a pose table');v=v or {}
 return {x=finite(v.x,k..'.x',0),y=finite(v.y,k..'.y',0),rotation=finite(v.rotation,k..'.rotation',0)}
end
named('exploded_view',function(parent,o,t)
 local initial=R.copy(records(R.resolve(o.parts or {})))
 local w,h=size(o,'width',520),size(o,'height',320)
 local captionH=size(o,'caption_height',28);local labelW=size(o,'label_width',130);local labelH=size(o,'label_height',26)
 assert(labelW>0 and labelH>0,'label dimensions must be positive')
 finite(R.resolve(o.progress),'progress',0);str(R.resolve(o.caption),'caption')
 for _,a in ipairs(initial) do
  assert(size(a,'width',100)>0 and size(a,'height',60)>0,'part dimensions must be positive')
  assert(a.content==nil or type(a.content)=='function','part content must be a callback')
  pose(a.assembled,'assembled');pose(a.exploded,'exploded')
  finite(a.label_x,'label_x',w-labelW-12);finite(a.label_y,'label_y',0);str(a.label,'part label',a.id)
 end
 local n=root(parent,o,w,h);local parts={items={},by_id={}}
 -- Leaders are beneath product artwork. Labels stay above it.
 for i,a in ipairs(initial) do
  local pw,ph=size(a,'width',100),size(a,'height',60);assert(pw>0 and ph>0,'part dimensions must be positive')
  assert(a.content==nil or type(a.content)=='function','part content must be a callback')
  pose(a.assembled,'assembled');pose(a.exploded,'exploded')
  parts.items[i]={leader=n:path{fill='#00000000',stroke=a.leader_color or o.leader_color or t.muted,stroke_width=1.2},width=pw,height=ph}
 end
 for i,a in ipairs(initial) do
  local p=parts.items[i];p.root=n:group{width=p.width,height=p.height,anchor_x=p.width/2,anchor_y=p.height/2}
  p.content=p.root:group{width=p.width,height=p.height}
  if a.content then a.content(p.content,R.copy(a)) else p.surface=rect(p.content,0,0,p.width,p.height,a.fill or t.surface_alt,a.radius or 8) end
  parts.by_id[a.id]=p
 end
 for i,a in ipairs(initial) do local p=parts.items[i]
  p.label=label(n,'',0,0,labelW,labelH,t,o.font_size or 13,a.label_color or t.foreground)
  p.anchor=n:ellipse{width=4,height=4,fill=a.leader_color or o.leader_color or t.muted}
 end
 parts.caption=label(n,'',12,h-captionH,w-24,captionH,t,o.caption_font_size or 12,t.muted)
 local c,bind=component(n,parts,o,function(s)
  fixed(s,o,w,h,{'caption_height','label_width','label_height','font_size'})
  local items=records(s.parts or {});assert(#items==#initial,'part count is fixed')
  local progress=clamp(finite(s.progress,'progress',0));local output={caption=str(s.caption,'caption'),items={}}
  for i,a in ipairs(items) do
   local before=initial[i];local p=parts.items[i]
   assert(a.id==before.id,'part IDs and order are fixed')
   assert(size(a,'width',100)==p.width and size(a,'height',60)==p.height and a.content==before.content,'part dimensions and content callbacks are fixed')
   local assembled,exploded=pose(a.assembled,'assembled'),pose(a.exploded,'exploded')
   local function lerp(k) return finite(assembled[k]*(1-progress)+exploded[k]*progress,'interpolated '..k) end
   local x,y,rotation=lerp('x'),lerp('y'),lerp('rotation')
   local lx=finite(a.label_x,'label_x',w-labelW-12);local ly=finite(a.label_y,'label_y',12+(i-1)*32)
   local cx,cy=finite(x+p.width/2,'part center x'),finite(y+p.height/2,'part center y')
   local edge=lx>cx and lx or lx+labelW;local labelY=ly+labelH/2
   output.items[i]={x=x,y=y,rotation=rotation,cx=cx,cy=cy,lx=lx,ly=ly,
    label=str(a.label,'part label',a.id),opacity=a.visible==false and 0 or 1,
    leader=('M %g %g L %g %g L %g %g'):format(cx,cy,edge+(lx>cx and -12 or 12),labelY,edge,labelY),
    leader_opacity=a.show_label==false and 0 or progress}
  end;return output
 end)
 bind(parts.caption,function(v)return{text=v.caption}end)
 for i,p in ipairs(parts.items) do
  bind(p.root,function(v)local a=v.items[i];return{x=a.x,y=a.y,rotation=a.rotation,opacity=a.opacity}end)
  bind(p.leader,function(v)local a=v.items[i];return{data=a.leader,opacity=a.leader_opacity*a.opacity}end)
  bind(p.anchor,function(v)local a=v.items[i];return{x=a.cx-2,y=a.cy-2,opacity=a.leader_opacity*a.opacity}end)
  bind(p.label,function(v)local a=v.items[i];return{x=a.lx,y=a.ly,text=a.label,opacity=a.leader_opacity*a.opacity}end)
 end;return c
end)
end
