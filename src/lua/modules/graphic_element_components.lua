
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local function base(s,t)
 return {font=U.integer(s.font_size,'font_size',18,8,128),family=U.string(s.font_family,'font_family',t.font_family),
  weight=U.integer(s.font_weight,'font_weight',500,1,1000),ink=U.color(s.color,t.foreground),muted=U.color(s.muted_color,t.muted),
  accent=U.color(s.accent,t.accent),surface=U.color(s.surface_color,t.surface),border=U.color(s.border_color,t.border),
  progress=U.number(s.progress,'progress',1,0,1),title=U.string(s.title,'title')}
end
local function text(v,value,x,y,w,h,t,scale,color,align,weight,lines,exact)
 return U.text(value,x,y,w,h,t,{font_size=math.max(1,math.min(512,math.floor(v.font*(scale or 1)+.5))),font_family=v.family,
  font_weight=weight or v.weight,color=color or v.ink,align=align,lines=lines or 1,truncate=not exact})
end
local function callback(value,key)assert(value==nil or type(value)=='function',key..' must be a callback')end
local function choice(value,key,default,allowed)
 value=U.string(value,key,default);assert(allowed[value],'invalid '..key);return value
end
local function bindText(p,bind,keys)for _,key in ipairs(keys)do bind(p[key],function(v)return v[key]end)end end
local function burstPath(w,h,spikes,ratio)
 local radius=math.min(w,h)*.43;local points={}
 for i=0,spikes*2-1 do local a=-math.pi/2+i*math.pi/spikes;local r=i%2==0 and radius or radius*ratio
  points[#points+1]={w/2+math.cos(a)*r,h/2+math.sin(a)*r}
 end;return U.path(points,true)
end
H.named('burst_callout',function(parent,o,t)
 return U.build(parent,o,t,420,360,180,180,function(s,ctx,w,h)
  local v=base(s,t);local spikes=U.integer(s.spikes,'spikes',12,6,32);local ratio=U.number(s.inner_ratio,'inner_ratio',.76,.35,.95)
  v.rotation=U.number(s.rotation,'rotation',0,-1000000,1000000);v.fill=U.color(s.fill,t.accent);v.ink=U.color(s.color,t.background)
  v.stroke=U.number(s.stroke_width,'stroke_width',0,0,12);local r=math.min(w,h)*.43*ratio;local x=w/2-r*.62
  v.title=text(v,U.string(s.title,'title','FRESH IDEAS'),x,h/2-r*.63,r*1.24,r*.24,t,.85,nil,'center',650)
  v.value=text(v,U.string(s.value,'value','NEW'),x,h/2-r*.25,r*1.24,r*.57,t,3.0,nil,'center',800,1,true)
  v.subtitle=text(v,U.string(s.subtitle,'subtitle','made to move'),x,h/2+r*.42,r*1.24,r*.22,t,.75,nil,'center')
  return v
 end,function(n,w,h,initial)
  local p={burst=n:group{width=w,height=h,anchor_x=w/2,anchor_y=h/2}}
  p.face=p.burst:path{data=burstPath(w,h,initial.spikes or 12,initial.inner_ratio or .76),fill=t.accent,stroke_join='round'}
  p.title=U.label(p.burst,t);p.value=U.label(p.burst,t);p.subtitle=U.label(p.burst,t);return p
 end,function(p,bind)
  bind(p.burst,function(v)return{rotation=v.rotation,opacity=v.progress,scale=.5+.5*v.progress}end)
  bind(p.face,function(v)return{fill=v.fill,stroke=v.border,stroke_width=v.stroke}end);bindText(p,bind,{'title','value','subtitle'})
 end,{'spikes','inner_ratio'})
end)

local sides={top=true,right=true,bottom=true,left=true}
local function balloonGeometry(s,w,h)
 local side=choice(s.tail_side,'tail_side','bottom',sides)
 local length=math.min(w,h)*U.number(s.tail_length,'tail_length',.16,.06,.25)
 local x,y,bw,bh=w*.06,h*.08,w*.88,h*.84
 if side=='top' then y=y+length;bh=bh-length elseif side=='bottom' then bh=bh-length
 elseif side=='left' then x=x+length;bw=bw-length else bw=bw-length end
 local r=math.min(bw,bh)*U.number(s.radius,'radius',.12,0,.25)
 local tail=math.min(bw,bh)*U.number(s.tail_width,'tail_width',.18,.06,.35)
 local pad=math.min(bw,bh)*.13
 return{x=x,y=y,w=bw,h=bh,r=r,tail=tail,length=length,side=side,pad=pad}
end
local function balloonPath(g,position)
 local x,y,w,h,r,tw,tl=g.x,g.y,g.w,g.h,g.r,g.tail,g.length
 local edge=(g.side=='top' or g.side=='bottom') and w or h
 local center=r+tw/2+position*(edge-2*r-tw)
 local out={('M %.10g %.10g'):format(x+r,y)}
 local function line(a,b)out[#out+1]=('L %.10g %.10g'):format(a,b)end
 local function curve(a,b,c,d)out[#out+1]=('Q %.10g %.10g %.10g %.10g'):format(a,b,c,d)end
 if g.side=='top' then line(x+center-tw/2,y);line(x+center,y-tl);line(x+center+tw/2,y)end
 line(x+w-r,y);curve(x+w,y,x+w,y+r)
 if g.side=='right' then line(x+w,y+center-tw/2);line(x+w+tl,y+center);line(x+w,y+center+tw/2)end
 line(x+w,y+h-r);curve(x+w,y+h,x+w-r,y+h)
 if g.side=='bottom' then line(x+center+tw/2,y+h);line(x+center,y+h+tl);line(x+center-tw/2,y+h)end
 line(x+r,y+h);curve(x,y+h,x,y+h-r)
 if g.side=='left' then line(x,y+center+tw/2);line(x-tl,y+center);line(x,y+center-tw/2)end
 line(x,y+r);curve(x,y,x+r,y);out[#out+1]='Z';return table.concat(out,' ')
end
H.named('speech_balloon',function(parent,o,t)
 return U.build(parent,o,t,600,300,240,180,function(s,ctx,w,h,initial)
  local v=base(s,t);local g=balloonGeometry(s,w,h);callback(s.content,'content')
  v.shape=balloonPath(g,U.number(s.tail_position,'tail_position',.72,0,1));v.fill=U.color(s.fill,t.surface)
  v.stroke=U.number(s.stroke_width,'stroke_width',1.5,0,12)
  local value=U.string(s.text,'text','A thought worth sharing.');local auto=U.boolean(s.auto_font_size,'auto_font_size',false)
  local bw,bh=g.w-2*g.pad,g.h-2*g.pad
  v.text=text(v,value,g.x+g.pad,g.y+g.pad,bw,bh,t,1.6,nil,'center',600,3);v.text.line_height=0
  if auto then
   local fitted,metrics=M.text.fit_text(value,{width=bw,height=bh,font_family=v.family,font_weight=600,min_font_size=8,max_font_size=4096,wrap='word',max_lines=128})
   assert(metrics.fits,'balloon text cannot fit at a readable size')
   v.text.text=fitted.text;v.text.font_size=fitted.font_size;v.text.line_height=fitted.line_height;v.text.wrap='none'
  end
  v.text.opacity=s.content and 0 or 1
  v.slot={x=g.x+g.pad,y=g.y+g.pad,width=bw,height=bh}
  local original=balloonGeometry(initial,w,h);local iw,ih=original.w-2*original.pad,original.h-2*original.pad
  local scale=math.min(bw/iw,bh/ih);v.slot_content={x=(bw-iw*scale)/2,y=(bh-ih*scale)/2,scale=scale}
  return v
 end,function(n,w,h,initial)
  local g=balloonGeometry(initial,w,h);local p={balloon=n:group{width=w,height=h,anchor_x=w/2,anchor_y=h/2}}
  p.face=p.balloon:path{fill=t.surface,stroke=t.border,stroke_join='round'}
  p.slot=U.slot(p.balloon,g.x+g.pad,g.y+g.pad,g.w-2*g.pad,g.h-2*g.pad,initial.content)
  p.text=U.label(p.balloon,t);return p
 end,function(p,bind)
  bind(p.balloon,function(v)return{opacity=v.progress,scale=.94+.06*v.progress}end)
  bind(p.face,function(v)return{data=v.shape,fill=v.fill,stroke=v.border,stroke_width=v.stroke}end)
  bind(p.text,function(v)return v.text end)
  bind(p.slot.root,function(v)return v.slot end);bind(p.slot.content,function(v)return v.slot_content end)
 end,{'tail_length','tail_width','radius','content'})
end)

local function isoDimensions(s,w,h)
 local rows=U.integer(s.rows,'rows',3,1,4);local columns=U.integer(s.columns,'columns',3,1,4)
 local unit=math.min(w*.84/(rows+columns),h*.65/(.5*(rows+columns)+2.5))
 return rows,columns,unit,w/2+(rows-columns)*unit/2,h*.23+3*unit
end
local function blockRecords(s,rows,columns,t)
 local defaults={};for row=1,rows do for column=1,columns do
  defaults[#defaults+1]={id=('r%dc%d'):format(row,column),row=row,column=column,height=.20+((row*3+column)%7)*.10,
   label=tostring((row-1)*columns+column),color=({t.accent,t.info,t.warning})[(row+column)%3+1]}
 end end
 local blocks=U.records(s.blocks,'blocks',defaults,1,16);local occupied={}
 for _,a in ipairs(blocks)do
  local row=U.integer(a.row,'block row',nil,1,rows);local col=U.integer(a.column,'block column',nil,1,columns);local key=row..':'..col
  assert(not occupied[key],'blocks must occupy unique grid cells');occupied[key]=true
 end;return blocks
end
local function shade(color,factor)
 -- U.color normalizes native colors to #AARRGGBB; preserve authored alpha.
 local rgb={};for i=4,8,2 do rgb[#rgb+1]=math.floor(tonumber(color:sub(i,i+1),16)*factor+.5)end
 return ('#%s%02x%02x%02x'):format(color:sub(2,3),table.unpack(rgb))
end
H.named('isometric_blocks',function(parent,o,t)
 local c=U.build(parent,o,t,640,380,320,260,function(s,ctx,w,h,initial)
  local v=base(s,t);local rows,columns,unit,ox,oy=isoDimensions(s,w,h);local blocks=blockRecords(s,rows,columns,t)
  local old=blockRecords(initial,rows,columns,t);U.same_records(blocks,old,'blocks');local selected=U.string(s.selected,'selected','');local found=selected==''
  v.blocks={}
  for i,a in ipairs(blocks)do
   assert(a.row==old[i].row and a.column==old[i].column,'block grid positions are fixed')
   local height=U.number(a.height,'block height',.5,0,1);local cx=ox+(a.column-a.row)*unit;local by=oy+(a.row+a.column-2)*unit*.5
   local cy=by-height*unit*2.5*v.progress;local fill=U.color(a.color,s.accent or t.accent);found=found or selected==a.id
   v.blocks[a.id]={top=U.path({{cx,cy-unit*.5},{cx+unit,cy},{cx,cy+unit*.5},{cx-unit,cy}},true),
    left=U.path({{cx-unit,cy},{cx,cy+unit*.5},{cx,by+unit*.5},{cx-unit,by}},true),
    right=U.path({{cx,cy+unit*.5},{cx+unit,cy},{cx+unit,by},{cx,by+unit*.5}},true),
    fill=fill,left_color=shade(fill,.65),right_color=shade(fill,.82),selected=selected==a.id,
    label=text(v,U.string(a.label,'block label',a.id),cx-unit*.5,cy-unit*.225,unit,unit*.45,t,.7,U.color(a.text_color,t.background),'center',650)}
  end
  assert(found,'selected must be a declared block ID or empty')
  v.title=text(v,U.string(s.title,'title','Build something dimensional'),w*.06,h*.045,w*.88,h*.10,t,1.3,nil,nil,700)
  v.caption=text(v,U.string(s.caption,'caption',('%d × %d / ISOMETRIC STUDY'):format(columns,rows)),w*.06,h*.91,w*.88,h*.055,t,.7,v.muted,'center')
  return v
 end,function(n,w,h,initial)
  local rows,columns,unit,ox,oy=isoDimensions(initial,w,h);local blocks=blockRecords(initial,rows,columns,t)
  local p={floor=n:path{data=U.path({{ox,oy-unit*.5},{ox+columns*unit,oy+(columns-1)*unit*.5},
   {ox+(columns-rows)*unit,oy+(rows+columns-1)*unit*.5},{ox-rows*unit,oy+(rows-1)*unit*.5}},true),fill=t.surface},
   title=U.label(n,t),blocks={},order={}}
  local ordered={};for _,a in ipairs(blocks)do ordered[#ordered+1]=a end
  table.sort(ordered,function(a,b)local da,db=a.row+a.column,b.row+b.column;if da==db then return a.column<b.column end;return da<db end)
  for _,a in ipairs(ordered)do
   p.order[#p.order+1]=a.id;local g=n:group{width=w,height=h}
   p.blocks[a.id]={root=g,left=g:path{fill=t.accent},right=g:path{fill=t.accent},top=g:path{fill=t.accent,stroke_join='round'},label=U.label(g,t)}
  end
  p.caption=U.label(n,t);return p
 end,function(p,bind)
  bind(p.floor,function(v)return{fill=v.surface}end);bindText(p,bind,{'title','caption'})
  for id,a in pairs(p.blocks)do
   bind(a.left,function(v)return{data=v.blocks[id].left,fill=v.blocks[id].left_color}end)
   bind(a.right,function(v)return{data=v.blocks[id].right,fill=v.blocks[id].right_color}end)
   bind(a.top,function(v)return{data=v.blocks[id].top,fill=v.blocks[id].fill,stroke=v.accent,stroke_width=v.blocks[id].selected and 2 or 0}end)
   bind(a.label,function(v)return v.blocks[id].label end)
  end
 end,{'rows','columns'})
 c.layout.draw_order=c.parts.order;return c
end)
end
