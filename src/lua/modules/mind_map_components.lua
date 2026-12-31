
return function(M,D,H)
local named=H.named
named('mind_map',function(parent,o,t)
  local items,by=D.records(o.nodes,'mind map nodes')
  local nw,nh,gap,levelGap=D.dimensions(o)
  local layout=o.layout or 'horizontal';assert(layout=='horizontal' or layout=='radial','mind map layout must be horizontal or radial')
  local children,roots,levels=D.forest(items,by)
  local contents=D.node_contents(items,o,t,nw,nh)
  assert(#items==0 or #roots==1,'mind map needs one central root')
  local center=roots[1];local positions={}
  if center then
    for _,item in ipairs(items) do
      if item.side~=nil then assert(item.parent==center and (item.side=='left' or item.side=='right'),'side belongs to a root branch and must be left or right') end
    end
    if layout=='horizontal' then
      local spans={}
      local function span(id)
        local total=0;for i,child in ipairs(children[id]) do total=total+span(child)+(i>1 and gap or 0) end
        spans[id]=math.max(nh,total);return spans[id]
      end
      span(center);local sides={left={},right={}}
      for i,id in ipairs(children[center]) do
        local side=by[id].side or (i%2==1 and 'left' or 'right');table.insert(sides[side],id)
      end
      positions[center]={x=0,y=-nh/2,level=0}
      local function place(id,top,sign)
        local level=levels[id];positions[id]={x=sign*level*(nw+levelGap),y=top+(spans[id]-nh)/2,level=level}
        local total=0;for i,child in ipairs(children[id]) do total=total+spans[child]+(i>1 and gap or 0) end
        local y=top+(spans[id]-total)/2
        for _,child in ipairs(children[id]) do place(child,y,sign);y=y+spans[child]+gap end
      end
      for _,side in ipairs{'left','right'} do
        local total=0;for i,id in ipairs(sides[side]) do total=total+spans[id]+(i>1 and gap or 0) end
        local y=-total/2
        for _,id in ipairs(sides[side]) do place(id,y,side=='left' and -1 or 1);y=y+spans[id]+gap end
      end
    else
      local leaves={}
      local function count(id)
        local n=0;for _,child in ipairs(children[id]) do n=n+count(child) end
        leaves[id]=math.max(1,n);return leaves[id]
      end
      local total=count(center)
      local diagonal=math.sqrt(nw*nw+nh*nh)+gap
      local distance=math.max(diagonal+levelGap,total*diagonal/math.max(1,2*math.pi))
      positions[center]={x=-nw/2,y=-nh/2,level=0}
      local function place(id,start,finish)
        local angle=(start+finish)/2;local radius=levels[id]*distance
        positions[id]={x=math.cos(angle)*radius-nw/2,y=math.sin(angle)*radius-nh/2,level=levels[id]}
        local angleStart=start
        for _,child in ipairs(children[id]) do
          local angleEnd=angleStart+(finish-start)*leaves[child]/leaves[id]
          place(child,angleStart,angleEnd);angleStart=angleEnd
        end
      end
      local angle=-math.pi
      for _,id in ipairs(children[center]) do local finish=angle+2*math.pi*leaves[id]/total;place(id,angle,finish);angle=finish end
    end
  end
  local collapsed=D.ids(o.collapsed,by,'collapsed branches')
  local w,h=D.normalize(positions,nw,nh);local c,control=D.make(parent,o,t,w,h)
  for _,item in ipairs(items) do
    if item.parent then
      local a,b=positions[item.parent],positions[item.id];local data
      if layout=='horizontal' then
        local right=b.x>a.x;local x1=right and a.x+nw or a.x;local x2=right and b.x or b.x+nw
        local y1,y2=a.y+nh/2,b.y+nh/2;local mid=(x1+x2)/2
        data=('M %g %g C %g %g %g %g %g %g'):format(x1,y1,mid,y1,mid,y2,x2,y2)
      else data=('M %g %g L %g %g'):format(a.x+nw/2,a.y+nh/2,b.x+nw/2,b.y+nh/2) end
      D.edge(c,item.parent,item.id,data,b.level)
    end
  end
  for _,item in ipairs(items) do
    local p=positions[item.id]
    D.card(c,item.id,item.label or item.name,p.x,p.y,nw,nh,p.level,{fill=item.id==center and (o.root_fill or t.surface_alt) or nil,content=contents[item.id]})
  end
  local initial,tracks={},{}
  for _,item in ipairs(items) do initial[item.id]=1;tracks[item.id]={} end
  for _,id in ipairs(collapsed) do initial[id]=0 end
  local function expanded(id,time) return D.sample(tracks[id],time,{[id]=initial[id]})[id] end
  control.visibility=function(id,time)
    local visible=1;local item=by[id]
    while item and item.parent do visible=visible*expanded(item.parent,time);item=by[item.parent] end
    return visible
  end
  function c:animate(stage,timing) return control.animate(self,stage,timing) end
  function c:highlight(stage,ids,timing) return control.highlight(self,stage,ids,timing) end
  function c:collapse(stage,id,timing)
    assert(by[id],'collapse refers to an unknown branch');timing=timing or {}
    assert(timing.collapsed==nil or type(timing.collapsed)=='boolean','collapsed must be boolean')
    control.bind(stage);D.schedule(tracks[id],{[id]=timing.collapsed==false and 1 or 0},timing,{[id]=initial[id]})
    control.paint(control.time);return self
  end
  control.paint(0);return c
end)
end
