
return function(M,D,H)
local named=H.named
named('database_schema',function(parent,o,t)
  local tables,by=D.records(o.tables,'schema tables')
  local tw=D.positive(o.table_width,'table_width',260)
  local rowHeight=D.positive(o.field_height,'field_height',34)
  local header=D.positive(o.header_height,'header_height',48)
  assert(tw>=180 and rowHeight>=24 and header>=32,'schema dimensions are too small')
  local gap=D.positive(o.gap,'gap',150);local rowGap=D.positive(o.row_gap,'row_gap',110)
  local columns=o.columns or math.max(1,math.ceil(math.sqrt(#tables)))
  assert(type(columns)=='number' and columns%1==0 and columns>=1 and columns<=512,'columns must be a positive integer <= 512')
  local fields,fieldBy,heights={},{},{}
  for _,record in ipairs(tables) do
    local list={}
    for _,field in ipairs(D.array(record.fields,'table fields')) do
      assert(type(field)=='table','field must be a record')
      local v=D.copy(field);v.id=v.id or v.name;list[#list+1]=v
      assert(v.key==nil or v.key=='primary' or v.key=='foreign' or v.key=='unique','field key must be primary, foreign or unique')
    end
    fields[record.id],fieldBy[record.id]=D.records(list,'table fields');heights[record.id]=header+#list*rowHeight
  end
  local relationships,seen={},{ }
  for i,link in ipairs(D.array(o.relationships,'schema relationships')) do
    assert(type(link)=='table' and by[link.from] and by[link.to],'relationship refers to an unknown table')
    assert(fieldBy[link.from][link.from_field] and fieldBy[link.to][link.to_field],'relationship refers to an unknown field')
    local kind=link.kind or 'one_to_many'
    assert(kind=='one_to_one' or kind=='one_to_many' or kind=='many_to_one' or kind=='many_to_many','unknown relationship cardinality')
    local key=link.from..'\0'..link.from_field..'\0'..link.to..'\0'..link.to_field
    assert(not seen[key],'duplicate schema relationship');seen[key]=true
    relationships[i]={from=link.from,to=link.to,from_field=link.from_field,to_field=link.to_field,kind=kind}
  end
  local rows,rowHeights,positions={}, {},{}
  for i,record in ipairs(tables) do
    local row=math.floor((i-1)/columns)+1;rows[row]=rows[row] or {};table.insert(rows[row],record.id)
    rowHeights[row]=math.max(rowHeights[row] or 0,heights[record.id])
  end
  local y,maxCols=0,0
  for row,ids in ipairs(rows) do
    maxCols=math.max(maxCols,#ids)
    for col,id in ipairs(ids) do positions[id]={x=(col-1)*(tw+gap),y=y,level=0} end
    y=y+rowHeights[row]+rowGap
  end
  local w=maxCols>0 and maxCols*(tw+gap)-gap or 0;local h=#rows>0 and y-rowGap or 0
  local function fieldY(id,field)
    for i,v in ipairs(fields[id]) do if v.id==field then return positions[id].y+header+(i-.5)*rowHeight end end
  end
  local routes={}
  for i,link in ipairs(relationships) do
    local a,b=positions[link.from],positions[link.to]
    local x1,x2,d1,d2,rail
    if a.x==b.x then x1,x2=a.x+tw,b.x+tw;d1,d2=1,-1;rail=x1+gap*(.35+.12*((i-1)%3))
    elseif b.x>a.x then x1,x2=a.x+tw,b.x;d1,d2=1,1;rail=(x1+x2)/2
    else x1,x2=a.x,b.x+tw;d1,d2=-1,-1;rail=(x1+x2)/2 end
    routes[i]={x1=x1,x2=x2,d1=d1,d2=d2,rail=rail}
    w=math.max(w,rail+12)
  end
  local c,control=D.make(parent,o,t,w,h)
  local function cardinal(edge,x,y,kind,direction)
    local data
    if kind=='many' then data=('M %g %g L %g %g L %g %g M %g %g L %g %g'):format(x,y-7,x+12*direction,y,x,y+7,x+12*direction,y,x,y)
    else data=('M %g %g L %g %g'):format(x+9*direction,y-7,x+9*direction,y+7) end
    edge.decorations[#edge.decorations+1]=edge.root:path{data=data,stroke=o.line_color or t.muted,stroke_width=2,stroke_cap='round',stroke_join='round'}
  end
  for i,link in ipairs(relationships) do
    local y1,y2=fieldY(link.from,link.from_field),fieldY(link.to,link.to_field)
    local route=routes[i];local x1,x2,d1,d2,rail=route.x1,route.x2,route.d1,route.d2,route.rail
    local edge=D.edge(c,link.from,link.to,('M %g %g L %g %g L %g %g L %g %g'):format(x1,y1,rail,y1,rail,y2,x2,y2),1)
    edge.kind=link.kind;edge.from_field=link.from_field;edge.to_field=link.to_field
    local first=link.kind=='many_to_one' or link.kind=='many_to_many'
    local second=link.kind=='one_to_many' or link.kind=='many_to_many'
    cardinal(edge,x1,y1,first and 'many' or 'one',d1);cardinal(edge,x2,y2,second and 'many' or 'one',-d2)
  end
  for _,record in ipairs(tables) do
    local p=positions[record.id];local part=D.card(c,record.id,record.name or record.label,p.x,p.y,tw,heights[record.id],0)
    part.label:set{x=14,y=0,width=tw-28,height=header,text_align='left',font_weight=700}
    H.rect(part.root,0,header-1,tw,1,o.border_color or t.border,0)
    part.fields={};part.fields_list={}
    for i,field in ipairs(fields[record.id]) do
      local fy=header+(i-1)*rowHeight;local key=field.key=='primary' and 'PK' or field.key=='foreign' and 'FK' or field.key=='unique' and 'UQ' or ''
      local marker=part.root:text{x=12,y=fy,width=30,height=rowHeight,text=key,font_size=12,font_weight=700,color=key=='PK' and t.accent or t.info,vertical_align='center'}
      local label=part.root:text{x=48,y=fy,width=tw-130,height=rowHeight,text=field.name or field.id,font_size=16,font_family=t.mono_family,color=t.foreground,vertical_align='center',wrap='none'}
      local kind=part.root:text{x=tw-78,y=fy,width=66,height=rowHeight,text=tostring(field.type or ''),font_size=14,font_family=t.mono_family,color=t.muted,vertical_align='center',text_align='right',wrap='none'}
      local handle={key=marker,label=label,type=kind};part.fields[field.id]=handle;part.fields_list[i]=handle
    end
  end
  function c:animate(stage,timing) return control.animate(self,stage,timing) end
  function c:highlight(stage,ids,timing) return control.highlight(self,stage,ids,timing) end
  control.paint(0);return c
end)
end
