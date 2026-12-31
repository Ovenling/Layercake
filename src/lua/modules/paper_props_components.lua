
return function(M,H)
local R=H.R
local function clamp(v)return math.max(0,math.min(1,v))end
local function number(v,k,d,lo,hi)v=H.finite(v,k,d);assert(v>=lo and v<=hi,k..' is out of range');return v end
local function str(v,k,d)if v==nil then return d or '' end;assert(type(v)=='string' and #v<=65536 and utf8.len(v),k..' must be valid UTF-8 text up to 65536 bytes');return v end
local function color(v,d)return M.text._math_color(str(v,'color',d))end
local function polygon(points)local out={};for i,p in ipairs(points)do out[i]=(i==1 and 'M %.8g %.8g' or 'L %.8g %.8g'):format(p[1],p[2])end;return table.concat(out,' ')..' Z'end
local function records(value,defaults,limit)
 if value==nil then value=defaults end;assert(type(value)=='table','records must be an array')
 local count=0;for k in pairs(value)do assert(type(k)=='number' and k%1==0 and k>=1,'records must be a dense array');count=count+1 end
 assert(count>=1 and count<=limit and #value==count,'records must be a dense nonempty array within capacity')
 local seen={};for i=1,count do local a=value[i];assert(type(a)=='table' and type(a.id)=='string' and a.id~='' and not seen[a.id],'records need unique string IDs');seen[a.id]=true end
 return value
end
local function topology(a,b)assert(#a==#b,'record count is fixed');for i,v in ipairs(a)do assert(v.id==b[i].id,'record IDs and order are fixed')end end
local function dimensions(s,dw,dh)
 return number(s.width,'width',dw,180,4096),number(s.height,'height',dh,180,4096)
end
local function progress(s,ctx)
 local duration=number(s.duration,'duration',3,.001,86400);local start=H.finite(s.start,'start',-.45)
 return s.progress~=nil and number(s.progress,'progress',0,0,1) or clamp(((ctx.time or 0)-start)/duration)
end
local function callback(s,k)assert(s[k]==nil or type(s[k])=='function',k..' must be a callback')end
local function common(s,t)
 return{ink=color(s.color,'#263548'),paper=color(s.paper_color,'#f5ecd8'),accent=color(s.accent,t.accent)}
end
local function text(parent,t,weight)return H.label(parent,'',0,0,1,1,t,12,t.foreground,{font_weight=weight or 500})end
local function attrs(value,x,y,w,h,v,scale,align,weight,lines)
 local maximum=math.max(1,math.floor(v.font*(scale or 1)+.5))
 local f=M.text.fit_text(value,{width=math.max(1,w),height=math.max(1,h),font_family=v.family,font_weight=weight or 500,
  min_font_size=math.min(9,maximum),max_font_size=maximum,wrap=lines and 'word' or 'none',max_lines=lines or 1})
 return{text=f.text,x=x,y=y,width=w,height=h,font_size=f.font_size,font_family=v.family,font_weight=weight or 500,
  color=v.ink,vertical_align='top',text_align=align or 'left'}
end
local function make(parent,o,t,dw,dh,view,fixed)
 local init=R.resolve(o);local w,h=dimensions(init,dw,dh)
 local function compute(s,ctx)
  for _,k in ipairs{'width','height','font_size','font_family'}do assert(s[k]==init[k],k..' is fixed')end
  for _,k in ipairs(fixed or {})do assert(s[k]==init[k],k..' is fixed')end
  local v=common(s,t);v.progress=progress(s,ctx);v.font=number(s.font_size,'font_size',math.min(128,math.max(12,math.floor(math.min(w,h)*.047))),8,128)
  assert(v.font%1==0,'font_size must be an integer')
  v.family=str(s.font_family,'font_family',t.font_family);assert(v.family:find('%S'),'font_family must be nonempty')
  -- The complete view, including every fitted text attribute, is validated
  -- before native allocation and before an atomic state patch is published.
  return view(s,ctx,v,w,h)
 end
 compute(init,{time=0})
 local n=H.root(parent,o,w,h);local p={clip=n:clip{x=4,y=4,width=w-8,height=h-8}}
 local c,bind=H.component(n,p,o,compute);c.layout={width=w,height=h};return n,p,c,bind,w,h,init
end
local function slot(parent,x,y,w,h,fn)
 local p={root=parent:clip{x=x,y=y,width=w,height=h}};p.content=p.root:group{width=w,height=h}
 if fn then fn(p.content,w,h)end
 return p
end

local fileDefaults={{id='brief',label='Project brief',subtitle='An idea worth keeping'},{id='notes',label='Research notes',subtitle='Observations and possibilities'},{id='draft',label='First draft',subtitle='Ready for the next chapter'}}
H.named('folder_files',function(parent,o,t)
 local initial=R.resolve(o);local files=records(initial.files,fileDefaults,8)
 local n,p,c,bind,w,h=make(parent,o,t,520,340,function(s,ctx,v,w,h)
  local current=records(s.files,fileDefaults,8);topology(current,files);v.files={};v.label=str(s.label,'label','PROJECT FILES')
  local cw,ch=w*.47,h*.53
  for i,a in ipairs(current)do callback(a,'content');assert(a.content==files[i].content,'file content callbacks are fixed')
   v.files[a.id]={label=str(a.label,'file label',a.id),subtitle=str(a.subtitle,'file subtitle',''),fill=color(a.color,s.paper_color or '#f5ecd8')}
   v.files[a.id].label_attrs=attrs(v.files[a.id].label,14,ch*.08,cw-28,ch*.15,v,.95,'left',700)
   v.files[a.id].subtitle_attrs=attrs(v.files[a.id].subtitle,14,ch*.24,cw-28,ch*.12,v,.68)
  end
  v.label_attrs=attrs(v.label,w*.08+w*.84*.1,h*.36+h*.56*.62+h*.56*.14*v.progress,w*.84*.8,h*.56*.13,v,.9,'left',700);return v
 end)
 local fx,fy,fw,fh=w*.08,h*.36,w*.84,h*.56
 p.back=p.clip:path{data=polygon{{fx,fy},{fx,fy-h*.10},{fx+fw*.33,fy-h*.10},{fx+fw*.4,fy},{fx+fw,fy},{fx+fw,fy+fh},{fx,fy+fh}},fill=t.accent}
 local cw,ch=w*.47,h*.53;p.files={}
 for i,a in ipairs(files)do
  local r={root=p.clip:group{width=cw,height=ch,anchor_x=cw/2,anchor_y=ch}};p.files[a.id]=r
  r.paper=H.rect(r.root,0,0,cw,ch,'#f5ecd8',3);r.label=text(r.root,t,700);r.subtitle=text(r.root,t)
  r.content=slot(r.root,14,ch*.4,cw-28,ch*.5,a.content)
  if not a.content then r.lines={};for j=1,4 do r.lines[j]=H.line(r.content.content,0,j*ch*.075,cw-32,j*ch*.075,t.border,1)end end
  bind(r.root,function(v)local q=v.progress;return{x=(w-cw)/2+(i-(#files+1)/2)*w*.045*q,y=h*.29-h*.14*q-(i-1)*h*.009*q,rotation=(i-(#files+1)/2)*7*q}end)
  bind(r.paper,function(v)return{fill=v.files[a.id].fill}end)
  bind(r.label,function(v)return v.files[a.id].label_attrs end)
  bind(r.subtitle,function(v)return v.files[a.id].subtitle_attrs end)
 end
 local front=M.geometry.polyline({fx,fy+h*.07,fx+fw,fy+h*.07,fx+fw,fy+fh,fx,fy+fh},true)
 p.front=p.clip:path{fill=t.accent};p.front_shade=p.clip:path{fill='#000000'}
 p.label=text(p.clip,t,700)
 bind(p.back,function(v)return{fill=v.accent}end)
 bind(p.front,function(v)return{data=front:rotate_x(68*v.progress,w/2,fy+fh,math.max(1024,h*6)),fill=v.accent,opacity=1}end)
 bind(p.front_shade,function(v)return{data=front:rotate_x(68*v.progress,w/2,fy+fh,math.max(1024,h*6)),opacity=.08+.10*v.progress}end)
 bind(p.label,function(v)return v.label_attrs end)
 return c
end)
end
