
return function(M,H)
local D={}
function D.positive(value,label,fallback)
  value=H.finite(value,label,fallback);assert(value>0,label..' must be positive');return value
end
function D.array(value,label)
  if value==nil then return {} end
  assert(type(value)=='table',label..' must be a dense array')
  local n=#value;assert(n<=512,label..' exceeds 512 entries')
  for k in pairs(value) do assert(type(k)=='number' and k%1==0 and k>=1 and k<=n,label..' must be a dense array') end
  for i=1,n do assert(value[i]~=nil,label..' must be a dense array') end
  return value
end
function D.records(value,label)
  local items,by={},{}
  for i,v in ipairs(D.array(value,label)) do
    assert(type(v)=='table' and type(v.id)=='string' and v.id:find('%S'),label..' need nonempty string IDs')
    assert(not by[v.id],label..' IDs must be unique');items[i]=v;by[v.id]=v
  end
  return items,by
end
function D.ids(value,by,label)
  local ids,seen={},{}
  for i,id in ipairs(D.array(value,label)) do
    assert(type(id)=='string' and by[id],label..' refers to an unknown ID: '..tostring(id))
    assert(not seen[id],label..' IDs must be unique');ids[i]=id;seen[id]=true
  end
  return ids
end
function D.dimensions(o)
  local nw,nh=D.positive(o.node_width,'node_width',180),D.positive(o.node_height,'node_height',64)
  assert(nw>=80 and nh>=40,'diagram cards need node_width >= 80 and node_height >= 40')
  return nw,nh,H.size(o,'gap',32),D.positive(o.level_gap,'level_gap',110)
