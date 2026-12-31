
return function(M,H)
local R=H.R
local named,finite,size,rect,label,line,root,component=H.named,H.finite,H.size,H.rect,H.label,H.line,H.root,H.component
local tau=math.pi*2
local function str(v,k,d)if v==nil then return d or '' end;assert(type(v)=='string',k..' must be a string');return v end
local function range(v,k,lo,hi,d)v=finite(v,k,d);assert(v>=lo and v<=hi,k..' is out of range');return v end
local function unit(v,k,d)return range(v,k,0,1,d or 0)end
local function integer(v,k,d,lo,hi)v=range(v,k,lo,hi,d);assert(v%1==0,k..' must be an integer');return v end
local function boolean(v,k,d)if v==nil then return d end;assert(type(v)=='boolean',k..' must be boolean');return v end
local function fallback(v,d)if v==nil then return d end;return v end
local function color(v,d)return M.text._math_color(str(v,'color',d))end
local function bounds(o,dw,dh)local w,h=size(o,'width',dw),size(o,'height',dh);assert(w>=180 and h>=180 and w<=8192 and h<=8192,'physical dimensions must be 180 to 8192');return w,h end
local function polygon(points)
 if #points==0 then return '' end
 local out={};for i,p in ipairs(points)do out[i]=(i==1 and 'M %.6f %.6f' or 'L %.6f %.6f'):format(p[1],p[2])end
 return table.concat(out,' ')..' Z'
end
local function circle(cx,cy,r)
 local k=.5522847498307936*r
 return M.path():move_to(cx+r,cy):cubic_to(cx+r,cy+k,cx+k,cy+r,cx,cy+r):cubic_to(cx-k,cy+r,cx-r,cy+k,cx-r,cy):cubic_to(cx-r,cy-k,cx-k,cy-r,cx,cy-r):cubic_to(cx+k,cy-r,cx+r,cy-k,cx+r,cy):close()
end
local function make(parent,o,w,h,view,keys)
 local construction=R.copy(R.resolve(o))
 view(construction,{time=0})
 local n=root(parent,o,w,h);local parts={}
 local c,bind=component(n,parts,o,function(s,ctx)
  assert((s.width==nil or s.width==w) and (s.height==nil or s.height==h),'layout dimensions are fixed')
  for _,k in ipairs(keys or {})do assert(s[k]==construction[k],k..' is fixed at construction')end
  return view(s,ctx)
 end)
 return n,parts,c,bind
end
local fitCache,fitCount={},0
local function fitted(value,w,h,t,px)
 assert(type(value)=='string' and #value<=65536 and utf8.len(value),'text must be valid UTF-8 of at most 65536 bytes')
 px=math.max(1,math.min(4096,math.floor(px),math.floor(h*.75)))
 local key=table.concat({value,w,h,t.font_family,px},'\0')
 if not fitCache[key] then
  if fitCount>=256 then fitCache={};fitCount=0 end
  fitCache[key]=M.text.fit_text(value,{width=w,height=h,font_family=t.font_family,font_weight=500,min_font_size=math.min(8,px),max_font_size=px,max_lines=1,wrap='none'})
  fitCount=fitCount+1
 end
 return fitCache[key]
end
local function centered(n,x,y,w,h,t,c)
 local clip=n:clip{x=x,y=y,width=w,height=h}
 local text=clip:text{text='',width=w,height=h,font_family=t.font_family,font_size=1,font_weight=500,color=c,text_align='center',vertical_align='center',wrap='none'}
 return text,clip
end
named('camera_aperture',function(parent,o,t)
 local w,h=bounds(o,340,360);local blades=integer(o.blades,'blades',8,5,12);local cx,cy=w/2,h*.44;local r=math.min(w*.37,h*.32);local rim=r*.11
 local function view(s)
  local opening=unit(s.opening,'opening',.5);local rotation=range(s.rotation,'rotation',-1e12,1e12,0);local twist=range(s.twist,'twist',-60,60,28)
  local phase=math.rad((rotation+twist*(1-opening))%360);local apothem=r*.72*opening;local beta=math.acos(apothem/r);local out={blades={},opening=opening,window=color(s.aperture_color,t.background),color=color(fallback(s.blade_color,s.color),t.surface_alt),rim=color(s.rim_color,t.surface),edge=color(s.edge_color,t.border),outline=boolean(s.show_outline,'show_outline',false),label=fitted(str(s.label,'label','CAMERA IRIS'),w*.9,h*.05,t,11),value=fitted(('%d%% OPEN'):format(math.floor(opening*100+.5)),w*.8,h*.07,t,math.floor(h*.05))}
  local boundary={}
  if opening>0 then for i=0,blades-1 do local a=phase+(i+.5)*tau/blades;local rr=apothem/math.cos(math.pi/blades);boundary[#boundary+1]={cx+math.cos(a)*rr,cy+math.sin(a)*rr}end end
  out.boundary=polygon(boundary)
  for i=1,blades do local a=phase+(i-1)*tau/blades;local points={}
   for j=0,48 do local aa=a-beta+2*beta*j/48;points[#points+1]={cx+r*math.cos(aa),cy+r*math.sin(aa)}end
   out.blades[i]=polygon(points)
  end;return out
 end
 local n,p,c,bind=make(parent,o,w,h,view,{'blades'});p.aperture=n:ellipse{x=cx-r,y=cy-r,width=r*2,height=r*2,fill=t.background};p.blades={}
 for i=1,blades do local q={face=n:path{fill=t.surface_alt,stroke=t.border,stroke_width=1.1},shade=n:path{fill='#000000',opacity=((i-1)%3)*.065}};p.blades[i]=q
  bind(q.face,function(v)return{data=v.blades[i],fill=v.color,stroke=v.edge}end);bind(q.shade,function(v)return{data=v.blades[i]}end)
 end
 p.housing=n:path{data=circle(cx,cy,r+rim):subtracted(circle(cx,cy,r)),fill=t.surface,stroke=t.border,stroke_width=1.5}
 p.screws={};for i=0,3 do local a=math.pi*.25+i*math.pi/2;local rr=r+rim*.52;p.screws[i+1]=n:ellipse{x=cx+math.cos(a)*rr-2,y=cy+math.sin(a)*rr-2,width=4,height=4,fill=t.muted}end
 p.aperture_outline=n:path{fill='#00000000',stroke=t.accent,stroke_width=1.2}
 p.value,p.value_clip=centered(n,w*.1,h*.83,w*.8,h*.07,t,t.foreground);p.label,p.label_clip=centered(n,w*.05,h*.93,w*.9,h*.05,t,t.muted)
 bind(p.aperture,function(v)return{fill=v.window}end);bind(p.housing,function(v)return{fill=v.rim,stroke=v.edge}end)
 bind(p.aperture_outline,function(v)return{data=v.boundary,opacity=v.outline and 1 or 0}end);bind(p.value,function(v)return v.value end);bind(p.label,function(v)return v.label end);return c
end)
end
