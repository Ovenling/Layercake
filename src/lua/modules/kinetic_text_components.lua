
return function(M,H)
local R=H.R
local function num(v,k,d,lo,hi)
 v=H.finite(v,k,d);assert((not lo or v>=lo) and (not hi or v<=hi),k..' is out of range');return v
end
local function integer(v,k,d,lo,hi)v=num(v,k,d,lo,hi);assert(v%1==0,k..' must be an integer');return v end
local function boolean(v,k,d)if v==nil then return d end;assert(type(v)=='boolean',k..' must be boolean');return v end
local function color(v,k,d)if v==nil then v=d end;assert(type(v)=='string' and v~='',k..' must be a color string');return M.text._math_color(v) end
local function dense(v,k,limit)
 assert(type(v)=='table',k..' must be a dense array');local count=0
 for i in pairs(v)do assert(type(i)=='number' and i%1==0 and i>=1,k..' must be a dense array');count=count+1 end
 assert(count==#v and count<=limit,k..' is sparse or exceeds capacity');return v
end
local function options(s,t,defaultSize)
 local family=s.font_family or t.font_family;assert(type(family)=='string' and family~='','font_family must be a nonempty string')
 local style=s.font_style or 'normal';assert(style=='normal' or style=='italic' or style=='oblique','font_style is invalid')
 return{font_family=family,font_size=integer(s.font_size,'font_size',defaultSize or 42,8,256),font_weight=integer(s.font_weight,'font_weight',500,1,1000),font_stretch=integer(s.font_stretch,'font_stretch',100,50,200),font_style=style,letter_spacing=num(s.letter_spacing,'letter_spacing',0,-5,50)}
end
local commonFixed={'text','width','height','padding','font_family','font_size','font_weight','font_stretch','font_style','letter_spacing','line_height','wrap','text_align','vertical_align','caret_width'}
local function fixed(s,initial,extra)
 for _,keys in ipairs{commonFixed,extra or{}}do for _,k in ipairs(keys)do assert(s[k]==initial[k],k..' is fixed at construction')end end
end
local function normalized(value,default)
 if value==nil then value=default end;assert(type(value)=='string','text must be a string');assert(#value<=16384,'text exceeds 16384 bytes')
 return value:gsub('\r\n','\n'):gsub('\r','\n')
end
local function width(shape)
 local right=shape.width;for _,g in ipairs(shape.glyphs)do right=math.max(right,g.cursor_start,g.cursor_end)end;return right
end
local function layout(s,t,defaultText,defaultSize)
 local text=normalized(s.text,defaultText);local font=options(s,t,defaultSize)
 local w,h=num(s.width,'width',640,32,100000),num(s.height,'height',360,24,100000)
 local pad=num(s.padding,'padding',24,0,10000);local cw,ch=w-pad*2,h-pad*2
 local caretWidth=num(s.caret_width,'caret_width',math.max(2,font.font_size*.045),.5,64)
 assert(cw>caretWidth and ch>0,'padding leaves no text viewport')
 local wrap=s.wrap or 'word';assert(wrap=='word' or wrap=='grapheme' or wrap=='none','wrap must be word, grapheme or none')
 local align=s.text_align or 'left';assert(align=='left' or align=='center' or align=='right','text_align is invalid')
 local valign=s.vertical_align or 'top';assert(valign=='top' or valign=='center' or valign=='bottom','vertical_align is invalid')
 local lines,units={},{};local fontHeight=M.text.shapes('Mg',font).height
 local function addLine(list,first,last)
  local fragments={};for j=first,last do fragments[#fragments+1]=list[j].text end
  local shape=M.text.shapes(table.concat(fragments),font);fontHeight=math.max(fontHeight,shape.height)
  local line={shape=shape,units={},index=#lines+1};lines[#lines+1]=line
  assert(#shape.glyphs==math.max(0,last-first+1),'native shaping changed grapheme boundaries')
  for j,g in ipairs(shape.glyphs)do
   local unit=list[first+j-1];unit.glyph=g;unit.line=line;unit.empty=false;line.units[#line.units+1]=unit
  end;return line
 end
 local at=1
 while true do
  local newline=text:find('\n',at,true);local paragraph=text:sub(at,newline and newline-1 or #text)
  local segment=M.text.shapes(paragraph,font);local logical={}
  for _,g in ipairs(segment.glyphs)do
   local a={text=g.text,index=#units+1};units[#units+1]=a;logical[#logical+1]=a
  end
  assert(#units<=512,'text exceeds 512 graphemes')
  if #logical==0 then addLine(logical,1,0)
  elseif wrap=='none' then addLine(logical,1,#logical)
  else
   local first=1
   while first<=#logical do
    local last,space=first-1,nil;local fragments={}
    for j=first,#logical do
     fragments[#fragments+1]=logical[j].text
     if width(M.text.shapes(table.concat(fragments),font))>cw-caretWidth and j>first then break end
     last=j;if logical[j].text:match('^%s+$')then space=j end
    end
    if last<#logical and wrap=='word' and space and space>=first then last=space end
    last=math.max(first,last);addLine(logical,first,last);first=last+1
   end
  end
  if not newline then break end
  local a={text='\n',index=#units+1,empty=true,line=lines[#lines]};units[#units+1]=a
  assert(#units<=512,'text exceeds 512 graphemes');at=newline+1
 end
 assert(#lines<=64,'text exceeds 64 lines')
 local lineHeight=num(s.line_height,'line_height',fontHeight*1.15,fontHeight,10000)
 assert(ch>=fontHeight,'text viewport must fit one complete native line')
 local totalHeight=(#lines-1)*lineHeight+fontHeight
 local top=valign=='top' and 0 or valign=='center' and math.max(0,(ch-totalHeight)/2) or math.max(0,ch-totalHeight)
 local maxRight=0
 for i,line in ipairs(lines)do
  local extent=width(line.shape);line.x=align=='left' and 0 or align=='center' and math.max(0,(cw-caretWidth-extent)/2) or math.max(0,cw-caretWidth-extent)
  line.y=top+(i-1)*lineHeight;maxRight=math.max(maxRight,line.x+extent+caretWidth)
  for _,a in ipairs(line.units)do a.x=line.x+a.glyph.x;a.y=line.y end
 end
 for _,a in ipairs(units)do if a.empty then
  local following=lines[a.line.index+1];a.after_x=following.x+(following.shape.glyphs[1] and following.shape.glyphs[1].cursor_start or 0);a.after_y=following.y
 end end
 return{text=text,font=font,w=w,h=h,pad=pad,cw=cw,ch=ch,lines=lines,units=units,line_height=lineHeight,font_height=fontHeight,total_height=totalHeight,max_right=maxRight,caret_width=caretWidth}
end
local function caretAt(l,count)
 if count>0 then local a=l.units[count];if a.empty then return a.after_x,a.after_y end;return a.line.x+a.glyph.cursor_end,a.y end
 local line=l.lines[1];return line.x+(line.shape.glyphs[1] and line.shape.glyphs[1].cursor_start or 0),line.y
end
local function scroll(s,l,x,y,follow)
 local sx,sy=num(s.scroll_x,'scroll_x',0,0,1e8),num(s.scroll_y,'scroll_y',0,0,1e8)
 if follow then
  if x-sx<0 then sx=x elseif x+l.caret_width-sx>l.cw then sx=x+l.caret_width-l.cw end
  if y-sy<0 then sy=y elseif y+l.font_height-sy>l.ch then sy=y+l.font_height-l.ch end
 end
 return -sx,-sy
end
local function allocate(parent,o,l)
 local n=H.root(parent,o,l.w,l.h);local viewport=n:clip{x=l.pad,y=l.pad,width=l.cw,height=l.ch}
 local content=viewport:group{};return n,{viewport=viewport,content=content,lines={},glyphs={},by_id={}}
end
local function glyphParts(parts,l,textParent)
 for i,line in ipairs(l.lines)do
  local group=textParent:group{};parts.lines[i]={root=group,index=i,full=group:path{data=line.shape.path,opacity=0}}
 end
 for i,a in ipairs(l.units)do
  local p={root=parts.lines[a.line.index].root:path{data=a.empty and M.path() or a.glyph.path},text=a.text,index=i,line=a.line.index}
  parts.glyphs[i]=p;parts.by_id[tostring(i)]=p
 end
end
local function bindGlyphs(bind,parts)
 for i,p in ipairs(parts.lines)do bind(p.full,function(v)local a=v.full_lines[i];return{data=a.data,x=a.x,y=a.y,fill=a.color,opacity=a.opacity}end)end
 for i,p in ipairs(parts.glyphs)do bind(p.root,function(v)local a=v.glyphs[i];return{data=a.data,x=a.x,y=a.y,scale_x=a.sx or 1,scale_y=a.sy or 1,fill=a.color,opacity=a.opacity}end)end
end
local function sourceGlyphs(l,fill,count)
 local out={};for i,a in ipairs(l.units)do out[i]={data=a.empty and M.path() or a.glyph.path,x=a.x or 0,y=a.y or 0,color=fill,opacity=i<=count and 1 or 0}end;return out
end
-- A completed line uses its original native outline once. Independently
-- antialiased split-ligature pieces otherwise leave a seam at their shared edge.
local function completeLines(l,glyphs,fill,finished)
 local out={}
 for i,line in ipairs(l.lines)do
  local complete=finished(line)
  out[i]={data=line.shape.path,x=line.x,y=line.y,color=fill,opacity=complete and 1 or 0}
  if complete then for _,unit in ipairs(line.units)do glyphs[unit.index].opacity=0 end end
 end;return out
end
local function viewContext(ctx)return ctx or{time=0}end
H.named('typewriter_text',function(parent,o,t)
 local initial=R.resolve(o);local l=layout(initial,t,'Make every\ncharacter count.')
 local function view(s,ctx)
  fixed(s,initial);ctx=viewContext(ctx);local p=num(s.progress,'progress',1,0,1);local count=math.floor(p*#l.units+1e-9)
  local fill=color(s.color,'color',t.foreground);local x,y=caretAt(l,count)
  local follow=boolean(s.auto_scroll,'auto_scroll',true);local sx,sy=scroll(s,l,x,y,follow)
  local blink=boolean(s.blink,'blink',true);local period=num(s.blink_period,'blink_period',1,.05,60);local duty=num(s.blink_duty,'blink_duty',.5,0,1)
  local offset=num(s.blink_offset,'blink_offset',0,-1e8,1e8);local visible=boolean(s.show_caret,'show_caret',true)
  local glyphs=sourceGlyphs(l,fill,count)
  local full=completeLines(l,glyphs,fill,function(line)for _,a in ipairs(line.units)do if a.index>count then return false end end;return true end)
  return{glyphs=glyphs,full_lines=full,sx=sx,sy=sy,caret={x=x,y=y,color=color(s.caret_color,'caret_color',t.accent),opacity=visible and (not blink or ((ctx.time or 0)-offset)%period<period*duty) and 1 or 0}}
 end
 view(initial);local n,parts=allocate(parent,o,l);parts.text=parts.content:group{};glyphParts(parts,l,parts.text)
 parts.caret=parts.content:rectangle{width=l.caret_width,height=l.font_height}
 local c,bind=H.component(n,parts,o,view);bindGlyphs(bind,parts)
 bind(parts.content,function(v)return{x=v.sx,y=v.sy}end)
 bind(parts.caret,function(v)return{x=v.caret.x,y=v.caret.y,fill=v.caret.color,opacity=v.caret.opacity}end);return c
end)
local function seedValue(value)
 if value==nil then return 1 end
 if type(value)=='number' then return integer(value,'seed',1,0,2147483646)end
 assert(type(value)=='string' and #value>0 and #value<=256,'seed must be an integer or nonempty string of at most 256 bytes')
 local hash=1;for i=1,#value do hash=(hash*131+value:byte(i))%2147483647 end;return hash
end
local function hash(seed,index,tick)
 local v=(seed+index*104729+(tick%2147483647)*13007)%2147483647
 v=(v*48271)%2147483647;v=(v*40699+index*8191)%2147483647;return v
end
H.named('scramble_text',function(parent,o,t)
 local initial=R.resolve(o);local l=layout(initial,t,'SIGNAL / RESOLVED')
 local alphabet=normalized(initial.alphabet,'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789')
 assert(not alphabet:find('\n',1,true),'alphabet must be one line')
 local characters=M.text.shapes(alphabet,l.font).glyphs;assert(#characters>=1 and #characters<=128,'alphabet needs 1 to 128 visible graphemes')
 local substitutes={};for _,g in ipairs(characters)do
  local b=g.path:bounds();assert(b.width>0 and b.height>0,'alphabet must contain visible graphemes');substitutes[#substitutes+1]={path=g.path,bounds=b}
 end
 local revealIndex,count={},0;for i,a in ipairs(l.units)do if not a.empty and not a.text:match('^%s+$')then count=count+1;revealIndex[i]=count end end
 local function view(s,ctx)
  fixed(s,initial,{'alphabet'});ctx=viewContext(ctx);local seed=seedValue(s.seed);local rate=num(s.rate,'rate',12,0,60)
  local offset=num(s.time_offset,'time_offset',0,-1e8,1e8);local tick=math.floor(((ctx.time or 0)-offset)*rate)
  local settled=math.floor(num(s.progress,'progress',1,0,1)*count+1e-9);local fill=color(s.color,'color',t.foreground)
  local pending=color(s.scramble_color,'scramble_color',t.accent);local glyphs=sourceGlyphs(l,fill,#l.units)
  for i,a in ipairs(l.units)do if revealIndex[i] and revealIndex[i]>settled then
   local replacement=substitutes[hash(seed,i,tick)%#substitutes+1];local b=replacement.bounds
   local scale=math.min(1,math.max(1,a.glyph.width)/b.width)
   glyphs[i]={data=replacement.path,x=a.line.x+a.glyph.x+(a.glyph.width-b.width*scale)/2-b.x*scale,y=a.y+l.lines[a.line.index].shape.ascent*(1-scale),sx=scale,sy=scale,color=pending,opacity=1}
  end end
  local full=completeLines(l,glyphs,fill,function(line)for _,a in ipairs(line.units)do if revealIndex[a.index] and revealIndex[a.index]>settled then return false end end;return true end)
  local sx,sy=scroll(s,l,0,0,false);return{glyphs=glyphs,full_lines=full,sx=sx,sy=sy}
 end
 view(initial);local n,parts=allocate(parent,o,l);parts.text=parts.content:group{};glyphParts(parts,l,parts.text)
 local c,bind=H.component(n,parts,o,view);bindGlyphs(bind,parts);bind(parts.content,function(v)return{x=v.sx,y=v.sy}end);return c
end)
local function defaultRanges(l)if #l.units==0 then return{}end;return{{id='highlight',from=1,to=#l.units}}end
local function rangeRecords(value,l)
 if value==nil then value=defaultRanges(l)end;dense(value,'ranges',64);local seen={}
 for _,a in ipairs(value)do
  assert(type(a)=='table' and type(a.id)=='string' and a.id~='' and not seen[a.id],'ranges require unique nonempty string IDs');seen[a.id]=true
  integer(a.from,'range from',nil,1,#l.units);integer(a.to,'range to',nil,a.from,#l.units)
 end;return value
end
local function rounded(path,x,y,w,h,r)
 r=math.min(r,w/2,h/2);path:move_to(x+r,y):line_to(x+w-r,y):quad_to(x+w,y,x+w,y+r):line_to(x+w,y+h-r):quad_to(x+w,y+h,x+w-r,y+h):line_to(x+r,y+h):quad_to(x,y+h,x,y+h-r):line_to(x,y+r):quad_to(x,y,x+r,y):close()
end
H.named('text_highlighter',function(parent,o,t)
 local initial=R.resolve(o);local l=layout(initial,t,'Draw attention\nto what matters.')
 local declared=rangeRecords(initial.ranges,l)
 local function view(s)
  fixed(s,initial);local ranges=rangeRecords(s.ranges,l);assert(#ranges==#declared,'range count is fixed')
  local bands={};local p=num(s.progress,'progress',1,0,1)
  local height=num(s.highlight_height,'highlight_height',l.font.font_size*.72,1,l.line_height)
  local offset=num(s.highlight_offset,'highlight_offset',l.font.font_size*.08,-l.font_height,l.font_height)
  local pad=num(s.highlight_padding_x,'highlight_padding_x',3,0,64);local radius=num(s.highlight_radius,'highlight_radius',2,0,64)
  local opacity=num(s.highlight_opacity,'highlight_opacity',.55,0,1);local fill=color(s.highlight_color,'highlight_color',t.accent)
  for i,a in ipairs(ranges)do
   assert(a.id==declared[i].id,'range IDs and order are fixed')
   local total=0;for j=a.from,a.to do local unit=l.units[j];if not unit.empty then total=total+unit.glyph.width end end
   local remaining=total*num(a.progress,'range progress',p,0,1);local intervals={}
   for j=a.from,a.to do
    local unit=l.units[j]
    if not unit.empty and remaining>0 then
     local g=unit.glyph;local amount=math.min(remaining,g.width);remaining=remaining-amount
     if amount>0 then
      local start=unit.line.x+g.cursor_start;local finish=start+(g.cursor_end>=g.cursor_start and amount or -amount)
      local list=intervals[unit.line.index] or{};intervals[unit.line.index]=list
      list[#list+1]={math.min(start,finish),math.max(start,finish)}
     end
    end
   end
   local path=M.path()
   for lineIndex=1,#l.lines do local list=intervals[lineIndex] or{}
    table.sort(list,function(a,b)return a[1]<b[1]end);local merged={}
    for _,interval in ipairs(list)do local last=merged[#merged];if last and interval[1]<=last[2]+.01 then last[2]=math.max(last[2],interval[2])else merged[#merged+1]={interval[1],interval[2]}end end
    for _,interval in ipairs(merged)do local line=l.lines[lineIndex];rounded(path,interval[1]-pad,line.y+line.shape.ascent-height+offset,interval[2]-interval[1]+pad*2,height,radius)end
   end
   bands[i]={data=path,color=color(a.color,'range color',fill),opacity=num(a.opacity,'range opacity',opacity,0,1)}
  end
  local fill=color(s.color,'color',t.foreground);local glyphs=sourceGlyphs(l,fill,#l.units)
  local full=completeLines(l,glyphs,fill,function()return true end)
  local sx,sy=scroll(s,l,0,0,false);return{glyphs=glyphs,full_lines=full,bands=bands,sx=sx,sy=sy}
 end
 view(initial);local n,parts=allocate(parent,o,l);parts.bands=parts.content:group{};parts.text=parts.content:group{};glyphParts(parts,l,parts.text)
 parts.ranges={};parts.by_id={}
 for i,a in ipairs(declared)do local p={band=parts.bands:path{}};parts.ranges[i]=p;parts.by_id[a.id]=p end
 local c,bind=H.component(n,parts,o,view);bindGlyphs(bind,parts);bind(parts.content,function(v)return{x=v.sx,y=v.sy}end)
 for i,p in ipairs(parts.ranges)do bind(p.band,function(v)local a=v.bands[i];return{data=a.data,fill=a.color,opacity=a.opacity}end)end;return c
end)
local defaultLines={{id='shape',text='SHAPE / MOTION'},{id='native',text='NATIVE / VECTOR'},{id='time',text='PURE / TIME'}}
local function cylinderLines(s)
 local lines=s.lines;if lines==nil then lines=defaultLines end;dense(lines,'lines',12);assert(#lines>0,'cylinder needs at least one line');local seen={}
 for _,a in ipairs(lines)do
  assert(type(a)=='table' and type(a.id)=='string' and a.id~='' and not seen[a.id],'lines require unique nonempty string IDs');seen[a.id]=true
  assert(type(a.text)=='string' and #a.text<=2048 and not a.text:find('[\r\n]'),'cylinder lines must be single-line strings of at most 2048 bytes')
 end;return lines
end
H.named('text_cylinder',function(parent,o,t)
 local initial=R.resolve(o);local declared=cylinderLines(initial);local w,h=num(initial.width,'width',640,64,100000),num(initial.height,'height',360,64,100000)
 local pad=num(initial.padding,'padding',24,0,10000);local cw,ch=w-pad*2,h-pad*2;assert(cw>0 and ch>0,'padding leaves no cylinder viewport')
 local radius=num(initial.radius,'radius',cw*.36,1,cw*.45)
 local distance=num(initial.perspective,'perspective',radius*5,radius*3,1e8)
 local copies=integer(initial.repeat_count,'repeat_count',3,1,8);local gap=num(initial.gap,'gap',24,0,10000)
 local lineGap=num(initial.line_gap,'line_gap',12,0,10000)
 local font=options(initial,t,56);local minFont=integer(initial.min_font_size,'min_font_size',12,8,font.font_size)
 local maxScale=distance/(distance-radius);local slot=2*math.pi*radius/copies-gap
 assert(slot>0,'cylinder gap consumes the angular text slots')
 local shapes,chosen
 for size=font.font_size,minFont,-1 do
  local candidate={};font.font_size=size;local maxHeight=0;local fits=true;local glyphCount=0
  for i,a in ipairs(declared)do
   local shape=M.text.shapes(a.text,font);candidate[i]=shape;maxHeight=math.max(maxHeight,shape.height);glyphCount=glyphCount+#shape.glyphs
   local b=shape.ink_bounds
   maxHeight=math.max(maxHeight,2*math.abs(b.y-shape.height/2),2*math.abs(b.y+b.height-shape.height/2))
   if math.max(width(shape),b.x+b.width)-math.min(0,b.x)>slot then fits=false end
   for _,g in ipairs(shape.glyphs)do
    local ink=g.path:bounds();local edge=math.max(math.abs(ink.x-g.width/2),math.abs(ink.x+ink.width-g.width/2))
    local d2=distance*distance-radius*radius
    local maximum=distance*(edge*radius+math.sqrt(radius*radius*d2+edge*edge*distance*distance))/d2
    if maximum>cw/2-2 then fits=false end
   end
  end
  assert(glyphCount*copies<=1536,'cylinder exceeds 1536 retained glyphs')
  if (#declared*maxHeight+(#declared-1)*lineGap)*maxScale<=ch-4 and fits then shapes=candidate;chosen={height=maxHeight,size=size};break end
 end
 assert(shapes,'cylinder text does not fit at min_font_size; increase dimensions/radius or reduce text/repeats')
 local rowHeight=chosen.height;local worldHeight=#declared*rowHeight+(#declared-1)*lineGap
 local function view(s)
  fixed(s,initial,{'radius','perspective','repeat_count','gap','line_gap','min_font_size'})
  local lines=cylinderLines(s);assert(#lines==#declared,'cylinder line count is fixed')
  local rotation=num(s.rotation,'rotation',0,-1e12,1e12);local dim=num(s.depth_opacity,'depth_opacity',.3,0,1);local fill=color(s.color,'color',t.foreground)
  local out={glyphs={}}
  for i,a in ipairs(lines)do
   assert(a.id==declared[i].id and a.text==declared[i].text,'cylinder line IDs, order and text are fixed')
   local phase=num(a.phase,'line phase',0,-1e12,1e12);local shape=shapes[i];local center=(i-1)*(rowHeight+lineGap)-worldHeight/2+rowHeight/2
   local tint=color(a.color,'line color',s.color and fill or ({t.accent,t.info,t.success})[(i-1)%3+1])
   local cursorLeft,cursorRight=0,0
   for _,g in ipairs(shape.glyphs)do cursorLeft=math.min(cursorLeft,g.cursor_start,g.cursor_end);cursorRight=math.max(cursorRight,g.cursor_start,g.cursor_end)end
   local cursorCenter=(cursorLeft+cursorRight)/2
   for copy=1,copies do for j,g in ipairs(shape.glyphs)do
    local angle=math.rad((rotation+phase)%360)+(copy-1)*2*math.pi/copies+(g.x+g.width/2-cursorCenter)/radius
    local cosine=math.cos(angle);local depth=radius*cosine;local scale=distance/(distance-depth);local sx=math.max(0,cosine)*scale
    local x=w/2+radius*math.sin(angle)*scale-g.width/2*sx
    local y=h/2+(center-shape.height/2)*scale
    out.glyphs[#out.glyphs+1]={data=g.path,x=x,y=y,sx=sx,sy=scale,color=tint,opacity=cosine<=1e-6 and 0 or dim+(1-dim)*cosine,z=depth}
   end end
  end;return out
 end
 view(initial)
 local n=H.root(parent,o,w,h);local viewport=n:clip{x=pad,y=pad,width=cw,height=ch};local content=viewport:group{x=-pad,y=-pad}
 local parts={viewport=viewport,content=content,lines={},lines_by_id={},glyphs={},by_id={},font_size=chosen.size}
 for i,a in ipairs(declared)do
  local p={copies={},glyphs={}};parts.lines[i]=p;parts.lines_by_id[a.id]=p
  for copy=1,copies do p.copies[copy]={glyphs={}};for j,g in ipairs(shapes[i].glyphs)do
   local v={root=content:path{data=g.path},text=g.text,line=i,copy=copy,index=j}
   parts.glyphs[#parts.glyphs+1]=v;p.glyphs[#p.glyphs+1]=v;p.copies[copy].glyphs[j]=v;parts.by_id[a.id..':'..copy..':'..j]=v
  end end
 end
 local c,bind=H.component(n,parts,o,view)
 for i,p in ipairs(parts.glyphs)do bind(p.root,function(v)local a=v.glyphs[i];return{data=a.data,x=a.x,y=a.y,scale_x=a.sx,scale_y=a.sy,fill=a.color,opacity=a.opacity,z_index=a.z}end)end
 return c
end)
end