end
function D.forest(items,by)
  local children,roots,levels={},{},{}
  for _,v in ipairs(items) do children[v.id]={} end
  for _,v in ipairs(items) do
    if v.parent~=nil then
      assert(type(v.parent)=='string' and by[v.parent],'parent refers to an unknown ID')
      assert(v.parent~=v.id,'node cannot parent itself')
      local list=children[v.parent];list[#list+1]=v.id
    else roots[#roots+1]=v.id end
  end
  local visiting={}
  local function level(id)
    if levels[id]~=nil then return levels[id] end
    assert(not visiting[id],'parent graph contains a cycle');visiting[id]=true
    levels[id]=by[id].parent and level(by[id].parent)+1 or 0;visiting[id]=nil;return levels[id]
  end
  for _,v in ipairs(items) do level(v.id) end
  return children,roots,levels
end
function D.tree(items,by,nw,nh,gap,levelGap)
  local children,roots,levels=D.forest(items,by)
  local spans,positions,maxLevel={}, {},0
  local function span(id)
    local total=0
    for i,child in ipairs(children[id]) do total=total+span(child)+(i>1 and gap or 0) end
    spans[id]=math.max(nw,total);return spans[id]
  end
  local width=0;for i,id in ipairs(roots) do width=width+span(id)+(i>1 and gap or 0) end
  local function place(id,left)
    local level=levels[id];maxLevel=math.max(maxLevel,level)
    positions[id]={x=left+(spans[id]-nw)/2,y=level*(nh+levelGap),level=level}
    local total=0;for i,child in ipairs(children[id]) do total=total+spans[child]+(i>1 and gap or 0) end
    local x=left+(spans[id]-total)/2
    for _,child in ipairs(children[id]) do place(child,x);x=x+spans[child]+gap end
  end
  local x=0;for _,id in ipairs(roots) do place(id,x);x=x+spans[id]+gap end
  return positions,width,#items>0 and maxLevel*(nh+levelGap)+nh or 0,children,roots
end
function D.normalize(positions,nw,nh)
  local left,top,right,bottom=math.huge,math.huge,-math.huge,-math.huge
  for _,p in pairs(positions) do left=math.min(left,p.x);top=math.min(top,p.y);right=math.max(right,p.x+nw);bottom=math.max(bottom,p.y+nh) end
  if left==math.huge then return 0,0 end
  for _,p in pairs(positions) do p.x=p.x-left;p.y=p.y-top end
  return right-left,bottom-top
end
function D.copy(value) local result={};for k,v in pairs(value or {}) do result[k]=v end;return result end
-- Preflight formatted node content before attaching any component root.
function D.node_contents(items,o,t,nw,nh,diamond)
  local contents={};local font=math.floor(D.positive(o.font_size,'font_size',20))
  assert(font>=1 and font<=4096,'node font_size must be between 1 and 4096')
  for _,item in ipairs(items) do
    assert(item.rich_text==nil or type(item.rich_text)=='string','node rich_text must be HTML text')
    if item.rich_text~=nil or item.image~=nil then
      local isDiamond=diamond and diamond(item.id)
      local w,h=isDiamond and nw*.6 or nw-24,isDiamond and nh*.38 or nh-24
      local cfg={rich=item.rich_text~=nil,text=item.rich_text or tostring(item.label or item.name or item.id),
        x=(nw-w)/2,y=(nh-h)/2,width=w,height=h}
      local textX,textY,textW,textH=cfg.x,cfg.y,w,h
      if item.image~=nil then
        assert(type(item.image)=='string' or type(item.image)=='table','node image must be a source or image options')
        local image=type(item.image)=='string' and {src=item.image} or D.copy(item.image)
        assert(type(image.src)=='string' and image.src:find('%S'),'node image requires src')
        image.src=M._resolved_assets and M._resolved_assets[image.src] or image.src
        assert(not image.src:match('^https?://'),'remote node images must be declared in composition assets')
        image.fit=image.fit or 'contain';image.position=image.position or 'left'
        assert(image.fit=='contain' or image.fit=='cover','node image fit must be contain or cover')
        assert(image.position=='left' or image.position=='top','node image position must be left or top')
        local gap=cfg.text~='' and H.size(image,'gap',8) or 0
        local iw=D.positive(image.width,'node image width',48);local ih=D.positive(image.height,'node image height',48)
        if image.position=='left' then
          image.width=math.min(iw,w-(cfg.text~='' and math.min(24,w/2)+gap or 0));image.height=math.min(ih,h)
          image.x=cfg.x;image.y=cfg.y+(h-image.height)/2
          textX=cfg.x+image.width+gap;textW=w-image.width-gap
        else
          image.width=math.min(iw,w);image.height=math.min(ih,h-(cfg.text~='' and math.min(24,h/2)+gap or 0))
          image.x=cfg.x+(w-image.width)/2;image.y=cfg.y
          textY=cfg.y+image.height+gap;textH=h-image.height-gap
        end
        assert(image.width>0 and image.height>0 and (cfg.text=='' or textW>0 and textH>0),'node is too small for its image and text gap')
        if cfg.text=='' then image.x=(nw-image.width)/2;image.y=(nh-image.height)/2 end
        local info=M._image_info(image.src);assert(type(info)=='table',info)
        cfg.image=image
      end
      cfg.text_x,cfg.text_y,cfg.text_width,cfg.text_height=textX,textY,math.max(1,textW),math.max(1,textH)
      if cfg.rich then
        local low,high,chosen=1,font,1
        while low<=high do
          local size=math.floor((low+high)/2)
          local metrics=M.text.measure_rich_text(cfg.text,{width=cfg.text_width,height=cfg.text_height,font_size=size,font_family=t.font_family})
          if metrics.fits then chosen=size;low=size+1 else high=size-1 end
        end
        cfg.font=chosen;cfg.wrap='word'
      else
        local fitted=M.text.fit_text(cfg.text,{width=cfg.text_width,height=cfg.text_height,min_font_size=1,max_font_size=font,font_family=t.font_family})
        cfg.text=fitted.text;cfg.font=fitted.font_size;cfg.wrap=fitted.wrap;cfg.line_height=fitted.line_height
      end
      contents[item.id]=cfg
    end
  end
  return contents
end
function D.phase(time,at,duration,easing)
  return H.ease(duration==0 and (time>=at and 1 or 0) or (time-at)/duration,easing)
end
local function blend(a,b,p)
  local out={};for id,v in pairs(a) do out[id]=v*(1-p) end
  for id,v in pairs(b) do out[id]=(out[id] or 0)+v*p end;return out
end
function D.sample(events,time,initial,last)
  local value=D.copy(initial)
  for i,e in ipairs(events) do
    if i>(last or #events) or time<e.at then break end
    value=blend(e.from,e.target,D.phase(time,e.at,e.duration,e.easing))
  end
  return value
end
function D.schedule(events,target,timing,initial)
  timing=timing or {};assert(type(timing)=='table','timing must be a table')
  local e={at=H.finite(timing.at,'at',0),duration=H.size(timing,'duration',.35),easing=timing.easing,target=D.copy(target),order=#events+1}
  H.ease(0,e.easing);events[#events+1]=e
  table.sort(events,function(a,b) return a.at==b.at and a.order<b.order or a.at<b.at end)
  for i,event in ipairs(events) do event.from=D.sample(events,event.at,initial,i-1) end
  return e
end
function D.make(parent,o,t,w,h)
  assert(o.animate==nil or type(o.animate)=='boolean','animate must be boolean')
  local padding=H.size(o,'padding',20)
  local width=D.positive(o.width,'width',math.max(1,w+2*padding))
  local height=D.positive(o.height,'height',math.max(1,h+2*padding))
  assert(w==0 or width>2*padding,'padding leaves no horizontal content area')
  assert(h==0 or height>2*padding,'padding leaves no vertical content area')
  local font=D.positive(o.font_size,'font_size',20)
  local stroke=H.size(o,'line_width',2);local radius=H.size(o,'radius',12)
  local labelBackground=H.label_background(o,8)
  local scale=math.min(1,w>0 and (width-2*padding)/w or 1,h>0 and (height-2*padding)/h or 1)
  local root=H.root(parent,o,width,height)
  local content=root:group{x=(width-w*scale)/2,y=(height-h*scale)/2,width=w,height=h,scale_x=scale,scale_y=scale}
  local c={root=root,parts={content=content,nodes={},by_id={},edges={},incoming={},layout={width=w,height=h,scale=scale}}}
  c._style={o=o,t=t,font=font,stroke=stroke,radius=radius,label_background=labelBackground}
  local control={selections={},initial={},time=0}
  function control.paint(time)
    control.time=time
    if control.extra then control.extra(time) end
    local selected=D.sample(control.selections,time,control.initial)
    local weights={}
    local labelBoxes={}
    for _,edge in ipairs(c.parts.edges) do
      weights[edge]=control.edge_weight and control.edge_weight(edge,time) or math.min(selected[edge.from] or 0,selected[edge.to] or 0)
      if edge.label_box then labelBoxes[#labelBoxes+1]=edge.label_box end
    end
    -- Native z-index adds across ancestors. Reorder only the edge prefix so
    -- highlights stay above shared lines without escaping this component's layer.
    local drawOrder={}
    for i,edge in ipairs(c.parts.edges) do
      drawOrder[i]={root=edge.root,order=i,weight=weights[edge]}
    end
    table.sort(drawOrder,function(a,b) return a.weight==b.weight and a.order<b.order or a.weight<b.weight end)
    for i,entry in ipairs(drawOrder) do c.parts.content.children[i]=entry.root end
    local function beginning(level)
      local a=control.reveal
      return level==0 and a.at or a.at+a.duration+a.gap+(level-1)*(a.connector+a.duration+a.gap)
    end
    for _,part in ipairs(c.parts.nodes) do
      local p=control.reveal and D.phase(time,beginning(part.level)+(part.level>0 and control.reveal.connector or 0),control.reveal.duration,control.reveal.easing) or 1
      local visible=control.visibility and control.visibility(part.id,time) or 1
      part.root:set{opacity=p*visible}
      local weight=selected[part.id] or 0
      part.surface:set{stroke=weight>0 and (o.accent or t.accent) or part.border,stroke_width=1+2*weight}
    end
    for _,edge in ipairs(c.parts.edges) do
      local p=control.reveal and D.phase(time,beginning(edge.level),control.reveal.connector,control.reveal.easing) or 1
      local visible=control.visibility and math.min(control.visibility(edge.from,time),control.visibility(edge.to,time)) or 1
      local weight=weights[edge]
      local color=H.mixColor(o.line_color or t.border,o.accent or t.accent,weight)
      edge.root:set{opacity=p>0 and visible or 0}
      edge.path:set{data=#labelBoxes>0 and M.geometry._path_rect_gaps(edge.source,labelBoxes,p) or edge.source,
        trim_end=#labelBoxes>0 and 1 or p,stroke=color,stroke_width=stroke+weight}
      for _,decoration in ipairs(edge.decorations or {}) do decoration:set{opacity=p>=1 and 1 or 0,stroke=color} end
      if edge.label_group then
        edge.label_group:set{opacity=p>=1 and 1 or 0}
        if edge.label_matches_line then edge.label:set{color=color} end
      end
    end
  end
  function control.bind(stage)
    if type(stage)=='table' and stage.root then stage=stage.root end
    assert(type(stage)=='table' and type(stage.on_frame)=='function','animation requires a sequence stage')
    assert(not control.owner or control.owner==stage,'diagram animations must share a stage')
    if not control.owner then stage:on_frame(function(ctx) control.paint(ctx.time) end);control.owner=stage end
  end
  function control.animate(self,stage,timing)
    timing=timing or {};assert(type(timing)=='table','animation timing must be a table')
    assert(timing.animate==nil or type(timing.animate)=='boolean','animate must be boolean')
    if o.animate==false or timing.animate==false then control.reveal=nil;control.paint(control.time);return self end
    local a={at=H.finite(timing.at,'at',0),duration=H.size(timing,'duration',.4),connector=H.size(timing,'connector_duration',.3),gap=H.size(timing,'level_gap',.1),easing=timing.easing}
    H.ease(0,a.easing);control.bind(stage);control.reveal=a;control.paint(-math.huge);return self
  end
  function control.highlight(self,stage,ids,timing)
    local target={};for _,id in ipairs(D.ids(ids,c.parts.by_id,'highlight')) do target[id]=1 end
    control.bind(stage);D.schedule(control.selections,target,timing,control.initial);control.paint(control.time);return self
  end
  return c,control
end
function D.card(c,id,label,x,y,w,h,level,style)
  style=style or {};local s=c._style;local o,t=s.o,s.t
  local node=c.parts.content:group{x=x,y=y,width=w,height=h}
  local border=style.border or o.border_color or t.border
  local attrs={fill=style.fill or o.fill or t.surface,stroke=border,stroke_width=1}
  local surface
  if style.diamond then
    attrs.data=('M %g 0 L %g %g L %g %g L 0 %g Z'):format(w/2,w,h/2,w/2,h,h/2);surface=node:path(attrs)
  else surface=H.rect(node,0,0,w,h,attrs.fill,s.radius,{stroke=border,stroke_width=1}) end
  local cfg=style.content;local title,image
  if cfg then
    if cfg.image then image=node:media{src=cfg.image.src,x=cfg.image.x,y=cfg.image.y,width=cfg.image.width,height=cfg.image.height,fit=cfg.image.fit} end
    title=node[cfg.rich and 'rich_text' or 'text'](node,{text=cfg.text,x=cfg.text_x,y=cfg.text_y,width=cfg.text_width,height=cfg.text_height,
      font_size=cfg.font,line_height=cfg.line_height,font_family=t.font_family,color=t.foreground,vertical_align='center',text_align='center',wrap=cfg.wrap})
  else
    label=tostring(label or id);local usable=style.diamond and w*.6 or w-24
    local measured=M.text.measure_text(label,{font_size=s.font,font_family=t.font_family,width=100000,wrap='none'})
    local font=math.min(s.font,s.font*usable/math.max(usable,measured.width))
    title=node:text{text=label,x=(w-usable)/2,y=0,width=usable,height=h,font_size=font,font_family=t.font_family,color=t.foreground,vertical_align='center',text_align='center',wrap='none'}
  end
  local part={id=id,root=node,surface=surface,label=title,level=level,border=border}
  if image then part.image=image;part.image_content=image.children[1] end
  c.parts.nodes[#c.parts.nodes+1]=part;c.parts.by_id[id]=part;return part
end
function D.edge(c,from,to,data,level,label,x,y)
  local s=c._style;local o,t=s.o,s.t
  local root=c.parts.content:group{width=c.parts.layout.width,height=c.parts.layout.height}
  local path=root:path{data=data,stroke=o.line_color or t.border,stroke_width=s.stroke,stroke_cap='round',stroke_join='round'}
  local edge={root=root,path=path,paths={path},source=data,from=from,to=to,level=level,decorations={}}
  if label~=nil and tostring(label)~='' then
    local value=tostring(label);local font=math.min(16,s.font)
    local metrics=M.text.measure_text(value,{font_size=font,font_family=t.font_family,width=100000,wrap='none'})
    local width=metrics.width+16
    local group=root:group{x=x-width/2,y=y-14,width=width,height=28}
    edge.label_box={x=x-width/2,y=y-14,width=width,height=28}
    edge.label=group:text{text=value,width=width,height=28,font_size=font,font_family=t.font_family,color=t.muted,vertical_align='center',text_align='center'}
    edge.label:set(s.label_background)
    edge.label_group=group
  end
  c.parts.edges[#c.parts.edges+1]=edge
  c.parts.incoming[to]=c.parts.incoming[to] or {};table.insert(c.parts.incoming[to],edge)
  return edge
end
function D.arrow(edge,x,y,direction,color)
  local dx=direction or 1
  edge.decorations[#edge.decorations+1]=edge.root:path{data=('M %g %g L %g %g L %g %g'):format(x-8*dx,y-5,x,y,x-8*dx,y+5),stroke=color,stroke_width=2,stroke_cap='round',stroke_join='round'}
end
return D
end
