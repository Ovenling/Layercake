
return function(M,D,H)
local named=H.named
named('dependency_graph',function(parent,o,t)
  local items,by=D.records(o.nodes,'dependency nodes')
  local nw,nh,gap,levelGap=D.dimensions(o)
  local edges,incoming,outgoing,degree={},{},{},{}
  for _,item in ipairs(items) do incoming[item.id]={};outgoing[item.id]={};degree[item.id]=0 end
  local seen={}
  for _,link in ipairs(D.array(o.edges,'dependency edges')) do
    assert(type(link)=='table' and by[link.from] and by[link.to],'dependency edge refers to an unknown ID')
    assert(link.from~=link.to,'dependency cannot refer to itself')
    local key=link.from..'\0'..link.to;assert(not seen[key],'duplicate dependency edge');seen[key]=true
    edges[#edges+1]=link;table.insert(incoming[link.to],link.from);table.insert(outgoing[link.from],link.to);degree[link.to]=degree[link.to]+1
  end
  local queue,levels={},{}
  for _,item in ipairs(items) do if degree[item.id]==0 then queue[#queue+1]=item.id;levels[item.id]=0 end end
  local cursor=1
  while cursor<=#queue do
    local id=queue[cursor];cursor=cursor+1
    for _,child in ipairs(outgoing[id]) do
      levels[child]=math.max(levels[child] or 0,levels[id]+1);degree[child]=degree[child]-1
      if degree[child]==0 then queue[#queue+1]=child end
    end
  end
  assert(#queue==#items,'dependency graph contains a cycle')
  local columns,maxLevel,maxRows={},0,0
  for _,item in ipairs(items) do local level=levels[item.id];columns[level]=columns[level] or {};table.insert(columns[level],item.id);maxLevel=math.max(maxLevel,level);maxRows=math.max(maxRows,#columns[level]) end
  local w=#items>0 and maxLevel*(nw+levelGap)+nw or 0
  local h=maxRows>0 and maxRows*(nh+gap)-gap or 0
  local positions={}
  for level=0,maxLevel do
    local ids=columns[level] or {};local top=(h-(#ids*(nh+gap)-gap))/2
    for i,id in ipairs(ids) do positions[id]={x=level*(nw+levelGap),y=top+(i-1)*(nh+gap),level=level} end
  end
  local c,control=D.make(parent,o,t,w,h)
  for _,link in ipairs(edges) do
    local a,b=positions[link.from],positions[link.to]
    local x1,x2=a.x+nw,b.x;local y1,y2=a.y+nh/2,b.y+nh/2;local mid=(x1+x2)/2
    local edge=D.edge(c,link.from,link.to,('M %g %g L %g %g L %g %g L %g %g'):format(x1,y1,mid,y1,mid,y2,x2,y2),b.level,link.label,mid,(y1+y2)/2)
    D.arrow(edge,x2,y2,1,o.line_color or t.border)
  end
  for _,item in ipairs(items) do local p=positions[item.id];D.card(c,item.id,item.label or item.name,p.x,p.y,nw,nh,p.level) end
  function c:animate(stage,timing) return control.animate(self,stage,timing) end
  function c:highlight(stage,ids,timing) return control.highlight(self,stage,ids,timing) end
  function c:highlight_dependencies(stage,id,timing)
    assert(by[id],'dependency highlight refers to an unknown ID')
    local ids,visited={},{}
    local function visit(target)
      if visited[target] then return end;visited[target]=true
      for _,source in ipairs(incoming[target]) do visit(source) end;ids[#ids+1]=target
    end
    visit(id);return control.highlight(self,stage,ids,timing)
  end
  control.paint(0);return c
end)
end
