
return function(M,D,H)
local named=H.named
named('fishbone',function(parent,o,t)
  assert(o.effect==nil or type(o.effect)=='string','fishbone effect must be text')
  local categories=D.records(o.categories,'fishbone categories')
  local all={{id='effect',label=o.effect or 'Effect'}};local counts={};local maxCauses=0
  for _,category in ipairs(categories) do
    all[#all+1]={id=category.id,label=category.label or category.name}
    counts[category.id]=D.records(category.causes,'category causes');maxCauses=math.max(maxCauses,#counts[category.id])
    for _,cause in ipairs(counts[category.id]) do all[#all+1]={id=cause.id,label=cause.label or cause.name} end
  end
  local items,by=D.records(all,'fishbone nodes');assert(not by.spine,'spine is a reserved fishbone ID')
  local cw=D.positive(o.cause_width,'cause_width',160);local ch=D.positive(o.cause_height,'cause_height',32)
  local categoryWidth=D.positive(o.category_width,'category_width',180)
  local columnGap=D.positive(o.column_gap,'column_gap',360)
  assert(cw>=100 and ch>=28 and categoryWidth>=120,'fishbone labels are too small')
  local columns=math.max(1,math.ceil(#categories/2));local spineWidth=math.max(560,columns*columnGap)
  local branchHeight=math.max(160,60+maxCauses*(ch+22));local spineY=branchHeight+50
  local positions={effect={x=spineWidth+38,y=spineY-45,w=220,h=90,level=0}}
  local bones={}
  for i,category in ipairs(categories) do
    local sign=i%2==1 and -1 or 1;local column=math.floor((i-1)/2)
    local junction=40+(column+.6)*(spineWidth-100)/columns
    local centerX=junction-120;local centerY=spineY+sign*branchHeight
    positions[category.id]={x=centerX-categoryWidth/2,y=centerY-22,w=categoryWidth,h=44,level=2}
    local endY=centerY-sign*22
    bones[category.id]={x1=junction,y1=spineY,x2=centerX,y2=endY,causes={}}
    for j,cause in ipairs(counts[category.id]) do
      local p=j/(#counts[category.id]+1)
      local x=junction+(centerX-junction)*p;local y=spineY+(endY-spineY)*p
      positions[cause.id]={x=x-cw-18,y=y-ch/2,w=cw,h=ch,level=3}
      bones[category.id].causes[cause.id]={x=x,y=y}
    end
  end
  local left,top,right,bottom=0,0,spineWidth+258,spineY+branchHeight+50
  for _,p in pairs(positions) do left=math.min(left,p.x);top=math.min(top,p.y);right=math.max(right,p.x+p.w);bottom=math.max(bottom,p.y+p.h) end
  for _,p in pairs(positions) do p.x=p.x-left;p.y=p.y-top end
  local c,control=D.make(parent,o,t,right-left,bottom-top)
  local spine=D.edge(c,'effect','spine',('M %g %g L %g %g'):format(spineWidth+38-left,spineY-top,10-left,spineY-top),1)
  c.parts.spine=spine.path
  for _,category in ipairs(categories) do
    local bone=bones[category.id]
    D.edge(c,'spine',category.id,('M %g %g L %g %g'):format(bone.x1-left,bone.y1-top,bone.x2-left,bone.y2-top),2)
    for _,cause in ipairs(counts[category.id]) do
      local point=bone.causes[cause.id];local p=positions[cause.id]
      D.edge(c,category.id,cause.id,('M %g %g L %g %g'):format(point.x-left,point.y-top,p.x+p.w,p.y+p.h/2),3)
    end
  end
  for _,item in ipairs(items) do
    local p=positions[item.id]
    D.card(c,item.id,item.label,p.x,p.y,p.w,p.h,p.level,{fill=item.id=='effect' and (o.effect_fill or t.surface_alt) or nil})
  end
  function c:animate(stage,timing) return control.animate(self,stage,timing) end
  function c:highlight(stage,ids,timing) return control.highlight(self,stage,ids,timing) end
  control.paint(0);return c
end)
end
