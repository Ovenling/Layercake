
return function(M,D,H)
local named=H.named
named('decision_tree',function(parent,o,t)
  local items,by=D.records(o.nodes,'decision nodes')
  local nw,nh,gap,levelGap=D.dimensions(o)
  local positions,w,h,children=D.tree(items,by,nw,nh,gap,levelGap)
  local contents=D.node_contents(items,o,t,nw,nh,function(id) return #children[id]>0 end)
  local function route(ids)
    ids=D.ids(ids,by,'selected path')
    if #ids>0 then assert(by[ids[1]].parent==nil,'selected path must begin at a root') end
    for i=2,#ids do assert(by[ids[i]].parent==ids[i-1],'selected path must follow contiguous branches') end
    return ids
  end
  local selected=route(o.selected_path)
  local c,control=D.make(parent,o,t,w,h)
  for _,item in ipairs(items) do
    if item.parent then
      local a,b=positions[item.parent],positions[item.id]
      local x1,x2=a.x+nw/2,b.x+nw/2;local y1,y2=a.y+nh,b.y;local rail=(y1+y2)/2
      local edge=D.edge(c,item.parent,item.id,('M %g %g L %g %g L %g %g L %g %g'):format(x1,y1,x1,rail,x2,rail,x2,y2),b.level,item.choice,(x1+x2)/2,rail)
      edge.label_matches_line=true
    end
  end
  for _,item in ipairs(items) do
    local p=positions[item.id];D.card(c,item.id,item.label or item.name,p.x,p.y,nw,nh,p.level,{diamond=#children[item.id]>0,content=contents[item.id]})
  end
  for _,id in ipairs(selected) do control.initial[id]=1 end
  function c:animate(stage,timing) return control.animate(self,stage,timing) end
  function c:highlight(stage,ids,timing) return control.highlight(self,stage,ids,timing) end
  function c:select_path(stage,ids,timing) return control.highlight(self,stage,route(ids),timing) end
  control.paint(0);return c
end)
end
