
return function(M,H)
local named,root,rect,text,finite,size=H.named,H.root,H.rect,H.text,H.finite,H.size
local function positive(value,label,fallback)
  value=finite(value,label,fallback);assert(value>0,label..' must be positive');return value
end
local function array(value,label)
  if value==nil then value={} end
  assert(type(value)=='table',label..' must be a dense array')
  local count=#value
  assert(count<=512,label..' exceeds 512 entries')
  for key in pairs(value) do
    assert(type(key)=='number' and key%1==0 and key>=1 and key<=count,label..' must be a dense array')
  end
  for i=1,count do assert(value[i]~=nil,label..' must be a dense array') end
  return value
end
local function records(value,label)
  local items,by={},{}
  for i,item in ipairs(array(value,label)) do
    assert(type(item)=='table' and type(item.id)=='string' and item.id:find('%S'),label..' need nonempty string IDs')
    assert(not by[item.id],label..' IDs must be unique')
    items[i]=item;by[item.id]=item
  end
  return items,by
end
local function references(value,by,label)
  local ids,seen={},{}
  for i,id in ipairs(array(value,label)) do
    assert(type(id)=='string' and by[id],label..' refers to an unknown ID: '..tostring(id))
    assert(not seen[id],label..' IDs must be unique');seen[id]=true;ids[i]=id
  end
  return ids
end
local function dimensions(o)
  assert(o.animate==nil or type(o.animate)=='boolean','hierarchy animate must be boolean')
  local d={nw=positive(o.node_width,'node_width',192),nh=positive(o.node_height,'node_height',82),
    gap=size(o,'gap',32),level_gap=positive(o.level_gap,'level_gap',64),
    partner_gap=size(o,'partner_gap',24),padding=size(o,'padding',20)}
  assert(d.nw>=90 and d.nh>=60,'hierarchy cards need node_width >= 90 and node_height >= 60')
  return d
