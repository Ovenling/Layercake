
return function(M,H)
local R,finite,root,component,label=H.R,H.finite,H.root,H.component,H.label
local function fallback(v,d)if v==nil then return d end;return v end
local function number(v,k,d,lo,hi)
 v=finite(v,k,d);assert((lo==nil or v>=lo) and (hi==nil or v<=hi),k..' is out of range');return v
end
local function integer(v,k,d,lo,hi)v=number(v,k,d,lo,hi);assert(v%1==0,k..' must be an integer');return v end
local function dense(v,k,limit)
 assert(type(v)=='table',k..' must be a dense array');local count=0
 for i in pairs(v)do assert(type(i)=='number' and i%1==0 and i>=1,k..' must be a dense array');count=count+1 end
 assert(count==#v and count<=limit,k..' is sparse or exceeds capacity');return v
end
local function records(v,k,limit)
 local seen={};for _,a in ipairs(dense(v,k,limit))do
  assert(type(a)=='table' and type(a.id)=='string' and a.id~='' and not seen[a.id],k..' require unique nonempty string IDs');seen[a.id]=true
  assert(a.label==nil or type(a.label)=='string',k..' labels must be strings')
 end;return v
end
local function exact(a,initial,k)
 assert(#a==#initial,k..' count is fixed');for i,v in ipairs(a)do assert(v.id==initial[i].id,k..' IDs and order are fixed')end
end
local function color(v,k,d)v=fallback(v,d);assert(type(v)=='string' and v~='',k..' must be a color string');return M.text._math_color(v)end
local function boolean(v,k,d)if v==nil then return d end;assert(type(v)=='boolean',k..' must be boolean');return v end
local function dims(o)return number(o.width,'width',640,240,100000),number(o.height,'height',360,180,100000)end
local function fixed(s,initial,keys)
 for _,k in ipairs{'width','height','font_family','font_size','font_weight'}do assert(s[k]==initial[k],k..' is fixed at construction')end
 for _,k in ipairs(keys or {})do assert(s[k]==initial[k],k..' is fixed at construction')end
end
local function progress(s)return number(s.progress,'progress',1,0,1)end
local function path(points,closed)
 local out={};for i,p in ipairs(points)do out[i]=(i==1 and 'M %.12g %.12g' or 'L %.12g %.12g'):format(p[1],p[2])end
 return #out>0 and table.concat(out,' ')..(closed and ' Z' or '') or ''
end
local function colors(t)return{t.accent,t.info,t.warning,t.success,t.error,'#c5a2e8','#e7a1bb'}end
local function selection(s,items)
 if s.selected_id==nil then return end
 for _,v in ipairs(items)do if s.selected_id==v.id then return end end;error('selected_id must name a declared item')
end
local function alpha(s,id)return(s.selected_id==nil or s.selected_id==id) and 1 or .22 end
local function text(value,w,h,px,s,t)
 local desired=integer(s.font_size,'font_size',px,8,64)
 local out=M.text.fit_text(tostring(value),{width=math.max(1,w),height=math.max(1,h),font_family=s.font_family or t.font_family,
  font_weight=s.font_weight or 600,min_font_size=math.min(10,desired),max_font_size=desired,wrap='none',max_lines=1})
 return out.text,out.font_size
end
local function build(parent,o,w,h,view,make,connect)
 local initial=R.resolve(o)
 if initial.font_family~=nil then assert(type(initial.font_family)=='string' and initial.font_family~='','font_family must be a nonempty string')end
 integer(initial.font_size,'font_size',14,8,64);integer(initial.font_weight,'font_weight',600,1,1000)
 view(initial) -- Validate complete geometry and typography before attaching nodes.
 local n=root(parent,o,w,h);local clip=n:clip{width=w,height=h};local parts=make(clip);parts.content=clip
 local function typography(node)
  if node.type=='Text' then node:set{font_family=initial.font_family or node:_property_value('font-family'),font_weight=initial.font_weight or 600}end
  for _,child in ipairs(node.children or {})do typography(child)end
 end
 typography(clip);local c,bind=component(n,parts,o,view);connect(parts,bind);return c
end
local function bindLabel(bind,node,fn)
 bind(node,function(v)local a=fn(v);return{text=a.text,font_size=a.font,x=a.x,y=a.y,width=a.w,height=a.h or 22,color=a.color,opacity=a.opacity or 1}end)
end
local function pointPart(n,t,r)
 return{point=n:ellipse{width=r*2,height=r*2,fill=t.accent},label=label(n,'',0,0,100,22,t,12,t.foreground)}
end
local defaultVariables={{id='speed',label='Speed'},{id='quality',label='Quality'},{id='cost',label='Cost'}}
local defaultMatrix={{1,.7,-.3},{.7,1,-.6},{-.3,-.6,1}}
H.named('correlogram',function(parent,o,t)
 local initial=R.resolve(o);local w,h=dims(initial);local declared=records(fallback(initial.variables,defaultVariables),'variables',10);assert(#declared>=1,'correlogram requires variables')
 local show=boolean(initial.show_values,'show_values',true);local side=math.min(w-120,h-76);local cell=side/#declared;assert(cell>=32,'correlogram cells need at least 32 pixels; increase dimensions')
 local x,y=104+(w-120-side)/2,48;local maxRadius=cell*.35
 local function view(s)
  fixed(s,initial,{'show_values'});local variables=records(fallback(s.variables,defaultVariables),'variables',10);exact(variables,declared,'variables')
  local matrix=dense(fallback(s.matrix,defaultMatrix),'matrix',10);assert(#matrix==#variables,'matrix dimensions must match variables');local p=progress(s);local out={cells={},rows={},columns={}}
  local positive=color(s.positive_color,'positive_color',t.info);local negative=color(s.negative_color,'negative_color',t.error)
  for i,a in ipairs(variables)do
   local row=dense(matrix[i],'matrix row',10);assert(#row==#variables,'matrix must be square')
   local txt,px=text(a.label or a.id,x-20,cell,12,s,t);out.rows[i]={text=txt,font=px,x=4,y=y+(i-1)*cell,w=x-20,h=cell,color=t.foreground}
   local heading,hpx=text(a.label or a.id,cell-4,28,12,s,t);out.columns[i]={text=heading,font=hpx,x=x+(i-1)*cell+2,y=12,w=cell-4,h=28,color=t.foreground}
   out.cells[i]={}
   for j,value in ipairs(row)do
    value=number(value,'correlation',nil,-1,1);local radius=maxRadius*math.sqrt(math.abs(value)*p);local cx,cy=x+(j-.5)*cell,y+(i-.5)*cell
    local valueText,valuePx=text(H.format(value,{decimals=2}),cell-6,22,11,s,t)
    out.cells[i][j]={x=cx-radius,y=cy-radius,size=radius*2,color=value<0 and negative or positive,opacity=value==0 and 0 or 1,
     label={text=valueText,font=valuePx,x=x+(j-1)*cell+3,y=cy-11,w=cell-6,h=22,color=t.foreground,opacity=show and p or 0}}
   end
  end
  local pos,pospx=text('Positive +1',(w-48)/2,22,11,s,t);local neg,negpx=text('Negative −1',(w-48)/2,22,11,s,t)
  out.positive_label={text=pos,font=pospx,x=w/2,y=h-24,w=(w-48)/2,color=positive};out.negative_label={text=neg,font=negpx,x=24,y=h-24,w=(w-48)/2,color=negative};return out
 end
 return build(parent,o,w,h,view,function(n)
  local parts={cells={},by_id={},row_labels={},column_labels={}}
  for i,a in ipairs(declared)do
   parts.row_labels[i]=label(n,'',4,0,x-20,cell,t,12,t.foreground,{text_align='right'});parts.column_labels[i]=label(n,'',0,12,cell-4,28,t,12,t.foreground,{text_align='center'})
   parts.cells[i]={};parts.by_id[a.id]={}
   for j,b in ipairs(declared)do local p={background=n:rectangle{x=x+(j-1)*cell,y=y+(i-1)*cell,width=cell,height=cell,fill='#00000000',stroke=t.border,stroke_width=1,opacity=.3},circle=n:ellipse{},value=label(n,'',0,0,cell-6,22,t,11,t.foreground,{text_align='center'})};parts.cells[i][j]=p;parts.by_id[a.id][b.id]=p end
  end
  parts.positive_label=label(n,'',0,h-24,1,22,t,11,t.info,{text_align='right'});parts.negative_label=label(n,'',0,h-24,1,22,t,11,t.error);return parts
 end,function(parts,bind)
  for i=1,#declared do
   bindLabel(bind,parts.row_labels[i],function(v)return v.rows[i]end);bindLabel(bind,parts.column_labels[i],function(v)return v.columns[i]end)
   for j,p in ipairs(parts.cells[i])do bind(p.circle,function(v)local a=v.cells[i][j];return{x=a.x,y=a.y,width=a.size,height=a.size,fill=a.color,opacity=a.opacity*.6}end);bindLabel(bind,p.value,function(v)return v.cells[i][j].label end)end
  end
  bindLabel(bind,parts.positive_label,function(v)return v.positive_label end);bindLabel(bind,parts.negative_label,function(v)return v.negative_label end)
 end)
end)
local defaultVertices={{id='a',label='A'},{id='b',label='B'},{id='c',label='C'}}
local defaultCompositions={{id='alpha',label='Alpha',a=6,b=3,c=1},{id='beta',label='Beta',a=2,b=5,c=3},{id='gamma',label='Gamma',a=2,b=2,c=6}}
H.named('ternary_plot',function(parent,o,t)
 local initial=R.resolve(o);local w,h=dims(initial);local declared=records(fallback(initial.points,defaultCompositions),'points',64)
 local vertices=records(fallback(initial.vertices,defaultVertices),'vertices',3);assert(#vertices==3,'ternary plot needs three vertices in A, B, C order')
 local steps=integer(initial.grid_steps,'grid_steps',4,2,10);local radius=number(initial.radius,'radius',5,2,16);local show=boolean(initial.show_labels,'show_labels',false)
 local height=math.min(h-90,(w-96)*math.sqrt(3)/2);local side=height*2/math.sqrt(3);local top=42;local bottom=top+height
 local v={{w/2,top},{(w-side)/2,bottom},{(w+side)/2,bottom}};local center={w/2,top+height*2/3}
 local function mix(a,b,u)return{a[1]*u+b[1]*(1-u),a[2]*u+b[2]*(1-u)}end
 local function view(s)
  fixed(s,initial,{'grid_steps','radius','show_labels'});local items=records(fallback(s.points,defaultCompositions),'points',64);exact(items,declared,'points');selection(s,items)
  local labels=records(fallback(s.vertices,defaultVertices),'vertices',3);exact(labels,vertices,'vertices');local p=progress(s);local palette=colors(t);local out={points={},vertices={}}
  for i,a in ipairs(labels)do local txt,px=text(a.label or a.id,100,24,14,s,t)
   out.vertices[i]={text=txt,font=px,x=math.max(0,math.min(w-100,v[i][1]-50)),y=i==1 and 8 or bottom+10,w=100,h=24,color=color(a.color,'vertex color',t.foreground)}
  end
  for i,a in ipairs(items)do
   local av,bv,cv=number(a.a,'composition a',nil,0),number(a.b,'composition b',nil,0),number(a.c,'composition c',nil,0)
   local largest=math.max(av,bv,cv);assert(largest>0,'ternary composition sum must be positive')
   av,bv,cv=av/largest,bv/largest,cv/largest;local sum=av+bv+cv;av,bv,cv=av/sum,bv/sum,cv/sum
   local x=v[1][1]*av+v[2][1]*bv+v[3][1]*cv;local y=v[1][2]*av+v[2][2]*bv+v[3][2]*cv;x=center[1]+(x-center[1])*p;y=center[2]+(y-center[2])*p
   local txt,px=text(a.label or a.id,100,22,11,s,t);local ink=color(a.color,'point color',palette[(i-1)%#palette+1])
   out.points[i]={x=x-radius,y=y-radius,color=ink,opacity=alpha(s,a.id),label={text=txt,font=px,x=math.max(0,math.min(w-100,x+radius+4)),y=math.max(0,math.min(h-22,y-11)),w=100,h=22,color=ink,opacity=show and alpha(s,a.id)*p or 0}}
  end;return out
 end
 return build(parent,o,w,h,view,function(n)
  local parts={grid={},vertices={},points={},by_id={}}
  for axis=1,3 do for i=1,steps-1 do local a,b=mix(v[axis],v[axis%3+1],i/steps),mix(v[axis],v[(axis+1)%3+1],i/steps);parts.grid[#parts.grid+1]=n:path{data=path({a,b}),fill='#00000000',stroke=t.border,stroke_width=1,opacity=.45}end end
  parts.outline=n:path{data=path(v,true),fill='#00000000',stroke=t.muted,stroke_width=1.5}
  for i=1,3 do parts.vertices[i]={marker=n:ellipse{x=v[i][1]-2,y=v[i][2]-2,width=4,height=4,fill=t.muted},label=label(n,'',0,0,100,24,t,14,t.foreground,{text_align='center'})}end
  for i,a in ipairs(declared)do local point=pointPart(n,t,radius);parts.points[i]=point;parts.by_id[a.id]=point end;return parts
 end,function(parts,bind)
  for i,p in ipairs(parts.vertices)do bindLabel(bind,p.label,function(v)return v.vertices[i]end)end
  for i,p in ipairs(parts.points)do bind(p.point,function(v)local a=v.points[i];return{x=a.x,y=a.y,fill=a.color,opacity=a.opacity}end);bindLabel(bind,p.label,function(v)return v.points[i].label end)end
 end)
end)
end
