
return function(M,H)
local R=H.R
local named,finite,size,rect,label,root,component=H.named,H.finite,H.size,H.rect,H.label,H.root,H.component
local function dense(a,k,limit)
  assert(type(a)=='table',k..' must be a dense array')
  local n=0;for i in pairs(a) do assert(type(i)=='number' and i%1==0 and i>=1,k..' must be a dense array');n=n+1 end
  assert(n==#a and n<=(limit or 128),k..' is sparse or exceeds capacity');return a
end
local function records(a,k,limit)
  local seen={};for _,v in ipairs(dense(a,k,limit)) do
    assert(type(v)=='table' and type(v.id)=='string' and v.id:find('%S') and not seen[v.id],k..' require unique nonempty string IDs');seen[v.id]=true
  end;return a
end
local function exact(a,b,k)
  assert(#a==#b,k..' count is fixed');for i,v in ipairs(a) do assert(v.id==b[i].id,k..' IDs and order are fixed') end
end
local function str(v,k,d) if v==nil then return d or '' end;assert(type(v)=='string',k..' must be a string');return v end
local function positive(v,k,d) v=finite(v,k,d);assert(v>0,k..' must be positive');return v end
local function nonnegative(v,k,d) v=finite(v,k,d);assert(v>=0,k..' must be nonnegative');return v end
local function integer(v,k,d,lo,hi) v=finite(v,k,d);assert(v%1==0 and v>=lo and v<=hi,k..' is out of range');return v end
local function fixed(s,o,keys)
  for _,k in ipairs(keys) do assert(s[k]==o[k],k..' is fixed at construction') end
end
local function ink(v,default) v=str(v,'color',default);return M.text._math_color(v) end
local function clock(s,ctx) return finite(s.time,'time',ctx.time or 0)-finite(s.time_offset,'time_offset',0) end
local function metrics(value,width,font,family,weight,lineHeight,wrap)
  return M.text.measure_text(value,{width=math.max(1,width),font_size=font,font_family=family,font_weight=weight,line_height=lineHeight,wrap=wrap or 'word'})
end
local function textStyle(s,t,fontDefault)
  return integer(s.font_size,'font_size',fontDefault,1,4096),str(s.font_family,'font_family',t.font_family),integer(s.font_weight,'font_weight',500,1,1000)
end
local function textNode(parent,t,px,weight)
  return label(parent,'',0,0,1,1,t,px,t.foreground,{vertical_align='top',font_weight=weight})
end
-- Cache only numeric ink bounds: retained Text nodes remain editable.
local tickerInk,tickerInkCount={},0
local function visibleInk(value,font,family,weight)
  local key=family..'\0'..font..'\0'..weight..'\0'..value
  if not tickerInk[key] then
    if tickerInkCount>=256 then tickerInk={};tickerInkCount=0 end
    local shape=M.text.shapes(value,{font_size=font,font_family=family,font_weight=weight})
    tickerInk[key]={y=shape.ink_bounds.y,height=shape.ink_bounds.height,line_height=shape.height}
    tickerInkCount=tickerInkCount+1
  end
  return tickerInk[key]
end
local defaultsTicker={{id='news',text='Your headline here',icon='sparkles'}}
named('ticker_strip',function(parent,o,t)
  local init=R.resolve(o);init.items=init.items or defaultsTicker
  local items=records(init.items,'ticker items',64);assert(#items>0,'ticker needs at least one item')
  local w,h=positive(init.width,'width',640),positive(init.height,'height',56)
  local copies=integer(init.max_copies,'max_copies',32,2,128)
  assert(copies*#items<=2048,'ticker copies times items exceeds 2048')
  local font,family,weight=textStyle(init,t,22)
  local icons={};for _,a in ipairs(items) do icons[a.id]=a.icon end
  local function compute(s,ctx)
    fixed(s,init,{'width','height','max_copies','font_size','font_family','font_weight'})
    local current=records(s.items or defaultsTicker,'ticker items',64);exact(current,items,'ticker items')
    local gap,iconGap=nonnegative(s.gap,'gap',40),nonnegative(s.icon_gap,'icon_gap',10)
    local iconSize=positive(s.icon_size,'icon_size',font)
    local speed=nonnegative(s.speed,'speed',80)
    local direction=s.direction or 'left';assert(direction=='left' or direction=='right','direction must be left or right')
    local out={items={},color=ink(s.color,t.foreground),background=ink(s.background_color,t.surface)};local x=0
    for _,a in ipairs(current) do
      assert(a.icon==icons[a.id],'ticker icons are fixed')
      local value=str(a.text,'ticker text','');assert(not value:find('[\r\n]'),'ticker text must be one line')
      local m=metrics(value,1000000,font,family,weight,0,'none')
      local visible=visibleInk(value,font,family,weight)
      local iconWidth=a.icon and iconSize+iconGap or 0
      out.items[a.id]={x=x,text=value,width=m.width+2,text_x=iconWidth,color=ink(a.color,s.color or t.foreground),icon_size=iconSize,text_y=(h-visible.height)/2-visible.y,text_height=visible.line_height}
      x=x+math.max(1,m.width+2+iconWidth)+gap
    end
    local period=positive(x,'ticker period');local needed=math.ceil(w/period)+2
    assert(needed<=copies,'ticker repetition exceeds max_copies; increase gap or max_copies')
    local distance=finite(s.offset,'offset',0)+speed*clock(s,ctx)
    local phase=direction=='left' and -(distance%period) or (distance%period)-period
    out.period,out.phase,out.needed=period,phase,needed
    return out
  end
  -- Measure and validate before attaching the retained component tree.
  compute(init,{time=0})
  local n=root(parent,o,w,h);local parts={background=rect(n,0,0,w,h,init.background_color or t.surface,0),copies={}}
  parts.clip=n:clip{width=w,height=h}
  for i=1,copies do
    local cp={root=parts.clip:group{width=w,height=h},items={}};parts.copies[i]=cp
    for _,a in ipairs(items) do
      local p={root=cp.root:group{height=h}};cp.items[a.id]=p
      if a.icon then p.icon=H.builders.icon(p.root,{width=font,height=font,symbol=a.icon,color=t.accent},t).root end
      p.text=textNode(p.root,t,font,weight)
    end
  end
  local config=R.copy(o);config.items=config.items or defaultsTicker
  local c,bind=component(n,parts,config,compute)
  bind(parts.background,function(v) return {fill=v.background} end)
  for i,cp in ipairs(parts.copies) do
    bind(cp.root,function(v) return {x=v.phase+(i-1)*v.period,width=v.period,opacity=i<=v.needed and 1 or 0} end)
    for _,a in ipairs(items) do local id=a.id;local p=cp.items[id]
      bind(p.root,function(v) return {x=v.items[id].x} end)
      bind(p.text,function(v) local a=v.items[id];return {text=a.text,x=a.text_x,y=a.text_y,width=a.width,height=a.text_height,line_height=a.text_height,vertical_align='top',color=a.color,font_family=family} end)
      if p.icon then bind(p.icon,function(v) local a=v.items[id];return {y=(h-a.icon_size)/2,width=a.icon_size,height=a.icon_size,scale_x=a.icon_size/font,scale_y=a.icon_size/font} end) end
    end
  end
  return c
end)

local defaultCredits={{id='team',title='CREATED BY',entries={{id='creator',role='Design & development',names={'Your name'}}}},{id='thanks',title='THANK YOU',entries={{id='audience',names={'For watching'}}}}}
local function creditsRecords(value)
  local sections=records(value,'credits sections',64);local total=0
  for _,section in ipairs(sections) do
    records(section.entries or {},'credit entries',128)
    for _,entry in ipairs(section.entries or {}) do
      local names=dense(entry.names or {},'credit names',64)
      for _,name in ipairs(names) do str(name,'credit name') end
      total=total+#names+1
    end
  end
  assert(total<=1024,'credits exceed 1024 names and roles');return sections
end
local function logoConfig(value)
  if value==nil then return nil end
  if type(value)=='string' then value={src=value} end
  assert(type(value)=='table','credit logo must be an image source or options')
  local src=str(value.src,'credit logo source');assert(src~='','credit logo needs src')
  local resolved=M._resolved_assets and M._resolved_assets[src] or src
  assert(not resolved:match('^https?://'),'remote credit logos require declared assets')
  local fit=value.fit or 'contain';assert(fit=='contain' or fit=='cover','logo fit must be contain or cover')
  return {src=resolved,width=positive(value.width,'logo width',80),height=positive(value.height,'logo height',48),fit=fit}
end
local function sameLogo(a,b)
  if a==nil or b==nil then return a==b end
  return a.src==b.src and a.width==b.width and a.height==b.height and a.fit==b.fit
end
named('credits_roll',function(parent,o,t)
  local init=R.resolve(o);init.sections=init.sections or defaultCredits
  local sections=creditsRecords(init.sections)
  local w,h=positive(init.width,'width',640),positive(init.height,'height',360)
  local font,family,weight=textStyle(init,t,22)
  local titleFont=integer(init.title_size,'title_size',font+7,1,4096)
  local columns=integer(init.columns,'columns',1,1,8)
  local logos={};for _,section in ipairs(sections) do
    logos[section.id]={section=logoConfig(section.logo),entries={}}
    for _,a in ipairs(section.entries or {}) do logos[section.id].entries[a.id]=logoConfig(a.logo) end
  end
  local function compute(s,ctx)
    fixed(s,init,{'width','height','font_size','font_family','font_weight','title_size','columns'})
    local current=creditsRecords(s.sections or defaultCredits);exact(current,sections,'credit sections')
    local pad=nonnegative(s.padding,'padding',24);assert(pad*2<w,'credits padding leaves no content width')
    local sectionGap=nonnegative(s.section_spacing,'section_spacing',40)
    local entryGap=nonnegative(s.entry_spacing,'entry_spacing',14)
    local titleGap=nonnegative(s.title_spacing,'title_spacing',20)
    local columnGap=nonnegative(s.column_gap,'column_gap',18)
    local roleWidth=nonnegative(s.role_width,'role_width',(w-2*pad)*.32)
    assert(roleWidth<w-2*pad,'role_width leaves no name width')
    local out={sections={},color=ink(s.color,t.foreground),role_color=ink(s.role_color,t.muted),background=ink(s.background_color,'#00000000')};local y=0
    for si,section in ipairs(current) do
      exact(section.entries or {},sections[si].entries or {},'credit entries')
      assert(sameLogo(logoConfig(section.logo),logos[section.id].section),'credit logos are fixed')
      local a={y=y,title=str(section.title,'credit section title'),entries={}}
      local m=metrics(a.title,w-2*pad,titleFont,family,700,titleFont*1.35)
      a.title_height=m.height;a.title_text=table.concat(m.lines,'\n');a.title_y=0
      local sy=m.height+(a.title~='' and titleGap or 0)
      if logos[section.id].section then a.logo_y=sy;sy=sy+logos[section.id].section.height+titleGap end
      for ei,entry in ipairs(section.entries or {}) do
        local initial=sections[si].entries[ei]
        assert(#(entry.names or {})==#(initial.names or {}),'credit name counts are fixed')
        assert(sameLogo(logoConfig(entry.logo),logos[section.id].entries[entry.id]),'credit logos are fixed')
        local role=str(entry.role,'credit role');local hasRole=role~=''
        local nameX=hasRole and roleWidth+columnGap or 0
        local nameWidth=(w-pad*2-nameX-(columns-1)*columnGap)/columns
        assert(nameWidth>0,'credits columns leave no name width')
        local rm=metrics(role,math.max(1,roleWidth),font,family,weight,font*1.4)
        local b={y=sy,role=table.concat(rm.lines,'\n'),role_height=rm.height,names={},role_width=roleWidth,color=ink(entry.color,s.color or t.foreground)}
        local rows={};local measured={}
        for ni,name in ipairs(entry.names or {}) do
          local row=math.floor((ni-1)/columns)+1
          local mm=metrics(name,nameWidth,font,family,weight,font*1.4);measured[ni]=mm;rows[row]=math.max(rows[row] or 0,mm.height)
        end
        local rowY,total={},0;for ri,rh in ipairs(rows) do rowY[ri]=total;total=total+rh+entryGap end
        for ni,mm in ipairs(measured) do b.names[ni]={text=table.concat(mm.lines,'\n'),x=nameX+((ni-1)%columns)*(nameWidth+columnGap),y=rowY[math.floor((ni-1)/columns)+1],width=nameWidth,height=mm.height} end
        local logo=logos[section.id].entries[entry.id]
        b.height=math.max(rm.height,math.max(0,total-entryGap));if logo then b.logo_y=b.height+entryGap;b.height=b.logo_y+logo.height end
        a.entries[entry.id]=b;sy=sy+b.height+entryGap
      end
      a.height=math.max(m.height,sy-entryGap);out.sections[section.id]=a;y=y+a.height+sectionGap
    end
    out.height=math.max(0,y-(#current>0 and sectionGap or 0));out.padding=pad
    local start=finite(s.start_time,'start_time',0);local elapsed=clock(s,ctx)-start
    local progress=s.progress
    if progress~=nil then progress=finite(progress,'progress');assert(progress>=0 and progress<=1,'credits progress must be 0 to 1')
    elseif s.duration~=nil then progress=H.clamp(elapsed/positive(s.duration,'duration'))
    else progress=H.clamp(math.max(0,elapsed)*nonnegative(s.speed,'speed',44)/(h+out.height)) end
    -- Both endpoints completely clear the clipping viewport.
    if s.duration~=nil then positive(s.duration,'duration') end
    nonnegative(s.speed,'speed',44)
    out.y=h-progress*(h+out.height)
    return out
  end
  compute(init,{time=0})
  local n=root(parent,o,w,h);local parts={background=rect(n,0,0,w,h,init.background_color or '#00000000',0),sections={}}
  parts.clip=n:clip{width=w,height=h};parts.content=parts.clip:group{width=w,height=h}
  for _,section in ipairs(sections) do
    local a={root=parts.content:group{},entries={}};parts.sections[section.id]=a
    a.title=textNode(a.root,t,titleFont,700)
    local logo=logos[section.id].section;if logo then a.logo=a.root:image(logo) end
    for _,entry in ipairs(section.entries or {}) do
      local b={root=a.root:group{},names={}};a.entries[entry.id]=b
      b.role=textNode(b.root,t,font,weight)
      for i in ipairs(entry.names or {}) do b.names[i]=textNode(b.root,t,font,weight) end
      local image=logos[section.id].entries[entry.id];if image then b.logo=b.root:image(image) end
    end
  end
  local config=R.copy(o);config.sections=config.sections or defaultCredits
  local c,bind=component(n,parts,config,compute)
  bind(parts.background,function(v) return {fill=v.background} end)
  bind(parts.content,function(v) return {y=v.y,height=v.height} end)
  for _,section in ipairs(sections) do local id=section.id;local a=parts.sections[id]
    bind(a.root,function(v) local a=v.sections[id];return {x=v.padding,y=a.y,width=w-v.padding*2,height=a.height} end)
    bind(a.title,function(v) local a=v.sections[id];return {y=0,text=a.title_text,width=w-v.padding*2,height=a.title_height,text_align='center',color=v.color,font_family=family,line_height=titleFont*1.35} end)
    if a.logo then local image=logos[id].section;bind(a.logo,function(v) return {x=(w-v.padding*2-image.width)/2,y=v.sections[id].logo_y} end) end
    for _,entry in ipairs(section.entries or {}) do local eid=entry.id;local b=a.entries[eid]
      bind(b.root,function(v) local b=v.sections[id].entries[eid];return {y=b.y,height=b.height} end)
      bind(b.role,function(v) local b=v.sections[id].entries[eid];return {y=0,text=b.role,width=b.role_width,height=b.role_height,color=v.role_color,font_family=family,line_height=font*1.4} end)
      for ni,node in ipairs(b.names) do bind(node,function(v) local b=v.sections[id].entries[eid];local a=b.names[ni];return {text=a.text,x=a.x,y=a.y,width=a.width,height=a.height,color=b.color,font_family=family,line_height=font*1.4} end) end
      if b.logo then local image=logos[id].entries[eid];bind(b.logo,function(v) return {x=(w-v.padding*2-image.width)/2,y=v.sections[id].entries[eid].logo_y} end) end
    end
  end
  return c
end)

local defaultPages={{id='page1',blocks={{id='title',kind='heading',text='Your document'},{id='body',text='Readable pages with wrapped paragraphs, highlighted passages, and smooth scrolling.'}}}}
local function pageRecords(value)
  local pages=records(value,'document pages',64);assert(#pages>0,'document needs at least one page')
  local ids,total={},0
  for _,page in ipairs(pages) do for _,block in ipairs(records(page.blocks or {},'document blocks',128)) do
    assert(not ids[block.id],'document block IDs must be globally unique');ids[block.id]=true;total=total+1
    assert(block.kind==nil or block.kind=='paragraph' or block.kind=='heading','document block kind must be heading or paragraph')
    str(block.text,'document text')
  end end
  assert(total<=512,'document exceeds 512 blocks');return pages,ids
end
named('document_pages',function(parent,o,t)
  local init=R.resolve(o);init.pages=init.pages or defaultPages
  local pages,blockIds=pageRecords(init.pages)
  local w,h=positive(init.width,'width',480),positive(init.height,'height',360)
  local font,family,weight=textStyle(init,t,18)
  local heading=integer(init.heading_size,'heading_size',math.floor(font*1.5),1,4096)
  local transition=init.page_transition or 'instant'
  assert(transition=='instant' or transition=='flip','page_transition must be instant or flip')
  local flipping=transition=='flip'
  local function pageIndex(value)
    if type(value)=='string' then
      local id=value;value=nil;for i,a in ipairs(pages) do if a.id==id then value=i end end
      assert(value,'page refers to an undeclared page ID')
    end
    return integer(value,'page',1,1,#pages)
  end
  local function selectedPage(s,time)
    if s.page~=nil then return pageIndex(s.page) end
    return s.page_duration and math.min(#pages,math.max(1,math.floor(time/positive(s.page_duration,'page_duration'))+1)) or 1
  end
  local function turnAt(s,ctx,atTime,time,page)
    local out={from=page,to=page,progress=1,active=false}
    if not flipping then assert(s.flip==nil,'authored flip requires page_transition=flip');return out,page end
    local duration=positive(s.flip_duration,'flip_duration',.6)
    assert(duration<=10,'flip_duration must not exceed 10 seconds')
    local corner=s.flip_corner or 'bottom_right'
    assert(corner=='bottom_right' or corner=='bottom_left' or corner=='top_right' or corner=='top_left','invalid flip_corner')
    local radius=finite(s.curl_radius,'curl_radius',.12);assert(radius>=.01 and radius<=.5,'curl_radius must be .01 to .5')
    local easing=s.flip_easing or 'ease_in_out'
    assert(easing=='linear' or easing=='ease_in_out','flip_easing must be linear or ease_in_out')
    local shadow=finite(s.flip_shadow,'flip_shadow',.35);assert(shadow>=0 and shadow<=1,'flip_shadow must be 0 to 1')
    local thickness=finite(s.flip_thickness,'flip_thickness',.002);assert(thickness>=0 and thickness<=.02,'flip_thickness must be 0 to .02')
    local translucency=finite(s.flip_translucency,'flip_translucency',.025);assert(translucency>=0 and translucency<=1,'flip_translucency must be 0 to 1')
    local start,explicitProgress
    if s.flip~=nil then
      local authored=s.flip;assert(type(authored)=='table','flip must be an authored turn table')
      out.from,out.to=pageIndex(assert(authored.from,'flip requires from')),pageIndex(assert(authored.to,'flip requires to'))
      duration=positive(authored.duration,'flip duration',duration);assert(duration<=10,'flip duration must not exceed 10 seconds')
      if authored.progress~=nil then
        explicitProgress=true;out.progress=finite(authored.progress,'flip progress');assert(out.progress>=0 and out.progress<=1,'flip progress must be 0 to 1')
      else start=finite(authored.start,'flip start',0);out.progress=H.clamp((time-start)/duration);out.sample_time=(ctx.time or 0)-(time-start) end
      page=out.progress<1 and out.from or out.to
    elseif s.page==nil and s.page_duration~=nil then
      if page>1 then
        start=(page-1)*s.page_duration;out.sample_time=(ctx.time or 0)-(time-start)
        out.from,out.to=page-1,page;out.progress=H.clamp((time-start)/duration)
      end
    elseif atTime and (ctx.time or 0)>0 then
      -- Resolve the authored timeline, never a remembered playback state. Find
      -- the most recent frame-sampled boundary, then refine its exact time.
      local now=ctx.time;local step=1/math.max(1,math.min(ctx.fps or 60,240));local right=now
      for i=1,math.ceil(duration/step)+1 do
        local left=now-i*step
        if left<0 then left=0 end
        local before=atTime(left);local previous=selectedPage(before,clock(before,{time=left}))
        if previous~=page then
          for _=1,24 do
            local middle=(left+right)/2;local candidate=atTime(middle)
            if selectedPage(candidate,clock(candidate,{time=middle}))==page then right=middle else left=middle end
          end
          if now-right<duration then out.from,out.to,out.progress=previous,page,H.clamp((now-right)/duration);out.sample_time=right end
          break
        end
        right=left;if left==0 then break end
      end
    end
    out.phase=out.progress
    if easing=='ease_in_out' and not explicitProgress then out.progress=out.progress*out.progress*(3-2*out.progress) end
    out.shadow,out.thickness,out.translucency=shadow,thickness,translucency
    out.active=out.from~=out.to and out.phase>0 and out.phase<1
    if out.to<out.from then corner=corner:gsub('left','TEMP'):gsub('right','left'):gsub('TEMP','right') end
    out.corner,out.radius=corner,radius
    if out.from~=out.to then page=out.progress<.5 and out.from or out.to end
    return out,page
  end
  local function compute(s,ctx,atTime)
    fixed(s,init,{'width','height','font_size','font_family','font_weight','heading_size','page_transition'})
    local current=pageRecords(s.pages or defaultPages);exact(current,pages,'document pages')
    local pad=nonnegative(s.padding,'padding',28);local footer=nonnegative(s.footer_height,'footer_height',26)
    local cw,ch=w-pad*2,h-pad*2-footer;assert(cw>0 and ch>0,'document padding/footer leaves no viewport')
    local gap=nonnegative(s.block_spacing,'block_spacing',18)
    local lineHeight=positive(s.line_height,'line_height',font*1.5)
    local highlight={};local selected=s.highlight
    if selected~=nil then
      if type(selected)=='string' then selected={selected} end
      for _,id in ipairs(dense(selected,'highlight',512)) do assert(blockIds[id],'highlight refers to an undeclared block ID');highlight[id]=true end
    end
    local time=clock(s,ctx)
    if s.page_duration~=nil then positive(s.page_duration,'page_duration') end
    local page=selectedPage(s,time)
    local turn,visiblePage=turnAt(s,ctx,atTime,time,page)
    local progress=s.scroll~=nil and s.scroll or s.progress
    if progress~=nil then progress=finite(progress,'scroll');assert(progress>=0 and progress<=1,'scroll must be 0 to 1') end
    local speed=nonnegative(s.scroll_speed,'scroll_speed',0)
    local out={pages={},page=page,turn=turn,padding=pad,cw=cw,ch=ch,footer=footer,color=ink(s.color,t.foreground),background=ink(s.background_color,t.surface),page_label=visiblePage..' / '..#pages}
    local paperColor=s.paper_color or s.background_color or t.surface
    local backside=ink(current[turn.from].paper_color,paperColor)
    -- A turned sheet holds its last reading position while the next page may
    -- begin scrolling. This is a timeline sample, not a playback snapshot.
    local outgoingState,outgoingTime
    if atTime and turn.from~=turn.to and turn.phase<1 and turn.sample_time and turn.sample_time<=(ctx.time or 0)+1e-8 then
      outgoingTime=math.max(0,turn.sample_time-1e-7);outgoingState=atTime(outgoingTime)
    end
    for pi,p in ipairs(current) do
      exact(p.blocks or {},pages[pi].blocks or {},'document blocks')
      local visible=turn.active and (pi==turn.from or pi==turn.to) or not turn.active and pi==visiblePage
      local a={blocks={},opacity=visible and 1 or 0,z=pi==turn.to and 1 or 0,blend='normal',effects={{type='color'}},paper=ink(p.paper_color,paperColor)};local y=0
      if flipping and turn.active and pi==turn.to then
        a.blend='scene-transition';a.effects={{type='scene-transition-pair',style='page_curl',progress=turn.progress,corner=turn.corner,['curl-radius']=turn.radius,paper=true,['paper-color']=backside,['paper-shadow']=turn.shadow,['paper-thickness']=turn.thickness,['paper-translucency']=turn.translucency}}
      end
      for bi,b in ipairs(p.blocks or {}) do
        assert(b.kind==pages[pi].blocks[bi].kind,'document block kinds are fixed')
        local px=b.kind=='heading' and heading or font;local wt=b.kind=='heading' and 700 or weight
        local lh=b.kind=='heading' and heading*1.3 or lineHeight
        local m=metrics(str(b.text,'document text'),cw,px,family,wt,lh)
        a.blocks[b.id]={text=table.concat(m.lines,'\n'),y=y,height=m.height,font=px,weight=wt,line_height=lh,color=ink(b.color,s.color or t.foreground),highlight=highlight[b.id] and 1 or 0,highlight_color=ink(s.highlight_color,t.accent)}
        y=y+m.height+gap
      end
      a.height=math.max(0,y-(#(p.blocks or {})>0 and gap or 0))
      local overflow=math.max(0,a.height-ch)
      local scrollState=pi==turn.from and outgoingState or s
      local scrollTime=pi==turn.from and outgoingState and clock(scrollState,{time=outgoingTime}) or time
      local localTime=scrollState.page_duration and math.max(0,scrollTime-(pi-1)*scrollState.page_duration) or math.max(0,scrollTime)
      local pageProgress=scrollState.scroll~=nil and scrollState.scroll or scrollState.progress
      if pageProgress~=nil then pageProgress=finite(pageProgress,'scroll');assert(pageProgress>=0 and pageProgress<=1,'scroll must be 0 to 1') end
      local scroll=scrollState.scroll_y~=nil and nonnegative(scrollState.scroll_y,'scroll_y') or pageProgress and overflow*pageProgress or nonnegative(scrollState.scroll_speed,'scroll_speed',0)*localTime
      a.y=-math.min(overflow,scroll);out.pages[p.id]=a
    end
    return out
  end
  compute(init,{time=0})
  local n=root(parent,o,w,h);local parts={background=rect(n,0,0,w,h,init.background_color or t.surface,init.radius or t.radius),pages={}}
  parts.clip=n:clip{width=w,height=h}
  if flipping then parts.surface=parts.clip:group{width=w,height=h,effects={{type='color'}}} end
  for _,page in ipairs(pages) do
    local a={blocks={}};parts.pages[page.id]=a
    if flipping then a.capture=parts.surface:group{width=w,height=h,effects={{type='color'}}} end
    a.root=(a.capture or parts.clip):clip{width=w,height=h}
    if flipping then a.paper=rect(a.root,0,0,w,h,init.background_color or t.surface,0) end
    a.content=a.root:group{width=w,height=h}
    for _,block in ipairs(page.blocks or {}) do
      local b={root=a.content:group{}};a.blocks[block.id]=b
      b.highlight=rect(b.root,-4,0,w,1,t.accent,4);b.text=textNode(b.root,t,font,weight)
    end
  end
  parts.page_number=label(n,'',0,h-24,w,24,t,12,t.muted,{text_align='center'})
  local config=R.copy(o);config.pages=config.pages or defaultPages
  local c,bind=component(n,parts,config,compute)
  bind(parts.background,function(v) return {fill=v.background} end)
  bind(parts.page_number,function(v) return {text=v.page_label,y=h-v.padding-v.footer,width=w,height=v.footer,opacity=v.footer>0 and 1 or 0} end)
  if flipping then bind(parts.surface,function(v) return {x=v.padding,y=v.padding,width=v.cw,height=v.ch} end) end
  for _,page in ipairs(pages) do local id=page.id;local a=parts.pages[id]
    bind(a.root,function(v) return {x=flipping and 0 or v.padding,y=flipping and 0 or v.padding,width=v.cw,height=v.ch,opacity=v.pages[id].opacity} end)
    if flipping then
      bind(a.capture,function(v) local a=v.pages[id];return {width=v.cw,height=v.ch,z_index=a.z,blend_mode=a.blend,effects=a.effects} end)
      bind(a.paper,function(v) return {width=v.cw,height=v.ch,fill=v.pages[id].paper} end)
    end
    bind(a.content,function(v) return {y=v.pages[id].y,width=v.cw,height=v.pages[id].height} end)
    for _,block in ipairs(page.blocks or {}) do local bid=block.id;local b=a.blocks[bid]
      bind(b.root,function(v) local b=v.pages[id].blocks[bid];return {y=b.y,width=v.cw,height=b.height} end)
      bind(b.text,function(v) local b=v.pages[id].blocks[bid];return {y=0,text=b.text,width=v.cw,height=b.height,color=b.color,font_family=family,font_size=b.font,font_weight=b.weight,line_height=b.line_height} end)
      bind(b.highlight,function(v) local b=v.pages[id].blocks[bid];return {width=v.cw+8,height=b.height,fill=b.highlight_color,opacity=b.highlight*.2} end)
    end
  end
  return c
end)

end