end
local function organizationLayout(items,by,d)
  local children,roots,positions,spans={},{},{},{}
  for _,item in ipairs(items) do children[item.id]={} end
  for _,item in ipairs(items) do
    if item.parent~=nil then
      assert(type(item.parent)=='string' and by[item.parent],'organization parent refers to an unknown ID')
      assert(item.parent~=item.id,'organization cannot report to itself')
      local siblings=children[item.parent];siblings[#siblings+1]=item.id
    else roots[#roots+1]=item.id end
  end
  local visiting={}
  local function span(id)
    if spans[id] then return spans[id] end
    assert(not visiting[id],'organization contains a reporting cycle');visiting[id]=true
    local width=0
    for i,child in ipairs(children[id]) do width=width+span(child)+(i>1 and d.gap or 0) end
    visiting[id]=nil;spans[id]=math.max(d.nw,width);return spans[id]
  end
  for _,item in ipairs(items) do span(item.id) end
  local width,maxDepth=0,0
  for i,id in ipairs(roots) do width=width+spans[id]+(i>1 and d.gap or 0) end
  local function place(id,left,depth)
    positions[id]={x=left+(spans[id]-d.nw)/2,y=depth*(d.nh+d.level_gap),depth=depth}
    maxDepth=math.max(maxDepth,depth)
    local total=0
    for i,child in ipairs(children[id]) do total=total+spans[child]+(i>1 and d.gap or 0) end
    local x=left+(spans[id]-total)/2
    for _,child in ipairs(children[id]) do place(child,x,depth+1);x=x+spans[child]+d.gap end
  end
  local left=0
  for _,id in ipairs(roots) do place(id,left,0);left=left+spans[id]+d.gap end
  local links={}
  for _,item in ipairs(items) do
    if #children[item.id]>0 then links[#links+1]={parents={item.id},children=children[item.id]} end
  end
  return positions,links,width,#items>0 and maxDepth*(d.nh+d.level_gap)+d.nh or 0,maxDepth
end
local function genealogyLayout(items,by,input,d)
  local sets,order={},{}
  for i,item in ipairs(items) do sets[item.id]=item.id;order[item.id]=i end
  local function find(id)
    if sets[id]~=id then sets[id]=find(sets[id]) end
    return sets[id]
  end
  local links,birthFamily={},{}
  for _,family in ipairs(array(input,'families')) do
    assert(type(family)=='table','family must be a record')
    local parents=references(family.parents,by,'family parents')
    local children=references(family.children,by,'family children')
    assert(#parents>=1 and #parents<=2,'family needs one or two parents')
    for _,child in ipairs(children) do
      for _,parent in ipairs(parents) do assert(child~=parent,'person cannot be their own parent') end
      assert(not birthFamily[child],'person belongs to more than one parent family');birthFamily[child]=true
    end
    if #parents==2 then sets[find(parents[2])]=find(parents[1]) end
    links[#links+1]={parents=parents,children=children}
  end
  local units,unitList={},{}
  for _,item in ipairs(items) do
    local id=find(item.id)
    if not units[id] then
      units[id]={id=id,members={},incoming={},index=order[item.id]};unitList[#unitList+1]=units[id]
    end
    units[id].members[#units[id].members+1]=item.id
  end
  for _,link in ipairs(links) do
    local parent=find(link.parents[1])
    for _,child in ipairs(link.children) do
      local target=find(child)
      assert(target~=parent,'genealogy contains an ancestry/partnership cycle')
      units[target].incoming[parent]=true
    end
  end
  local visiting={}
  local function depth(unit)
    if unit.depth then return unit.depth end
    assert(not visiting[unit.id],'genealogy contains an ancestry cycle');visiting[unit.id]=true
    local value=0
    for id in pairs(unit.incoming) do value=math.max(value,depth(units[id])+1) end
    visiting[unit.id]=nil;unit.depth=value;return value
  end
  local rows,maxDepth,width={},0,0
  for _,unit in ipairs(unitList) do
    local level=depth(unit);maxDepth=math.max(maxDepth,level)
    rows[level]=rows[level] or {};rows[level][#rows[level]+1]=unit
    unit.width=#unit.members*d.nw+(#unit.members-1)*d.partner_gap
    unit.children={}
  end
  -- A forest of unions can use descendant spans, avoiding overlapping
  -- family rails in broad trees. Shared ancestry falls back to row layout.
  local forest,roots=true,{}
  for _,unit in ipairs(unitList) do
    local count,parent=0,nil
    for id in pairs(unit.incoming) do count=count+1;parent=id end
    if count==0 then roots[#roots+1]=unit
    elseif count==1 then
      local children=units[parent].children;children[#children+1]=unit
    else forest=false end
  end
  if forest then
    local function span(unit)
      local total=0
      for i,child in ipairs(unit.children) do total=total+span(child)+(i>1 and d.gap or 0) end
      unit.span=math.max(unit.width,total);unit.child_span=total;return unit.span
    end
    for i,unit in ipairs(roots) do width=width+span(unit)+(i>1 and d.gap or 0) end
    local positions={}
    local function place(unit,left)
      local x=left+(unit.span-unit.width)/2
      for i,id in ipairs(unit.members) do
        positions[id]={x=x+(i-1)*(d.nw+d.partner_gap),y=unit.depth*(d.nh+d.level_gap),depth=unit.depth}
      end
      x=left+(unit.span-unit.child_span)/2
      for _,child in ipairs(unit.children) do place(child,x);x=x+child.span+d.gap end
    end
    local left=0
    for _,unit in ipairs(roots) do place(unit,left);left=left+unit.span+d.gap end
    return positions,links,width,#items>0 and maxDepth*(d.nh+d.level_gap)+d.nh or 0,maxDepth
  end
  for level=0,maxDepth do
    local row,total=rows[level] or {},0
    for i,unit in ipairs(row) do total=total+unit.width+(i>1 and d.gap or 0) end
    width=math.max(width,total)
  end
  local positions={}
  for level=0,maxDepth do
    local row,total=rows[level] or {},0
    -- Order descendant unions near their parents, with stable input-order ties.
    for _,unit in ipairs(row) do
      local sum,count=0,0
      for id in pairs(unit.incoming) do sum=sum+(units[id].center or 0);count=count+1 end
      unit.rank=count>0 and sum/count or unit.index
    end
    table.sort(row,function(a,b) return a.rank==b.rank and a.index<b.index or a.rank<b.rank end)
    for i,unit in ipairs(row) do total=total+unit.width+(i>1 and d.gap or 0) end
    local x=(width-total)/2
    for _,unit in ipairs(row) do
      unit.center=x+unit.width/2
      for i,id in ipairs(unit.members) do
        positions[id]={x=x+(i-1)*(d.nw+d.partner_gap),y=level*(d.nh+d.level_gap),depth=level}
      end
      x=x+unit.width+d.gap
    end
  end
  return positions,links,width,#items>0 and maxDepth*(d.nh+d.level_gap)+d.nh or 0,maxDepth
end
local function initials(name)
  local out={}
  for word in tostring(name):gmatch('%S+') do
    out[#out+1]=word:sub(1,(utf8.offset(word,2) or (#word+1))-1)
    if #out==2 then break end
  end
  return string.upper(table.concat(out))
end
local function build(parent,o,t,items,positions,links,w,h,maxDepth,d)
  local width=positive(o.width,'width',w+2*d.padding)
  local height=positive(o.height,'height',h+2*d.padding)
  assert(width>2*d.padding and height>2*d.padding or #items==0,'hierarchy padding leaves no content area')
  local scale=math.min(1,w>0 and (width-2*d.padding)/w or 1,h>0 and (height-2*d.padding)/h or 1)
  local n=root(parent,o,width,height)
  local content=n:group{x=(width-w*scale)/2,y=(height-h*scale)/2,width=w,height=h,scale_x=scale,scale_y=scale}
  local parts={content=content,nodes={},by_id={},edges={},partners={},incoming={},
    layout={width=w,height=h,scale=scale,levels=#items>0 and maxDepth+1 or 0}}
  local function edge(paths,level,parents,children,partner)
    local group=content:group{width=w,height=h}
    local item={root=group,paths={},level=level,parents=parents,children=children,partner=partner}
    for _,data in ipairs(paths) do
      item.paths[#item.paths+1]=group:path{data=data,stroke=o.line_color or t.border,
        stroke_width=size(o,'line_width',2),stroke_cap='round',stroke_join='round'}
    end
    parts.edges[#parts.edges+1]=item
    if partner then parts.partners[#parts.partners+1]=item end
    for _,id in ipairs(children) do parts.incoming[id]=item end
    return item
  end
  for _,link in ipairs(links) do
    local a=positions[link.parents[1]]
    local hx,hy=a.x+d.nw/2,a.y+d.nh
    if #link.parents==2 then
      local b=positions[link.parents[2]]
      if a.x>b.x then a,b=b,a end
      local data
      if b.x-a.x<=d.nw+d.partner_gap+.01 then
        hx,hy=(a.x+d.nw+b.x)/2,a.y+d.nh/2
        data=('M %g %g L %g %g'):format(a.x+d.nw,hy,b.x,hy)
      else
        hx=(a.x+b.x+d.nw)/2;hy=a.y+d.nh+d.level_gap*.22
        data=('M %g %g L %g %g L %g %g L %g %g')
          :format(a.x+d.nw/2,a.y+d.nh,a.x+d.nw/2,hy,b.x+d.nw/2,hy,b.x+d.nw/2,b.y+d.nh)
      end
      edge({data},a.depth+1,link.parents,{},true)
    end
    local levels={}
    for _,id in ipairs(link.children) do
      local level=positions[id].depth;levels[level]=levels[level] or {};levels[level][#levels[level]+1]=id
    end
    local sorted={};for level in pairs(levels) do sorted[#sorted+1]=level end;table.sort(sorted)
    for _,level in ipairs(sorted) do
      local children=levels[level]
      local y=positions[children[1]].y
      local rail=(a.y+d.nh+y)/2
      local paths={('M %g %g L %g %g'):format(hx,hy,hx,rail)}
      for _,id in ipairs(children) do
        local x=positions[id].x+d.nw/2
        paths[#paths+1]=('M %g %g L %g %g L %g %g'):format(hx,rail,x,rail,x,y)
      end
      edge(paths,level,link.parents,children)
    end
  end
  for i,item in ipairs(items) do
    local p=positions[item.id]
    local node=content:group{x=p.x,y=p.y,width=d.nw,height=d.nh}
    local color=item.color or o.accent or t.accent
    local surface=rect(node,0,0,d.nw,d.nh,item.fill or o.fill or t.surface,
      size(o,'radius',12),{stroke=o.border_color or t.border,stroke_width=1})
    local name=tostring(item.name or item.label or item.title or item.id)
    local avatar=H.builders.avatar(node,{x=14,y=(d.nh-36)/2,width=36,
      initials=item.initials or initials(name),src=item.image,fill=color},t)
    local tx,tw=62,d.nw-74
    local font=positive(o.font_size,'font_size',17)
    local measured=M.text.measure_text(name,{font_size=font,font_family=t.font_family,font_weight=700,width=100000,wrap='none'})
    font=math.min(font,font*tw/math.max(tw,measured.width))
    local title=text(node,name,tx,d.nh/2-26,tw,28,t,font,t.foreground,{font_weight=700})
    local subtitle=text(node,item.role or item.subtitle or item.dates or '',tx,d.nh/2+3,tw,22,t,
      size(o,'detail_size',12),t.muted)
    parts.nodes[i]={root=node,surface=surface,title=title,subtitle=subtitle,avatar=avatar}
    parts.by_id[item.id]=parts.nodes[i]
  end
  local c={root=n,parts=parts}
  local animation,owner
  local function phase(time,at,duration,easing)
    return H.ease(duration==0 and (time>=at and 1 or 0) or (time-at)/duration,easing)
  end
  local function beginning(level)
    if level==0 then return animation.at end
    return animation.at+animation.duration+animation.gap+
      (level-1)*(animation.connector+animation.duration+animation.gap)
  end
  local function paint(ctx)
    for i,item in ipairs(items) do
      local p=positions[item.id]
      local alpha=animation and phase(ctx.time,beginning(p.depth)+(p.depth>0 and animation.connector or 0),
        animation.duration,animation.easing) or 1
      parts.nodes[i].root:set{opacity=alpha,y=p.y+10*(1-alpha)}
    end
    for _,item in ipairs(parts.edges) do
      local stem,branches=1,1
      if animation then
        if item.partner then
          local level=item.level-1
          local at=beginning(level)+(level>0 and animation.connector or 0)
          stem=phase(ctx.time,at,animation.duration,animation.easing);branches=stem
        else
          local at=beginning(item.level)
          local stemDuration=animation.connector/3
          stem=phase(ctx.time,at,stemDuration,animation.easing)
          branches=phase(ctx.time,at+stemDuration,animation.connector-stemDuration,animation.easing)
        end
      end
      item.root:set{opacity=(stem>0 or branches>0) and 1 or 0}
      for i,path in ipairs(item.paths) do
        local draw=i==1 and stem or branches
        path:set{trim_end=draw,opacity=draw>0 and 1 or 0}
      end
    end
  end
  local function animate(self,stage,timing)
    timing=timing or {};assert(type(timing)=='table','animation timing must be a table')
    assert(timing.animate==nil or type(timing.animate)=='boolean','hierarchy animate must be boolean')
    if o.animate==false or timing.animate==false then animation=nil;paint({time=0});return self end
    if type(stage)=='table' and stage.root then stage=stage.root end
    assert(type(stage)=='table' and type(stage.on_frame)=='function','animation requires a Layercake stage')
    assert(owner==nil or owner==stage,'hierarchy animations must share a stage')
    local spec={at=finite(timing.at,'animation at',0),duration=size(timing,'duration',.4),
      connector=size(timing,'connector_duration',.3),gap=size(timing,'level_gap',.1),easing=timing.easing}
    H.ease(0,spec.easing)
    animation=spec;paint({time=-math.huge})
    if not owner then owner=stage;stage:on_frame(paint) end
    return self
  end
  paint({time=0})
  return c,animate
end
named('organization_chart',function(parent,o,t)
  local items,by=records(o.nodes,'organization nodes')
  local d=dimensions(o)
  local positions,links,w,h,depth=organizationLayout(items,by,d)
  local c,animate=build(parent,o,t,items,positions,links,w,h,depth,d)
  function c:animate(stage,timing) return animate(self,stage,timing) end
  return c
end)
named('genealogical_tree',function(parent,o,t)
  local items,by=records(o.people,'genealogy people')
  local d=dimensions(o)
  local positions,links,w,h,depth=genealogyLayout(items,by,o.families,d)
  local c,animate=build(parent,o,t,items,positions,links,w,h,depth,d)
  function c:animate(stage,timing) return animate(self,stage,timing) end
  return c
end)
end
