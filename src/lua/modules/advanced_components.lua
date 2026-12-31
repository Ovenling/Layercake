
return function(M,H)
local R=H.R
local named,finite,size,rect,label,line,root,component=H.named,H.finite,H.size,H.rect,H.label,H.line,H.root,H.component
local array,integer,format,clamp,palette=H.array,H.integer,H.format,H.clamp,H.palette
local function records(items,name,limit)
  local out,seen={},{}
  for i,a in ipairs(array(items or {},name)) do
    if type(a)~='table' then a={value=a} end
    local id=a.id or tostring(i)
    assert((type(id)=='string' or type(id)=='number') and not seen[id],name..' IDs must be unique strings or numbers')
    seen[id]=true;local b={};for k,v in pairs(a) do b[k]=v end
    b.id=id;b.label=tostring(a.label or id);out[i]=b
  end
  assert(#out<=(limit or 128),name..' exceeds item capacity');return out
end
local function keys(items) local out={};for i,a in ipairs(items) do out[i]=a.id end;return out end
local function index(items,ids,name)
  local found=H.indexById(items,ids,name);local out={}
  for id,a in pairs(found) do out[id]=a.item end;return out
end
local function path(points,closed)
  local out={};for i,p in ipairs(points) do out[i]=(i==1 and 'M %g %g' or 'L %g %g'):format(p[1],p[2]) end
  return #out>0 and table.concat(out,' ')..(closed and ' Z' or '') or ''
end
local function nonnegative(v,name,default) v=finite(v,name,default);assert(v>=0,name..' must be non-negative');return v end
local function colors(s,t) local p=palette(s,t);assert(#p>0,'palette cannot be empty');return p end
local function xy(p,name,default)
  p=p or default;assert(type(p)=='table',name..' must be a point')
  return finite(p.x or p[1],name..' x',0),finite(p.y or p[2],name..' y',0)
end
local function box(o,w,h,left)
  local l,r,a,b=size(o,'padding_left',left or 48),size(o,'padding_right',20),size(o,'padding_top',24),size(o,'padding_bottom',40)
  assert(w>l+r and h>a+b,'plot area must have positive dimensions')
  return {x=l,y=a,w=w-l-r,h=h-a-b}
end
local function seriesParts(n,items,t)
  local parts={items={},by_id={}}
  for i,a in ipairs(items) do local p={};parts.items[i]=p;parts.by_id[a.id]=p end
  return parts
end
local function axes(n,p,o,t,count)
  local parts={x=line(n,p.x,p.y+p.h,p.x+p.w,p.y+p.h,o.axis_color or t.border,1),
    y=line(n,p.x,p.y,p.x,p.y+p.h,o.axis_color or t.border,1),ticks={},grid={}}
  for i=0,count-1 do
    local q=i/(count-1)
    parts.grid[i+1]=line(n,p.x,p.y+p.h*(1-q),p.x+p.w,p.y+p.h*(1-q),o.grid_color or t.border,1)
    parts.grid[i+1]:set{opacity=o.grid==false and 0 or .3}
    parts.ticks[i+1]=label(n,'',0,p.y+p.h*(1-q)-12,p.x-8,24,t,11,t.muted,{text_align='right'})
  end
  return parts
end

named('sankey',function(parent,o,t)
  local w,h=size(o,'width',640),size(o,'height',320)
  local nodes=records(R.resolve(o.nodes or {}),'Sankey nodes',64)
  local links=records(R.resolve(o.links or {}),'Sankey links')
  local nodeIds,linkIds=keys(nodes),keys(links)
  local n=root(parent,o,w,h);local parts={nodes={},links={},labels={},values={},by_id={},links_by_id={}}
  for i,a in ipairs(links) do local p=n:path{opacity=o.link_opacity or .45};parts.links[i]=p;parts.links_by_id[a.id]=p end
  for i,a in ipairs(nodes) do
    local p={shape=rect(n,0,0,0,0,t.accent,2),label=label(n,'',0,0,120,24,t,13,t.foreground),value=label(n,'',0,0,120,20,t,11,t.muted)}
    parts.nodes[i]=p.shape;parts.labels[i]=p.label;parts.values[i]=p.value;parts.by_id[a.id]=p
  end
  local c,bind=component(n,parts,o,function(s)
    local current=records(s.nodes,'Sankey nodes',64);local by=index(current,nodeIds,'Sankey nodes')
    local edges=records(s.links,'Sankey links');index(edges,linkIds,'Sankey links')
    local incoming,outgoing,layer,indegree,queue,explicit={},{},{},{},{},{}
    for _,a in ipairs(current) do
      incoming[a.id]=0;outgoing[a.id]=0;indegree[a.id]=0;layer[a.id]=0
      if a.column~=nil then local column=finite(a.column,'Sankey column');assert(column>=0 and column%1==0 and column<=63,'Sankey column must be 0 to 63');layer[a.id]=column;explicit[a.id]=true end
    end
    for _,a in ipairs(edges) do
      assert(by[a.from] and by[a.to] and a.from~=a.to,'Sankey link must join two existing, distinct nodes')
      a.value=nonnegative(a.value,'Sankey link value',0)
      incoming[a.to]=incoming[a.to]+a.value;outgoing[a.from]=outgoing[a.from]+a.value;indegree[a.to]=indegree[a.to]+1
    end
    for _,a in ipairs(current) do if indegree[a.id]==0 then queue[#queue+1]=a.id end end
    local cursor=1
    while cursor<=#queue do local id=queue[cursor];cursor=cursor+1
      for _,e in ipairs(edges) do if e.from==id then
        if explicit[e.to] then assert(layer[e.to]>layer[id],'Sankey links must point toward a later column') else layer[e.to]=math.max(layer[e.to],layer[id]+1) end
        indegree[e.to]=indegree[e.to]-1;if indegree[e.to]==0 then queue[#queue+1]=e.to end
      end end
    end
    assert(#queue==#current,'Sankey links must form an acyclic graph')
    local columns,last={},0
    for _,a in ipairs(current) do
      last=math.max(last,layer[a.id]);local col=layer[a.id]+1;columns[col]=columns[col] or {};columns[col][#columns[col]+1]=a
      a.amount=nonnegative(a.value,'Sankey node value',math.max(incoming[a.id],outgoing[a.id]))
      assert(a.amount>=math.max(incoming[a.id],outgoing[a.id]),'Sankey node value cannot be smaller than its flows')
    end
    for _,e in ipairs(edges) do assert(layer[e.to]>layer[e.from],'Sankey links must point toward a later column') end
    local nw=nonnegative(s.node_width,'node_width',16);local gap=nonnegative(s.node_gap,'node_gap',18)
    local pad=nonnegative(s.padding,'Sankey padding',24);assert(w>2*pad+nw and h>2*pad,'Sankey bounds are too small')
    assert(last==0 or (w-2*pad-nw)/last>nw,'Sankey columns do not fit the width')
    local scale=math.huge
    for _,col in pairs(columns) do local total=0;for _,a in ipairs(col) do total=total+a.amount end
      local available=h-2*pad-gap*math.max(0,#col-1);assert(available>=0,'Sankey node gaps exceed the height')
      if total>0 then scale=math.min(scale,available/total) end
    end
    if scale==math.huge then scale=0 end
    local out={nodes={},links={}};local palette=colors(s,t)
    for _,col in pairs(columns) do local total=gap*math.max(0,#col-1);for _,a in ipairs(col) do total=total+a.amount*scale end
      local y=(h-total)/2
      for _,a in ipairs(col) do local x=pad+(w-2*pad-nw)*(last>0 and layer[a.id]/last or .5)
        local right=layer[a.id]<last;local color=a.color or palette[(layer[a.id])%#palette+1]
        out.nodes[a.id]={x=x,y=y,width=nw,height=a.amount*scale,color=color,label=a.label,value=format(a.amount,s),
          lx=right and x+nw+8 or x-128,ly=y+a.amount*scale/2-20,align=right and 'left' or 'right',opacity=a.amount>0 and 1 or 0}
        y=y+a.amount*scale+gap
      end
    end
    local ins,outs={},{};for _,a in ipairs(current) do ins[a.id]=0;outs[a.id]=0 end
    for _,e in ipairs(edges) do local a,b=out.nodes[e.from],out.nodes[e.to];local dy=e.value*scale
      local x1,x2=a.x+nw,b.x;local y1,y2=a.y+outs[e.from],b.y+ins[e.to];local mid=(x1+x2)/2
      out.links[e.id]={data=dy>0 and ('M %g %g C %g %g %g %g %g %g L %g %g C %g %g %g %g %g %g Z'):
        format(x1,y1,mid,y1,mid,y2,x2,y2,x2,y2+dy,mid,y2+dy,mid,y1+dy,x1,y1+dy) or '',color=e.color or a.color}
      outs[e.from]=outs[e.from]+dy;ins[e.to]=ins[e.to]+dy
    end
    return out
  end)
  for i,id in ipairs(nodeIds) do local p=parts.by_id[id]
    bind(p.shape,function(v) local a=v.nodes[id];return {x=a and a.x or 0,y=a and a.y or 0,width=a and a.width or 0,height=a and a.height or 0,fill=a and a.color or t.accent,opacity=a and a.opacity or 0} end)
    bind(p.label,function(v) local a=v.nodes[id];return {text=a and a.label or '',x=a and a.lx or 0,y=a and a.ly or 0,text_align=a and a.align or 'left',opacity=a and a.opacity or 0} end)
    bind(p.value,function(v) local a=v.nodes[id];return {text=a and a.value or '',x=a and a.lx or 0,y=a and a.ly+22 or 0,text_align=a and a.align or 'left',opacity=a and o.show_values~=false and a.opacity or 0} end)
  end
  for i,id in ipairs(linkIds) do bind(parts.links[i],function(v) local a=v.links[id];return {data=a and a.data or '',fill=a and a.color or t.accent} end) end
  return c
end)

named('gantt_chart',function(parent,o,t)
  local w,h=size(o,'width',640),size(o,'height',320);local p=box(o,w,h,124)
  local initial=records(R.resolve(o.tasks or {}),'Gantt tasks',64);local ids=keys(initial)
  local n=root(parent,o,w,h);local clip=n:clip{x=p.x,y=p.y,width=p.w,height=p.h}
  local parts=seriesParts(n,initial,t);parts.ticks={};parts.grid={};parts.dependencies={};parts.now=clip:path{stroke=o.now_color or t.error,stroke_width=2}
  local count=integer(o.tick_count,'Gantt tick_count',6,16)
  assert(count>=2,'Gantt needs at least two ticks')
  for i=1,count do
    parts.grid[i]=line(clip,0,0,0,p.h,o.grid_color or t.border,1);parts.grid[i]:set{opacity=.3}
    parts.ticks[i]=label(n,'',0,p.y+p.h+8,80,24,t,11,t.muted,{text_align='center'})
  end
  for _,id in ipairs(ids) do
    local a=parts.by_id[id];a.dependency=clip:path{stroke=o.dependency_color or t.muted,stroke_width=1.5,stroke_join='round'};parts.dependencies[#parts.dependencies+1]=a.dependency
    a.track=rect(clip,0,0,0,0,t.surface_alt,4);a.progress=rect(clip,0,0,0,0,t.accent,4)
    a.milestone=clip:path{fill=t.warning};a.label=label(n,'',0,0,p.x-12,26,t,13,t.foreground,{text_align='right'})
  end
  local c,bind=component(n,parts,o,function(s)
    local tasks=records(s.tasks,'Gantt tasks',64);local by=index(tasks,ids,'Gantt tasks');local lo,hi=0,1
    for i,a in ipairs(tasks) do
      a.start=finite(a.start,'task start',0);a.finish=finite(a.finish or a['end'],'task finish',a.start+nonnegative(a.duration,'task duration',1))
      assert(a.finish>=a.start,'task finish must not precede start');a.progress=clamp(finite(a.progress,'task progress',0))
      lo,hi=math.min(lo,a.start),math.max(hi,a.finish);a.row=i
    end
    lo,hi=finite(s.min,'Gantt min',lo),finite(s.max,'Gantt max',hi);assert(hi>lo,'Gantt max must exceed min')
    local row=nonnegative(s.row_height,'row_height',p.h/math.max(1,#tasks));local gap=nonnegative(s.row_gap,'row_gap',12)
    assert(row>gap,'Gantt row gap must be smaller than row height');local scroll=finite(s.scroll_offset,'Gantt scroll_offset',0)
    local function x(v) return (v-lo)/(hi-lo)*p.w end
    local out={items={},ticks={},now=s.now~=nil and path{{x(finite(s.now,'Gantt now')),0},{x(s.now),p.h}} or ''}
    local palette=colors(s,t)
    for _,a in ipairs(tasks) do local y=(a.row-1-scroll)*row+gap/2;local x1,x2=x(a.start),x(a.finish);local bh=row-gap
      local milestone=a.milestone==true or a.finish==a.start;local d=math.min(bh/2,8)
      out.items[a.id]={x=x1,y=y,width=x2-x1,height=bh,progress=(x2-x1)*a.progress,color=a.color or palette[(a.row-1)%#palette+1],label=a.label,
        milestone=milestone and path({{x1,y+bh/2-d},{x1+d,y+bh/2},{x1,y+bh/2+d},{x1-d,y+bh/2}},true) or '',bar=not milestone,cy=y+bh/2,finish=x2}
    end
    local visiting,done={},{}
    local function deps(id)
      assert(not visiting[id],'Gantt dependencies must be acyclic');if done[id] then return end;visiting[id]=true
      local a=by[id];local lines={};local target=out.items[id]
      for _,previous in ipairs(array(a.depends_on or {},'task depends_on')) do
        assert(by[previous] and previous~=id,'Gantt dependency must reference another existing task');deps(previous)
        local source=out.items[previous];local bend=source.finish+8;local tx=target.x-4
        lines[#lines+1]=path{{source.finish,source.cy},{bend,source.cy},{bend,target.cy},{tx,target.cy}}
        lines[#lines+1]=path{{tx-4,target.cy-3},{tx,target.cy},{tx-4,target.cy+3}}
      end
      target.dependency=table.concat(lines,' ');visiting[id]=nil;done[id]=true
    end
    for _,a in ipairs(tasks) do deps(a.id) end
    for i=1,count do local q=(i-1)/(count-1);out.ticks[i]={x=q*p.w,text=format(lo+q*(hi-lo),s.axis_format or {decimals=0,grouping=false})} end
    return out
  end)
  bind(parts.now,function(v) return {data=v.now} end)
  for i=1,count do bind(parts.grid[i],function(v) local x=v.ticks[i].x;return {data=path{{x,0},{x,p.h}}} end);bind(parts.ticks[i],function(v) return {text=v.ticks[i].text,x=p.x+v.ticks[i].x-40} end) end
  for _,id in ipairs(ids) do local pitem=parts.by_id[id]
    bind(pitem.track,function(v) local a=v.items[id];return {x=a and a.x or 0,y=a and a.y or 0,width=a and a.width or 0,height=a and a.height or 0,fill=a and a.color or t.accent,opacity=a and a.bar and .22 or 0} end)
    bind(pitem.progress,function(v) local a=v.items[id];return {x=a and a.x or 0,y=a and a.y or 0,width=a and a.progress or 0,height=a and a.height or 0,fill=a and a.color or t.accent,opacity=a and a.bar and 1 or 0} end)
    bind(pitem.milestone,function(v) local a=v.items[id];return {data=a and a.milestone or '',fill=a and a.color or t.accent} end)
    bind(pitem.dependency,function(v) return {data=v.items[id] and v.items[id].dependency or ''} end)
    bind(pitem.label,function(v) local a=v.items[id];return {text=a and a.label or '',y=a and p.y+a.y+a.height/2-13 or 0,opacity=a and a.cy>=0 and a.cy<=p.h and 1 or 0} end)
  end
  return c
end)

named('treemap',function(parent,o,t)
  local w,h=size(o,'width',560),size(o,'height',320)
  local ids,parents,initial,branches={},{},{},{}
  local function tree(items,parent,depth,declare)
    assert(depth<=12,'treemap nesting exceeds 12 levels');local out=records(items,'treemap items');local total=0
    for _,a in ipairs(out) do
      if declare then assert(parents[a.id]==nil,'treemap IDs must be globally unique');parents[a.id]=parent or false;branches[a.id]=a.children~=nil;ids[#ids+1]=a.id;initial[#initial+1]=a
      else assert(parents[a.id]~=nil and parents[a.id]==(parent or false) and branches[a.id]==(a.children~=nil),'treemap hierarchy is fixed') end
      if a.children then a.children,a.value=tree(a.children,a.id,depth+1,declare)
      else a.value=nonnegative(a.value,'treemap value',0) end
      total=total+a.value
    end
    assert(#ids<=128,'treemap supports at most 128 nodes');return out,total
  end
  tree(R.resolve(o.items or {}),nil,1,true)
  local n=root(parent,o,w,h);local parts=seriesParts(n,initial,t)
  for _,id in ipairs(ids) do local p=parts.by_id[id];p.shape=rect(n,0,0,0,0,t.accent,2);p.label=label(n,'',0,0,0,24,t,13,t.foreground);p.value=label(n,'',0,0,0,22,t,11,t.foreground) end
  local c,bind=component(n,parts,o,function(s)
    local items=tree(s.items,nil,1,false);local out={};local palette=colors(s,t);local gap=nonnegative(s.gap,'treemap gap',4)
    local padding=nonnegative(s.padding,'treemap padding',4);local header=nonnegative(s.header_height,'header_height',22)
    local serial=0;local seen={}
    local function layout(list,x,y,bw,bh)
      local active={};for _,a in ipairs(list) do assert(not seen[a.id],'treemap IDs must be globally unique');seen[a.id]=true;if a.value>0 then active[#active+1]=a end end
      local function split(first,last,x,y,bw,bh)
        if first>last then return end
        if first==last then local a=active[first];serial=serial+1
          local rw,rh=math.max(0,bw-gap),math.max(0,bh-gap);local branch=a.children~=nil
          local color=a.color or palette[(serial-1)%#palette+1]
          out[a.id]={x=x+gap/2,y=y+gap/2,width=rw,height=rh,color=color,label=a.label,value=format(a.value,s),
            branch=branch,selected=s.selected_id==a.id,showLabel=rw>=50 and rh>=24,showValue=not branch and rw>=50 and rh>=48}
          if branch then layout(a.children,x+gap/2+padding,y+gap/2+header,math.max(0,rw-2*padding),math.max(0,rh-header-padding)) end
          return
        end
        local total=0;for i=first,last do total=total+active[i].value end
        local sum,k=0,first
        while k<last do local nextSum=sum+active[k].value
          if k>first and math.abs(sum-total/2)<math.abs(nextSum-total/2) then break end
          sum=nextSum;k=k+1
        end
        local ratio=sum/total
        if bw>=bh then split(first,k-1,x,y,bw*ratio,bh);split(k,last,x+bw*ratio,y,bw*(1-ratio),bh)
        else split(first,k-1,x,y,bw,bh*ratio);split(k,last,x,y+bh*ratio,bw,bh*(1-ratio)) end
      end
      split(1,#active,x,y,bw,bh)
    end
    layout(items,0,0,w,h);return out
  end)
  for _,id in ipairs(ids) do local p=parts.by_id[id]
    bind(p.shape,function(v) local a=v[id];return {x=a and a.x or 0,y=a and a.y or 0,width=a and a.width or 0,height=a and a.height or 0,fill=a and a.color or t.accent,opacity=a and (a.branch and .16 or .75) or 0,stroke=a and a.selected and (o.selection_color or t.foreground) or '#00000000',stroke_width=a and a.selected and 2 or 0} end)
    bind(p.label,function(v) local a=v[id];return {text=a and a.showLabel and a.label or '',x=a and a.x+8 or 0,y=a and a.y+2 or 0,width=a and math.max(0,a.width-16) or 0} end)
    bind(p.value,function(v) local a=v[id];return {text=a and a.showValue and o.show_values~=false and a.value or '',x=a and a.x+8 or 0,y=a and a.y+25 or 0,width=a and math.max(0,a.width-16) or 0} end)
  end
  return c
end)





-- Convex polygon clipping provides actual intersections rather than painted
-- overlap rectangles. Circle borders remain native, mathematically exact ellipses.
local function intersect(subject,clip)
  for i=1,#clip do
    if #subject==0 then break end
    local a,b=clip[i],clip[i%#clip+1];local input=subject;subject={}
    local function cross(p) return (b[1]-a[1])*(p[2]-a[2])-(b[2]-a[2])*(p[1]-a[1]) end
    local previous=input[#input];local dp=cross(previous)
    for _,current in ipairs(input) do local dc=cross(current)
      if (dc>=0)~=(dp>=0) then local ratio=dp/(dp-dc);subject[#subject+1]={previous[1]+(current[1]-previous[1])*ratio,previous[2]+(current[2]-previous[2])*ratio} end
      if dc>=0 then subject[#subject+1]=current end;previous=current;dp=dc
    end
  end
  return subject
end
named('venn_diagram',function(parent,o,t)
  local w,h=size(o,'width',480),size(o,'height',320)
  local initial=records(R.resolve(o.sets or {{id='a',label='A'},{id='b',label='B'}}),'Venn sets',3)
  assert(#initial==2 or #initial==3,'Venn diagram needs two or three sets');local ids=keys(initial)
  local declared=records(R.resolve(o.intersections or {}),'Venn intersections',4);local regionIds=keys(declared)
  local n=root(parent,o,w,h);local parts={sets={},outlines={},labels={},intersections={},intersection_labels={},by_id={}}
  for i in ipairs(initial) do parts.sets[i]=n:ellipse{opacity=o.set_opacity or .18} end
  for i in ipairs(declared) do parts.intersections[i]=n:path{opacity=o.intersection_opacity or .18} end
  parts.highlight=n:path{opacity=o.highlight_opacity or .3}
  for i,a in ipairs(initial) do
    parts.outlines[i]=n:ellipse{fill='#00000000',stroke_width=o.line_width or 2}
    parts.labels[i]=label(n,'',0,0,130,44,t,14,t.foreground,{text_align='center'})
    parts.by_id[a.id]={circle=parts.sets[i],outline=parts.outlines[i],label=parts.labels[i]}
  end
  for i in ipairs(declared) do parts.intersection_labels[i]=label(n,'',0,0,110,26,t,13,t.foreground,{text_align='center'}) end
  local c,bind=component(n,parts,o,function(s)
    local sets=records(s.sets or initial,'Venn sets',3);local by=index(sets,ids,'Venn sets');assert(#sets==#ids,'Venn set count is fixed')
    local palette=colors(s,t);local out={sets={},regions={},highlight=''};local polys={}
    for i,id in ipairs(ids) do local a=by[id]
      local r=nonnegative(a.radius or s.radius,'Venn radius',math.min(w*(#ids==2 and .28 or .25),h*(#ids==2 and .4 or .32)))
      local cx=finite(a.x,'Venn center x',w*(#ids==2 and (i==1 and .38 or .62) or (i==1 and .37 or i==2 and .63 or .5)))
      local cy=finite(a.y,'Venn center y',h*(#ids==2 and .5 or (i==3 and .64 or .4)))
      local points={};for j=0,95 do local angle=2*math.pi*j/96;points[#points+1]={cx+r*math.cos(angle),cy+r*math.sin(angle)} end;polys[id]=points
      local lx=cx+(i==1 and -r*.5 or i==2 and r*.5 or 0);local ly=cy+(#ids==3 and i==3 and r*.45 or -r*.25)
      out.sets[id]={x=cx-r,y=cy-r,d=r*2,color=a.color or palette[(i-1)%#palette+1],label=a.label..(a.value~=nil and '\n'..format(a.value,s) or ''),lx=lx-65,ly=ly-22,cx=cx,cy=cy}
    end
    local function region(members)
      assert(type(members)=='table' and #members>=1 and #members<=#ids,'Venn region needs one to three set IDs')
      local result,seen,cx,cy=nil,{},0,0
      for _,id in ipairs(members) do assert(polys[id] and not seen[id],'Venn region references an unknown or repeated set');seen[id]=true
        result=result and intersect(result,polys[id]) or polys[id];cx=cx+out.sets[id].cx;cy=cy+out.sets[id].cy
      end
      cx,cy=cx/#members,cy/#members
      if #ids==3 and #members==2 then local centerY=(out.sets[ids[1]].cy+out.sets[ids[2]].cy+out.sets[ids[3]].cy)/3;cx=w/2+(cx-w/2)*1.8;cy=centerY+(cy-centerY)*1.8 end
      return path(result,true),cx,cy
    end
    if s.highlight then out.highlight=region(s.highlight) end
    local current=records(s.intersections or {},'Venn intersections',4);index(current,regionIds,'Venn intersections')
    for _,a in ipairs(current) do local data,cx,cy=region(a.sets);out.regions[a.id]={data=data,color=a.color or s.highlight_color or t.warning,label=a.label,x=cx-55,y=cy-13} end
    return out
  end)
  bind(parts.highlight,function(v) return {data=v.highlight,fill=o.highlight_color or t.warning} end)
  for i,id in ipairs(ids) do
    bind(parts.sets[i],function(v) local a=v.sets[id];return {x=a.x,y=a.y,width=a.d,height=a.d,fill=a.color} end)
    bind(parts.outlines[i],function(v) local a=v.sets[id];return {x=a.x,y=a.y,width=a.d,height=a.d,stroke=a.color} end)
    bind(parts.labels[i],function(v) local a=v.sets[id];return {text=a.label,x=a.lx,y=a.ly} end)
  end
  for i,id in ipairs(regionIds) do
    bind(parts.intersections[i],function(v) local a=v.regions[id];return {data=a and a.data or '',fill=a and a.color or t.warning} end)
    bind(parts.intersection_labels[i],function(v) local a=v.regions[id];return {text=a and a.label or '',x=a and a.x or 0,y=a and a.y or 0} end)
  end
  return c
end)

named('radar_chart',function(parent,o,t)
  local w,h=size(o,'width',480),size(o,'height',320)
  local declared=records(R.resolve(o.axes or {{id='a',label='A'},{id='b',label='B'},{id='c',label='C'}}),'radar axes',16)
  assert(#declared>=3,'radar chart needs at least three axes');local axisIds=keys(declared)
  local series=records(R.resolve(o.series or {}),'radar series',16);local ids=keys(series)
  local radius=size(o,'radius',math.min((w-140)/2,(h-90)/2));assert(radius>0,'radar radius must be positive')
  local cx,cy=w/2,(h-32)/2;local rings=integer(o.rings,'radar rings',4,12)
  local n=root(parent,o,w,h);local parts={grid={},axes={},axis_labels={},fills={},series={},points={},legend={},by_id={}}
  local function vertices(scale)
    local points={};for i=1,#axisIds do local a=-math.pi/2+2*math.pi*(i-1)/#axisIds;points[i]={cx+math.cos(a)*radius*scale,cy+math.sin(a)*radius*scale} end;return points
  end
  for i=1,rings do parts.grid[i]=n:path{data=path(vertices(i/rings),true),stroke=o.grid_color or t.border,stroke_width=1,opacity=.45} end
  for i,pt in ipairs(vertices(1)) do
    parts.axes[i]=line(n,cx,cy,pt[1],pt[2],o.axis_color or t.border,1)
    local a=-math.pi/2+2*math.pi*(i-1)/#axisIds
    parts.axis_labels[i]=label(n,'',cx+math.cos(a)*(radius+23)-60,cy+math.sin(a)*(radius+23)-12,120,24,t,12,t.foreground,{text_align='center'})
  end
  for i,a in ipairs(series) do
    parts.fills[i]=n:path{opacity=o.fill_opacity or .15}
    parts.series[i]=n:path{stroke_width=o.line_width or 2,stroke_join='round'};parts.points[i]={}
    for j in ipairs(axisIds) do parts.points[i][j]=n:ellipse{width=6,height=6} end
    parts.legend[i]=label(n,'',16+(i-1)*(w-32)/math.max(1,#series),h-27,(w-32)/math.max(1,#series),24,t,12,t.foreground)
    parts.by_id[a.id]={polygon=parts.series[i],fill=parts.fills[i],points=parts.points[i],legend=parts.legend[i]}
  end
  local c,bind=component(n,parts,o,function(s)
    local axes=records(s.axes or declared,'radar axes',16);local by=index(axes,axisIds,'radar axes');assert(#axes==#axisIds,'radar axis count is fixed')
    local normalized={};for _,id in ipairs(axisIds) do local a=by[id];local lo,hi=finite(a.min,'radar axis min',s.min or 0),finite(a.max,'radar axis max',s.max or 100)
      assert(hi>lo,'radar axis max must exceed min');normalized[id]={min=lo,max=hi,label=a.label}
    end
    local current=records(s.series,'radar series',16);index(current,ids,'radar series');local out={axes=normalized,series={}};local palette=colors(s,t)
    for i,a in ipairs(current) do local values=array(a.values or {},'radar values');local polygon={}
      for j,id in ipairs(axisIds) do local axis=normalized[id];local v=finite(type(id)=='string' and values[id]~=nil and values[id] or values[j],'radar value',axis.min)
        local ratio=clamp((v-axis.min)/(axis.max-axis.min));local angle=-math.pi/2+2*math.pi*(j-1)/#axisIds
        polygon[j]={cx+math.cos(angle)*radius*ratio,cy+math.sin(angle)*radius*ratio}
      end
      out.series[a.id]={data=path(polygon,true),points=polygon,color=a.color or palette[(i-1)%#palette+1],label=a.label,selected=s.selected_id==a.id}
    end
    return out
  end)
  for i,id in ipairs(axisIds) do bind(parts.axis_labels[i],function(v) return {text=v.axes[id].label} end) end
  for i,id in ipairs(ids) do
    bind(parts.fills[i],function(v) local a=v.series[id];return {data=a and a.data or '',fill=a and a.color or t.accent} end)
    bind(parts.series[i],function(v) local a=v.series[id];return {data=a and a.data or '',stroke=a and a.color or t.accent,stroke_width=a and a.selected and 3 or o.line_width or 2} end)
    bind(parts.legend[i],function(v) local a=v.series[id];return {text=a and o.legend~=false and a.label or '',color=a and a.color or t.foreground} end)
    for j,point in ipairs(parts.points[i]) do bind(point,function(v) local a=v.series[id];return {x=a and a.points[j][1]-3 or 0,y=a and a.points[j][2]-3 or 0,fill=a and a.color or t.accent,opacity=a and o.show_points~=false and 1 or 0} end) end
  end
  return c
end)

named('box_plot',function(parent,o,t)
  local w,h=size(o,'width',560),size(o,'height',320)
  local orientation=o.orientation or 'vertical';assert(orientation=='vertical' or orientation=='horizontal','box plot orientation must be vertical or horizontal')
  local p=box(o,w,h,orientation=='horizontal' and 100 or 48)
  local initial=records(R.resolve(o.items or {}),'box plot groups',32);local ids=keys(initial)
  local capacity=integer(o.outlier_capacity,'outlier_capacity',16,256);local n=root(parent,o,w,h)
  local parts=seriesParts(n,initial,t);parts.axes=axes(n,p,o,t,5)
  if orientation=='horizontal' then for i=1,5 do parts.axes.ticks[i]:set{text_align='center',width=64};end end
  local clip=n:clip{x=p.x,y=p.y,width=p.w,height=p.h};parts.content=clip
  for _,id in ipairs(ids) do local a=parts.by_id[id]
    a.whisker=clip:path{stroke_width=1.5};a.box=rect(clip,0,0,0,0,t.accent,2);a.median=clip:path{stroke=o.median_color or t.foreground,stroke_width=2}
    a.mean=clip:ellipse{width=6,height=6,fill=o.mean_color or t.warning};a.outliers={}
    for i=1,capacity do a.outliers[i]=clip:ellipse{width=o.outlier_size or 5,height=o.outlier_size or 5} end
    a.label=label(n,'',0,0,100,24,t,12,t.foreground,{text_align=orientation=='horizontal' and 'right' or 'center'})
  end
  local function statistics(a,s)
    local result={outliers={}}
    if a.samples then
      local data={};for i,v in ipairs(array(a.samples,'box samples')) do data[i]=finite(v,'box sample') end
      assert(#data>=1 and #data<=2048,'box samples need 1 to 2048 values');table.sort(data)
      local function quantile(q) local at=1+(#data-1)*q;local lo=math.floor(at);return data[lo]+(data[math.min(#data,lo+1)]-data[lo])*(at-lo) end
      result.q1,result.median,result.q3=quantile(.25),quantile(.5),quantile(.75)
      local whiskers=s.whiskers or 'tukey';assert(whiskers=='tukey' or whiskers=='minmax','box whiskers must be tukey or minmax')
      local iqr=result.q3-result.q1;local low,high=result.q1-1.5*iqr,result.q3+1.5*iqr;result.min,result.max=nil,nil
      local sum=0;for _,v in ipairs(data) do sum=sum+v
        if whiskers=='minmax' or v>=low and v<=high then result.min=result.min or v;result.max=v else result.outliers[#result.outliers+1]=v end
      end
      result.mean=sum/#data;result.extent_min,result.extent_max=data[1],data[#data]
    else
      for _,k in ipairs{'min','q1','median','q3','max'} do result[k]=finite(a[k],'box '..k) end
      assert(result.min<=result.q1 and result.q1<=result.median and result.median<=result.q3 and result.q3<=result.max,'box summary must be ordered min, q1, median, q3, max')
      for i,v in ipairs(a.outliers or {}) do result.outliers[i]=finite(v,'box outlier') end
      result.mean=a.mean~=nil and finite(a.mean,'box mean') or result.median;result.extent_min,result.extent_max=result.min,result.max
      for _,v in ipairs(result.outliers) do result.extent_min=math.min(result.extent_min,v);result.extent_max=math.max(result.extent_max,v) end
    end
    assert(#result.outliers<=capacity,'box outliers exceed outlier_capacity');return result
  end
  local c,bind=component(n,parts,o,function(s)
    assert((s.orientation or 'vertical')==orientation,'box plot orientation is fixed')
    local current=records(s.items,'box plot groups',32);index(current,ids,'box plot groups');local stats={};local lo,hi=math.huge,-math.huge
    for _,a in ipairs(current) do local v=statistics(a,s);stats[a.id]=v;lo,hi=math.min(lo,v.extent_min),math.max(hi,v.extent_max) end
    if lo==math.huge then lo,hi=0,1 elseif lo==hi then lo,hi=lo-.5,hi+.5 end
    lo,hi=finite(s.min,'box plot min',lo),finite(s.max,'box plot max',hi);assert(hi>lo,'box plot max must exceed min')
    local vertical=orientation=='vertical';local extent=vertical and p.h or p.w
    local function position(v) local q=(v-lo)/(hi-lo);return (vertical and 1-q or q)*extent end
    local cell=(vertical and p.w or p.h)/math.max(1,#current);local width=nonnegative(s.box_width,'box_width',math.min(48,cell*.5));assert(width<=cell,'box_width exceeds its slot')
    local palette=colors(s,t);local out={items={},ticks={}}
    for i,a in ipairs(current) do local v=stats[a.id];local center=cell*(i-.5);local q1,q3=position(v.q1),position(v.q3);local med=position(v.median)
      local low,high=position(v.min),position(v.max);local points={};local jitter=nonnegative(s.outlier_jitter,'outlier_jitter',0);local seed=finite(s.seed,'box seed',0)
      for j,value in ipairs(v.outliers) do local d=math.sin(j*12.9898+seed)*jitter;points[j]=vertical and {center+d,position(value)} or {position(value),center+d} end
      local whisker=vertical and path{{center,low},{center,high}}..' '..path{{center-width/4,low},{center+width/4,low}}..' '..path{{center-width/4,high},{center+width/4,high}} or
        path{{low,center},{high,center}}..' '..path{{low,center-width/4},{low,center+width/4}}..' '..path{{high,center-width/4},{high,center+width/4}}
      out.items[a.id]={x=vertical and center-width/2 or q1,y=vertical and q3 or center-width/2,width=vertical and width or q3-q1,height=vertical and q1-q3 or width,
        whisker=whisker,median=vertical and path{{center-width/2,med},{center+width/2,med}} or path{{med,center-width/2},{med,center+width/2}},
        mean=vertical and {center,position(v.mean)} or {position(v.mean),center},outliers=points,color=a.color or palette[(i-1)%#palette+1],label=a.label,
        lx=vertical and p.x+center-50 or 0,ly=vertical and p.y+p.h+8 or p.y+center-12,lw=vertical and 100 or p.x-12}
    end
    for i=1,5 do local q=(i-1)/4;out.ticks[i]={text=format(lo+q*(hi-lo),s.axis_format or {decimals=0,grouping=false}),
      x=vertical and 0 or p.x+q*p.w-32,y=vertical and p.y+p.h*(1-q)-12 or p.y+p.h+8,
      grid=vertical and path{{p.x,p.y+p.h*(1-q)},{p.x+p.w,p.y+p.h*(1-q)}} or path{{p.x+q*p.w,p.y},{p.x+q*p.w,p.y+p.h}}}
    end
    return out
  end)
  for i=1,5 do bind(parts.axes.ticks[i],function(v) return {text=v.ticks[i].text,x=v.ticks[i].x,y=v.ticks[i].y} end);bind(parts.axes.grid[i],function(v) return {data=v.ticks[i].grid} end) end
  for _,id in ipairs(ids) do local a=parts.by_id[id]
    bind(a.box,function(v) local b=v.items[id];return {x=b and b.x or 0,y=b and b.y or 0,width=b and b.width or 0,height=b and b.height or 0,fill=b and b.color or t.accent,opacity=b and .6 or 0} end)
    bind(a.whisker,function(v) local b=v.items[id];return {data=b and b.whisker or '',stroke=b and b.color or t.accent} end)
    bind(a.median,function(v) return {data=v.items[id] and v.items[id].median or ''} end)
    bind(a.mean,function(v) local b=v.items[id];return {x=b and b.mean[1]-3 or 0,y=b and b.mean[2]-3 or 0,opacity=b and o.show_mean and 1 or 0} end)
    bind(a.label,function(v) local b=v.items[id];return {text=b and b.label or '',x=b and b.lx or 0,y=b and b.ly or 0,width=b and b.lw or 0} end)
    for i,outlier in ipairs(a.outliers) do bind(outlier,function(v) local b=v.items[id];local pt=b and b.outliers[i];local d=o.outlier_size or 5;return {x=pt and pt[1]-d/2 or 0,y=pt and pt[2]-d/2 or 0,fill=b and b.color or t.accent,opacity=pt and 1 or 0} end) end
  end
  return c
end)

named('filmstrip',function(parent,o,t)
  local w,h=size(o,'width',640),size(o,'height',180)
  local function itemsOf(s)
    local items=s.items
    if s.src then assert(items==nil,'filmstrip accepts items or src/times');items={}
      for i,time in ipairs(array(s.times or {0},'filmstrip times')) do items[i]={id=tostring(i),src=s.src,kind='video',time=time} end
    end
    local normalized={};for i,a in ipairs(array(items or {},'filmstrip items')) do normalized[i]=type(a)=='string' and {src=a} or a end
    return records(normalized,'filmstrip items')
  end
  local initial=itemsOf(R.resolve(o));local ids=keys(initial)
  local fw=size(o,'frame_width',144);local fh=size(o,'frame_height',h-38);assert(fw>0 and fh>0 and h>=fh+30,'filmstrip frame dimensions do not fit')
  local n=root(parent,o,w,h);local clip=n:clip{width=w,height=h};local parts=seriesParts(n,initial,t);parts.content=clip
  local originals,videoInfo={},{}
  for i,a in ipairs(initial) do local p=parts.by_id[a.id];originals[a.id]=a
    p.root=clip:group{width=fw,height=h};p.mask=p.root:mask{width=fw,height=fh,shape='Rectangle',radius=o.radius or 6}
    rect(p.mask,0,0,fw,fh,a.fill or o.fill or t.surface_alt,0);p.content=p.mask:group{width=fw,height=fh}
    assert(a.kind==nil or a.kind=='image' or a.kind=='video','filmstrip kind must be image or video')
    if a.src then assert(type(a.src)=='string','filmstrip src must be a path')
      if a.kind=='video' then
        -- Thumbnails have an explicit source clock and no playback/audio track.
        p.media=p.content:import {type='Video',props={src=a.src,width=fw,height=fh,fit=a.fit or o.fit or 'cover',source_time=0}}
        videoInfo[a.id]=assert(M._video_info(p.media.props.src))
      else p.media=p.content:image{src=a.src,width=fw,height=fh,fit=a.fit or o.fit or 'cover'} end
    end
    if a.content then assert(type(a.content)=='function','filmstrip content must be a function');a.content(p.content,{id=a.id,index=i,width=fw,height=fh}) end
    p.border=p.root:rectangle{width=fw,height=fh,radius=o.radius or 6,fill='#00000000',stroke_width=2}
    p.caption=label(p.root,'',0,fh+5,fw,24,t,12,t.muted,{text_align='center'})
  end
  parts.playhead=clip:path{stroke=o.playhead_color or t.error,stroke_width=2};parts.playhead_head=clip:path{fill=o.playhead_color or t.error}
  local c,bind=component(n,parts,o,function(s)
    local current=itemsOf(s);index(current,ids,'filmstrip items');local gap=nonnegative(s.gap,'filmstrip gap',10);local scroll=finite(s.scroll_offset,'filmstrip scroll_offset',0)
    local selected=s.selected_id;local selectedIndex=math.floor(finite(s.index,'filmstrip index',1)+.5)
    local out={items={},playhead='',head=''};local times={}
    for i,a in ipairs(current) do local original=originals[a.id]
      assert(a.src==original.src and a.kind==original.kind and a.content==original.content,'filmstrip content is fixed')
      local time=nonnegative(a.time,'filmstrip time',i-1)
      if videoInfo[a.id] then assert(time<videoInfo[a.id].duration,'filmstrip time must be inside the video duration') end
      local x=(i-1-scroll)*(fw+gap);times[i]={time=time,x=x+fw/2}
      out.items[a.id]={x=x,time=time,caption=a.caption~=nil and tostring(a.caption) or format(time,{decimals=s.time_decimals or 2,grouping=false,suffix=' s'}),
        selected=selected~=nil and selected==a.id or selected==nil and i==selectedIndex}
    end
    if s.playhead~=nil and #times>0 then local time=finite(s.playhead,'filmstrip playhead');local x=times[1].x
      for i=2,#times do assert(times[i].time>times[i-1].time,'filmstrip playhead needs strictly increasing timestamps') end
      if time>=times[#times].time then x=times[#times].x
      else for i=2,#times do if time>=times[i-1].time and time<times[i].time then local ratio=(time-times[i-1].time)/(times[i].time-times[i-1].time);x=times[i-1].x+(times[i].x-times[i-1].x)*ratio;break end end end
      out.playhead=path{{x,0},{x,fh}};out.head=path({{x-5,0},{x+5,0},{x,7}},true)
    end
    return out
  end)
  for _,id in ipairs(ids) do local p=parts.by_id[id]
    bind(p.root,function(v) local a=v.items[id];return {x=a and a.x or 0,opacity=a and 1 or 0} end)
    bind(p.border,function(v) local a=v.items[id];return {stroke=a and a.selected and (o.selection_color or t.accent) or (o.border_color or t.border)} end)
    bind(p.caption,function(v) local a=v.items[id];return {text=a and o.show_timestamps~=false and a.caption or '',color=a and a.selected and (o.selection_color or t.accent) or t.muted} end)
    if videoInfo[id] then bind(p.media,function(v) return {source_time=v.items[id] and v.items[id].time or 0} end) end
  end
  bind(parts.playhead,function(v) return {data=v.playhead} end);bind(parts.playhead_head,function(v) return {data=v.head} end)
  return c
end)

end
