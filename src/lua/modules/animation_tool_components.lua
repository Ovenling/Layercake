
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local function common(s,t,ctx)
 return{ink=U.color(s.color,t.foreground),accent=U.color(s.accent,t.accent),muted=U.color(s.muted_color,t.muted),
  surface=U.color(s.surface_color,t.surface),border=U.color(s.grid_color,t.border),
  p=U.number(s.progress,'progress',U.clamp((ctx.time or 0)/3),0,1),font=s.font_size or 16,family=s.font_family or t.font_family,weight=s.font_weight or 500}
end
local function text(v,t,value,x,y,w,h,scale,align,exact)
 return U.text(value,x,y,w,h,t,{font_size=math.max(8,math.floor(v.font*(scale or 1))),font_family=v.family,font_weight=v.weight,color=v.ink,align=align,truncate=not exact})
end
local function base(n,w,h,t)
 return{panel=H.rect(n,1,1,w-2,h-2,t.surface,12),title=U.label(n,t),readout=U.label(n,t)}
end
local function connectBase(p,bind)
 bind(p.panel,function(v)return{fill=v.surface}end);bind(p.title,function(v)return v.title end);bind(p.readout,function(v)return v.readout end)
end
local defaultPoints={{x=0,y=0},{x=.22,y=.92},{x=.78,y=.08},{x=1,y=1}}
H.named('bezier_editor',function(parent,o,t)
 return U.build(parent,o,t,640,360,320,240,function(s,ctx,w,h)
  local v=common(s,t,ctx);local pts=U.array(s.points==nil and defaultPoints or s.points,'points',4,4);v.points={}
  for i,a in ipairs(pts)do assert(type(a)=='table','point must be a table');local x=U.number(a.x,'point x',nil,0,1);local y=U.number(a.y,'point y',nil,0,1)
   v.points[i]={w*.1+w*.6*x,h*.84-h*.66*y}
  end
  local a,b,c,d=table.unpack(v.points);v.curve=('M %.9g %.9g C %.9g %.9g %.9g %.9g %.9g %.9g'):format(a[1],a[2],b[1],b[2],c[1],c[2],d[1],d[2])
  v.control=U.path({a,b,c,d});local q=1-v.p
  v.mx=q^3*a[1]+3*q*q*v.p*b[1]+3*q*v.p*v.p*c[1]+v.p^3*d[1];v.my=q^3*a[2]+3*q*q*v.p*b[2]+3*q*v.p*v.p*c[2]+v.p^3*d[2]
  v.title=text(v,t,U.string(s.title,'title','CUBIC BÉZIER'),w*.06,h*.035,w*.88,h*.09,1.1)
  v.readout=U.text(('t  %.2f\nx  %.2f\ny  %.2f'):format(v.p,(v.mx-w*.1)/(w*.6),(h*.84-v.my)/(h*.66)),w*.76,h*.28,w*.19,h*.44,t,
   {font_size=v.font,font_family=v.family,font_weight=v.weight,color=v.ink,lines=3,truncate=false})
  -- Remove geometry beneath measured labels; the panel may be translucent.
  local boxes={};v.labels={}
  for i,a in ipairs(v.points)do
   local label=text(v,t,'P'..(i-1),a[1]-16,a[2]+10,32,h*.065,.7,'center');v.labels[i]=label
   local metrics=M.text.measure_text(label.text,{width=100000,font_size=label.font_size,font_family=label.font_family,font_weight=label.font_weight,wrap='none'})
   boxes[i]={x=label.x+(label.width-metrics.width)/2-3,y=label.y+(label.height-metrics.height)/2-3,width=metrics.width+6,height=metrics.height+6}
  end
  v.control=M.geometry._path_rect_gaps(v.control,boxes);v.curve=M.geometry._path_rect_gaps(v.curve,boxes)
  v.grid={};for i=0,4 do
   v.grid[#v.grid+1]=M.geometry._path_rect_gaps(U.path{{w*.1+i*w*.15,h*.18},{w*.1+i*w*.15,h*.84}},boxes)
   v.grid[#v.grid+1]=M.geometry._path_rect_gaps(U.path{{w*.1,h*.18+i*h*.165},{w*.7,h*.18+i*h*.165}},boxes)
  end
  return v
 end,function(n,w,h)
  local p=base(n,w,h,t);p.grid={};for i=0,4 do
   p.grid[#p.grid+1]=H.line(n,w*.1+i*w*.15,h*.18,w*.1+i*w*.15,h*.84,t.border,1)
   p.grid[#p.grid+1]=H.line(n,w*.1,h*.18+i*h*.165,w*.7,h*.18+i*h*.165,t.border,1)
  end
  p.control=n:path{fill='#00000000',stroke_width=1.5};p.curve=n:path{fill='#00000000',stroke_width=3,stroke_cap='round'}
  p.handles={};for i=1,4 do p.handles[i]={dot=n:ellipse{width=10,height=10},label=U.label(n,t)}end
  p.marker=n:ellipse{width=10,height=10,stroke=t.foreground,stroke_width=2};return p
 end,function(p,bind)
  connectBase(p,bind);for i,n in ipairs(p.grid)do bind(n,function(v)return{data=v.grid[i],stroke=v.border,opacity=.45}end)end
  bind(p.control,function(v)return{data=v.control,stroke=v.muted}end);bind(p.curve,function(v)return{data=v.curve,stroke=v.accent}end)
  for i,a in ipairs(p.handles)do bind(a.dot,function(v)return{x=v.points[i][1]-5,y=v.points[i][2]-5,fill=v.surface,stroke=v.muted,stroke_width=2}end)
   bind(a.label,function(v)return v.labels[i]end)end
  bind(p.marker,function(v)return{x=v.mx-5,y=v.my-5,fill=v.accent}end)
 end)
end)
H.named('easing_graph',function(parent,o,t)
 return U.build(parent,o,t,640,360,320,240,function(s,ctx,w,h)
  local v=common(s,t,ctx);v.name=U.string(s.curve,'curve','in_out_cubic');local fn=M.animation.easing[v.name];assert(type(fn)=='function','curve must name a built-in easing')
  local samples,lo,hi={},0,1
  for i=0,200 do local y=fn(i/200);samples[i+1]=y;lo=math.min(lo,y);hi=math.max(hi,y)end
  v.value=fn(v.p);lo=math.min(lo,v.value);hi=math.max(hi,v.value)
  local function pos(x,y)return{w*.1+x*w*.6,h*.84-(y-lo)/(hi-lo)*h*.66}end
  local points={};for i,y in ipairs(samples)do points[i]=pos((i-1)/200,y)end
  v.curve=U.path(points);v.marker=pos(v.p,v.value);v.zero=pos(0,0)[2];v.one=pos(0,1)[2]
  v.guides=U.path({{w*.1,v.marker[2]},v.marker,{v.marker[1],h*.84}})
  v.title=text(v,t,U.string(s.title,'title',v.name:gsub('_',' '):upper()),w*.06,h*.035,w*.88,h*.09,1.1)
  v.readout=U.text(('TIME\n%.3f\nVALUE\n%.3f'):format(v.p,v.value),w*.76,h*.25,w*.19,h*.48,t,
   {font_size=v.font,font_family=v.family,font_weight=v.weight,color=v.ink,lines=4,truncate=false})
  return v
 end,function(n,w,h)
  local p=base(n,w,h,t);p.grid={};for i=0,4 do p.grid[i+1]=H.line(n,w*.1+i*w*.15,h*.18,w*.1+i*w*.15,h*.84,t.border,1)end
  p.zero=n:path{stroke_width=1};p.one=n:path{stroke_width=1};p.curve=n:path{stroke_width=3,stroke_cap='round',stroke_join='round'}
  p.guides=n:path{stroke_width=1};p.marker=n:ellipse{width=10,height=10,stroke_width=2};return p
 end,function(p,bind,w)
  connectBase(p,bind);for _,n in ipairs(p.grid)do bind(n,function(v)return{stroke=v.border,opacity=.45}end)end
  for _,key in ipairs{'zero','one'}do bind(p[key],function(v)return{data=U.path{{w*.1,v[key]},{w*.7,v[key]}},stroke=v.border}end)end
  bind(p.curve,function(v)return{data=v.curve,stroke=v.accent}end);bind(p.guides,function(v)return{data=v.guides,stroke=v.muted}end)
  bind(p.marker,function(v)return{x=v.marker[1]-5,y=v.marker[2]-5,fill=v.accent,stroke=v.ink}end)
 end)
end)
end
