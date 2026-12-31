
return function(M,H)
local U,R={},H.R
function U.number(v,k,d,lo,hi)
 v=H.finite(v,k,d);assert((lo==nil or v>=lo) and (hi==nil or v<=hi),k..' is out of range');return v
end
function U.integer(v,k,d,lo,hi)v=U.number(v,k,d,lo,hi);assert(v%1==0,k..' must be an integer');return v end
function U.boolean(v,k,d)if v==nil then v=d end;assert(type(v)=='boolean',k..' must be boolean');return v end
function U.string(v,k,d)
 if v==nil then v=d or '' end
 assert(type(v)=='string' and #v<=65536 and utf8.len(v),k..' must be valid UTF-8 text up to 65536 bytes');return v
end
function U.color(v,d)return M.text._math_color(U.string(v,'color',d))end
function U.array(v,k,lo,hi)
 assert(type(v)=='table',k..' must be an array');local count=0
 for index in pairs(v)do assert(type(index)=='number' and index%1==0 and index>=1,k..' must be a dense array');count=count+1 end
 assert(count==#v and count>=(lo or 0) and count<=(hi or 512),k..' count is out of range')
 for i=1,count do assert(v[i]~=nil,k..' must be a dense array')end;return v
end
function U.records(v,k,d,lo,hi)
 if v==nil then v=d end;v=U.array(v,k,lo,hi);local seen={}
 for _,a in ipairs(v)do
  assert(type(a)=='table',k..' entries must be tables');local id=U.string(a.id,k..' ID')
  assert(id~='' and not seen[id],k..' needs unique nonempty string IDs');seen[id]=true
 end;return v
end
function U.same_records(a,b,k)
 assert(#a==#b,k..' count is fixed');for i,v in ipairs(a)do assert(v.id==b[i].id,k..' IDs and order are fixed')end
end
function U.clamp(v,lo,hi)return math.max(lo or 0,math.min(hi or 1,v))end
function U.path(points,closed)
 local out={};for i,p in ipairs(points)do out[i]=(i==1 and 'M %.10g %.10g' or 'L %.10g %.10g'):format(p[1],p[2])end
 return table.concat(out,' ')..(closed and ' Z' or '')
end
function U.text(value,x,y,w,h,t,o)
 o=o or {};value=U.string(value,'text');w=U.number(w,'text width',nil,.001,16384);h=U.number(h,'text height',nil,.001,16384)
 local family=U.string(o.font_family,'font_family',t.font_family);assert(family:find('%S'),'font_family must be nonempty')
 -- Secondary labels may be scaled down by a builder; keep their fitted type readable.
 local px=math.max(8,U.integer(o.font_size,'font_size',16,1,512));local weight=U.integer(o.font_weight,'font_weight',500,1,1000)
 local lines=U.integer(o.lines,'lines',1,1,128);local align=U.string(o.align,'align','left')
 assert(align=='left' or align=='center' or align=='right','invalid text alignment')
 local truncate=U.boolean(o.truncate,'truncate',true)
 local fit=M.text.fit_text(value,{width=w,height=h,font_family=family,font_weight=weight,min_font_size=math.min(8,px),max_font_size=px,
  wrap=lines>1 and 'word' or 'none',max_lines=lines})
 if not truncate then assert(fit.text==value,'text cannot fit without truncation')end
 return{text=fit.text,x=U.number(x,'text x',0),y=U.number(y,'text y',0),width=w,height=h,font_size=fit.font_size,
  font_family=family,font_weight=weight,color=U.color(o.color,t.foreground),text_align=align,vertical_align='center',wrap=lines>1 and 'word' or 'none'}
end
function U.label(parent,t)return H.label(parent,'',0,0,1,1,t,12,t.foreground)end
function U.slot(parent,x,y,w,h,callback)
 assert(callback==nil or type(callback)=='function','content must be a callback')
 local p={root=parent:clip{x=x,y=y,width=w,height=h}};p.content=p.root:group{width=w,height=h}
 if callback then callback(p.content,w,h)end;return p
end
local function equal(a,b)
 if type(a)~=type(b)then return false end
 if type(a)~='table'then return a==b end
 for k,v in pairs(a)do if not equal(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end;return true
end
function U.build(parent,o,t,dw,dh,minw,minh,view,create,connect,extra_fixed,before_create)
 local initial=R.copy(R.resolve(o));local w=U.number(initial.width,'width',dw,minw,4096);local h=U.number(initial.height,'height',dh,minh,4096)
 local placementKey={}
 -- Validate the theme before any retained node is attached to the scene.
 for _,k in ipairs{'foreground','background','surface','surface_alt','muted','border','shadow','accent','success','warning','error','info'}do
  if t[k]~=nil then U.color(t[k])end
 end
 for _,k in ipairs{'font_family','mono_family'}do
  assert(U.string(t[k],'theme '..k):find('%S'),'theme '..k..' must be nonempty')
 end
 local function compute(s,ctx)
  local placement={x=U.number(s.x,'x',0),y=U.number(s.y,'y',0),opacity=U.number(s.opacity,'opacity',1,0,1),name=U.string(s.name,'name','')}
  for _,k in ipairs{'width','height','font_size','font_family','font_weight'}do assert(equal(s[k],initial[k]),k..' is fixed')end
  for _,k in ipairs(extra_fixed or {})do assert(equal(s[k],initial[k]),k..' is fixed')end
  U.integer(s.font_size,'font_size',16,8,128);U.integer(s.font_weight,'font_weight',500,1,1000)
  local family=U.string(s.font_family,'font_family',t.font_family);assert(family:find('%S'),'font_family must be nonempty')
  local v=view(s,ctx,w,h,initial);v[placementKey]=placement;return v
 end
 compute(initial,{time=0,global_time=0,frame=0,fps=30})
 -- Private native component setup, after all visual validation and before nodes.
 if before_create then before_create(initial)end
 local root=H.root(parent,o,w,h);local content=root:clip{width=w,height=h}
 local parts=create(content,w,h,initial);parts.content=content
 local c,bind=H.component(root,parts,o,compute);c.layout={width=w,height=h};c.add=root.add
 bind(root,function(v)return v[placementKey]end)
 connect(parts,bind,w,h,initial,root);return c
end
return U
end
