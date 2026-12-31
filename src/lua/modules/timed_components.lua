
return function(M,H)
local R=H.R
local named,finite,rect,label,root,component=H.named,H.finite,H.rect,H.label,H.root,H.component
local clamp=H.clamp
local function positive(v,name,default)
  v=finite(v,name,default);assert(v>0,name..' must be positive');return v
end
local function nonnegative(v,name,default)
  v=finite(v,name,default);assert(v>=0,name..' must be non-negative');return v
end
local function list(v,name,limit)
  assert(type(v)=='table',name..' must be an array')
  assert(#v<=limit,name..' exceeds capacity')
  for k in pairs(v) do assert(type(k)=='number' and k%1==0 and k>=1 and k<=#v,name..' must be a dense array') end
  return v
end
local function records(v,name,limit)
  local out,seen={},{}
  for i,a in ipairs(list(v or {},name,limit)) do
    if type(a)=='string' then a={id=a,label=a} end
    assert(type(a)=='table',name..' entries must be records')
    local id=a.id or tostring(i)
    assert((type(id)=='string' or type(id)=='number') and not seen[id],name..' IDs must be unique strings or numbers')
    seen[id]=true;local b={};for k,value in pairs(a) do b[k]=value end;b.id=id;out[i]=b
  end
  return out
end
local function ids(items) local out={};for i,a in ipairs(items) do out[i]=a.id end;return out end
local function index(items,keys,name)
  local by=H.indexById(items,keys,name);local out={}
  for id,a in pairs(by) do out[id]=a.item end;return out
end
local function equal(a,b)
  if type(a)~=type(b) then return false end
  if type(a)~='table' then return a==b end
  for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
  for k in pairs(b) do if a[k]==nil then return false end end
  return true
end
local function clock(s,ctx)
  return finite(s.time,'component time',ctx.time or 0)-finite(s.time_offset,'time_offset',0)
end
local function fade(time,at,duration)
  if at==nil then return 1 end
  return duration==0 and (time>=at and 1 or 0) or clamp((time-at)/duration)
end

named('caption_track',function(parent,o,t)
  local w,h=positive(o.width,'caption width',640),positive(o.height,'caption height',144)
  local n=root(parent,o,w,h)
  local content=n:clip{width=w,height=h}
  local parts={content=content,background=rect(content,0,0,w,h,t.surface,10),
    speaker=label(content,'',0,0,w,24,t,14,t.muted,{text_align='center'}),
    text=content:rich_text{width=w,height=h,text='',wrap='word',font_family=t.font_family}}
  local cachedInput,cachedStyle,track
  local c,bind=component(n,parts,o,function(s,ctx)
    local cues,native={},{}
    for i,a in ipairs(list(s.cues or {},'caption cues',4096)) do
      assert(type(a)=='table','caption cue must be a record')
      local start=nonnegative(a.start,'caption start')
      local finish=a.finish or a['end'] or (a.duration~=nil and start+positive(a.duration,'caption duration'))
      local cue={start=start,['end']=finite(finish,'caption finish'),text=a.text,words={}}
      for j,word in ipairs(list(a.words or {},'caption words',2048)) do
        assert(type(word)=='table','caption word must be a record')
        local ws=nonnegative(word.start,'caption word start')
        cue.words[j]={start=ws,['end']=finite(word.finish or word['end'] or
          (word.duration~=nil and ws+positive(word.duration,'caption word duration')),'caption word finish'),text=word.text}
      end
      assert(a.speaker==nil or type(a.speaker)=='string','caption speaker must be a string')
      cues[i]={speaker=a.speaker,start=start,finish=cue['end']};native[i]=cue
    end
    local px=H.integer(s.font_size,'caption font_size',32,4096)
    local color=s.color or t.foreground
    local style={highlight_color=s.highlight_words==false and color or s.highlight_color or t.warning,
      active_word_scale=s.highlight_words==false and 1 or positive(s.active_word_scale,'active_word_scale',1),font_size=px,
      word_animation=s.word_animation or 'none',rise_distance=nonnegative(s.rise_distance,'rise_distance',16),
      rise_duration=nonnegative(s.rise_duration,'rise_duration',.18),unspoken_opacity=finite(s.unspoken_opacity,'unspoken_opacity',.6)}
    -- Native tracks own their data and validate UTF-8, ordering, word intervals,
    -- and concatenation. Rebuild only when data or highlighting changes.
    if not equal(native,cachedInput) or not equal(style,cachedStyle) then
      local nextTrack=M.captions.track(native,style)
      cachedInput,cachedStyle,track=native,style,nextTrack
    end
    local time=clock(s,ctx);local active=track:at(time)
    local speakers,seen={},{}
    for _,a in ipairs(cues) do if time>=a.start and time<a.finish and a.speaker and a.speaker~='' and not seen[a.speaker] then
      speakers[#speakers+1]=a.speaker;seen[a.speaker]=true
    end end
    local padX=nonnegative(s.padding_x,'caption padding_x',20)
    local padY=nonnegative(s.padding_y,'caption padding_y',12)
    local sh=#speakers>0 and s.show_speaker~=false and positive(s.speaker_height,'speaker_height',24) or 0
    local gap=sh>0 and nonnegative(s.speaker_gap,'speaker_gap',4) or 0
    assert(w>2*padX and h>2*padY+sh+gap,'caption content must fit its bounds')
    local align=s.text_align or 'center';assert(align=='left' or align=='center' or align=='right','invalid caption text_align')
    local opacity=finite(s.background_opacity,'background_opacity',.9);assert(opacity>=0 and opacity<=1,'background_opacity must be 0 to 1')
    return {active=active.active,html=active.rich_text,word_spans=active.word_spans,speaker=sh>0 and table.concat(speakers,' · ') or '',
      x=padX,y=padY+sh+gap,w=w-2*padX,h=h-2*padY-sh-gap,sy=padY,sh=sh,
      font=px,family=s.font_family or t.font_family,weight=H.integer(s.font_weight,'caption font_weight',600,1000),
      color=color,align=align,line_height=nonnegative(s.line_height,'caption line_height',0),
      speaker_font=H.integer(s.speaker_font_size,'speaker_font_size',14,4096),speaker_color=s.speaker_color or t.muted,
      fill=s.fill or t.surface,radius=nonnegative(s.radius,'caption radius',10),background_opacity=opacity}
  end)
  bind(parts.background,function(v) return {fill=v.fill,radius=v.radius,opacity=v.active and v.background_opacity or 0} end)
  bind(parts.speaker,function(v) return {text=v.speaker,x=v.x,y=v.sy,width=v.w,height=v.sh,
    font_family=v.family,font_size=v.speaker_font,color=v.speaker_color,text_align=v.align,opacity=v.active and 1 or 0} end)
  bind(parts.text,function(v) return {text=v.html,x=v.x,y=v.y,width=v.w,height=v.h,font_size=v.font,
    font_family=v.family,font_weight=v.weight,color=v.color,text_align=v.align,vertical_align='center',line_height=v.line_height,
    caption_word_spans=v.word_spans,opacity=v.active and 1 or 0} end)
  return c
end)

named('sequence_diagram',function(parent,o,t)
  local w,h=positive(o.width,'sequence width',720),positive(o.height,'sequence height',460)
  local initial=R.resolve(o)
  local participants=records(initial.participants or {'client','service'},'sequence participants',16)
  assert(#participants>0,'sequence diagram requires a participant')
  local messages=records(initial.messages or {},'sequence messages',128)
  local activations=records(initial.activations or {},'sequence activations',64)
  local loops=records(initial.loops or {},'sequence loops',32)
  local notes=records(initial.notes or {},'sequence notes',64)
  local participantIds,messageIds,activationIds,loopIds,noteIds=ids(participants),ids(messages),ids(activations),ids(loops),ids(notes)
  local n=root(parent,o,w,h);local body=n:clip{width=w,height=h}
  local parts={content=body,participants={},participants_by_id={},messages={},by_id={},activations={},activations_by_id={},loops={},loops_by_id={},notes={},notes_by_id={}}
  for i,a in ipairs(participants) do
    local p={lifeline=body:path{stroke_width=1},header=rect(n,0,0,1,1,t.surface,8),
      label=label(n,'',0,0,1,1,t,16,t.foreground,{text_align='center'}),
      subtitle=label(n,'',0,0,1,1,t,11,t.muted,{text_align='center'})}
    parts.participants[i]=p;parts.participants_by_id[a.id]=p
  end
  -- Frames and notes are retained independently from message geometry.
  for i,a in ipairs(loops) do
    local p={frame=body:rectangle{fill='#00000000',stroke_width=1},tab=rect(body,0,0,1,1,t.surface,0,{z_index=10}),
      label=label(body,'',0,0,1,22,t,12,t.foreground)}
    p.label:set{z_index=11}
    parts.loops[i]=p;parts.loops_by_id[a.id]=p
  end
  for i,a in ipairs(activations) do
    local p=rect(body,0,0,12,0,t.surface_alt,0,{stroke=t.border,stroke_width=1})
    parts.activations[i]=p;parts.activations_by_id[a.id]=p
  end
  for i,a in ipairs(messages) do
    local p={line=body:path{stroke_width=2,stroke_cap='round',stroke_join='round'},
      arrow=body:path{stroke_width=2,stroke_join='round'},label=label(body,'',0,0,1,28,t,14,t.foreground,{text_align='center'})}
    parts.messages[i]=p;parts.by_id[a.id]=p
  end
  for i,a in ipairs(notes) do
    local p={background=rect(body,0,0,1,1,t.surface_alt,6,{stroke=t.border,stroke_width=1}),
      text=body:text{text='',wrap='word',font_size=13,font_family=t.font_family,vertical_align='center',text_align='center'}}
    parts.notes[i]=p;parts.notes_by_id[a.id]=p
  end
  local fitCache,fitCount={},0
  local function fit(text,width,height,font,s,maxLines)
    text=tostring(text or '')
    local family=s.font_family or t.font_family;local weight=s.font_weight or 500
    local key=table.concat({text,width,height,font,family,weight,maxLines},'\0')
    if not fitCache[key] then
      if fitCount>=256 then fitCache={};fitCount=0 end
      fitCache[key]=M.text.fit_text(text,{width=width,height=height,max_font_size=font,min_font_size=math.min(10,font),
        font_family=family,font_weight=weight,max_lines=maxLines,wrap='word'});fitCount=fitCount+1
    end
    return fitCache[key]
  end
  local c,bind=component(n,parts,o,function(s,ctx)
    local actors=records(s.participants or initial.participants or {'client','service'},'sequence participants',16)
    index(actors,participantIds,'sequence participants');assert(#actors==#participantIds,'sequence participant count is fixed')
    local current=records(s.messages or {},'sequence messages',128);index(current,messageIds,'sequence messages')
    local active=records(s.activations or {},'sequence activations',64);index(active,activationIds,'sequence activations')
    local frames=records(s.loops or {},'sequence loops',32);index(frames,loopIds,'sequence loops')
    local annotations=records(s.notes or {},'sequence notes',64);index(annotations,noteIds,'sequence notes')
    local pad=nonnegative(s.padding,'sequence padding',20)
    local hh=positive(s.header_height,'sequence header_height',54)
    local bodyY=pad+hh+12;local bodyH=h-bodyY-pad
    assert(w>2*pad and bodyH>32,'sequence content must fit its bounds')
    local step=(w-2*pad)/#actors
    local hw=positive(s.participant_width,'participant_width',math.min(140,step-12));assert(hw<=step-8,'sequence participant headers overlap')
    local rowHeight=positive(s.row_height,'sequence row_height',64)
    local scroll=nonnegative(s.scroll_offset,'sequence scroll_offset',0)
    local time=clock(s,ctx);local animate=s.animate~=false
    local drawDuration=nonnegative(s.draw_duration,'draw_duration',.35)
    local fadeDuration=nonnegative(s.label_fade_duration,'label_fade_duration',.12)
    local px=H.integer(s.font_size,'sequence font_size',14,256)
    local out={actors={},messages={},activations={},loops={},notes={},body_y=bodyY,body_h=bodyH,label_background=H.label_background(s,4)}
    local positions={}
    for i,a in ipairs(actors) do
      local x=pad+(i-.5)*step;positions[a.id]=x
      local title=fit(a.label or tostring(a.id),hw-12,a.subtitle and hh*.58 or hh-8,px+2,s,2)
      out.actors[a.id]={x=x-hw/2,y=pad,width=hw,height=hh,label=title.text,font=title.font_size,
        subtitle=tostring(a.subtitle or ''),subtitle_y=pad+hh*.55,fill=a.fill or s.participant_fill or t.surface,
        color=a.color or t.foreground,lifeline=('M %g 0 L %g %g'):format(x,x,bodyH)}
    end
    local declared={};for _,id in ipairs(messageIds) do declared[id]=true end
    local by={}
    for i,a in ipairs(current) do
      assert(positions[a.from] and positions[a.to],'sequence message must reference existing participants')
      local kind=a.kind or 'call';assert(kind=='call' or kind=='return' or kind=='async','sequence message kind must be call, return, or async')
      local row=positive(a.row,'sequence message row',i)
      local at=a.at~=nil and nonnegative(a.at,'sequence message at') or nil
      local duration=nonnegative(a.duration,'sequence message duration',drawDuration)
      local progress=animate and at~=nil and fade(time,at,duration) or 1
      local labelOpacity=animate and at~=nil and fade(time,at+duration,fadeDuration) or 1
      by[a.id]={item=a,row=row,y=60+(row-1-scroll)*rowHeight,at=at,duration=duration,progress=progress,label_opacity=labelOpacity,kind=kind}
    end
    local function anchors(a,name)
      assert(declared[a.from] and declared[a.to],name..' must reference declared message IDs')
      local from,to=by[a.from],by[a.to]
      if from and to then assert(to.row>=from.row,name..' finish must not precede start') end
      return from,to
    end
    local bars={}
    for _,a in ipairs(active) do
      assert(positions[a.participant],'sequence activation must reference an existing participant')
      local from,to=anchors(a,'sequence activation')
      local depth=nonnegative(a.depth,'activation depth',0);assert(depth%1==0 and depth<=16,'activation depth must be 0 to 16')
      if from and to then
        local progress=1
        if animate and from.at~=nil then
          local start=from.at+from.duration;local finish=to.at~=nil and to.at+to.duration or start
          assert(finish>=start,'activation timing must not run backward');progress=fade(time,start,finish-start)
        end
        local aw=positive(s.activation_width,'activation_width',12)
        local b={x=positions[a.participant]-aw/2+depth*aw*.55,y=from.y,width=aw,
          height=math.max(12,to.y-from.y+(to.item.from==to.item.to and positive(s.self_height,'self_height',math.min(22,rowHeight*.45)) or 0))*progress,
          opacity=progress>0 and 1 or 0,fill=a.fill or s.activation_fill or t.surface_alt,
          row1=from.row,row2=to.row,participant=a.participant,depth=depth}
        out.activations[a.id]=b;bars[#bars+1]=b
      end
    end
    local function endpoint(id,row,direction)
      local x,depth=positions[id],-1
      for _,b in ipairs(bars) do if b.participant==id and row>=b.row1 and row<=b.row2 and b.depth>depth then
        x=direction>0 and b.x+b.width or b.x;depth=b.depth
      end end
      return x
    end
    for i,a in ipairs(current) do
      local m=by[a.id];local direction=positions[a.to]>=positions[a.from] and 1 or -1
      local x1,x2=endpoint(a.from,m.row,direction)
      x2=endpoint(a.to,m.row,-direction)
      local y=m.y;local endY=y;local data,lx,lw
      if a.from==a.to then
        local loopWidth=positive(s.self_width,'self_width',math.min(44,step*.4))
        local drop=positive(s.self_height,'self_height',math.min(22,rowHeight*.45))
        local side=w-pad-positions[a.from]>=loopWidth+math.max(80,px*4)+16 and 1 or -1
        x1=endpoint(a.from,m.row,side);x2=x1
        local turn=x1+side*loopWidth;endY=y+drop;direction=-side
        data=('M %g %g L %g %g L %g %g L %g %g'):format(x1,y,turn,y,turn,endY,x2,endY)
        lw=math.max(20,math.min(step-loopWidth-16,side>0 and w-pad-turn-8 or turn-pad-8))
        lx=side>0 and turn+8 or turn-8-lw
      else
        data=('M %g %g L %g %g'):format(x1,y,x2,y)
        lx,lw=math.min(x1,x2)+8,math.max(20,math.abs(x2-x1)-16)
      end
      local arrow=positive(s.arrow_size,'sequence arrow_size',7)
      local back=x2-direction*arrow
      local head=('M %g %g L %g %g L %g %g'):format(back,endY-arrow*.55,x2,endY,back,endY+arrow*.55)
      if m.kind=='call' then head=head..' Z' end
      local color=a.color or (s.selected_id==a.id and (s.selection_color or t.warning)) or (m.kind=='return' and t.muted or m.kind=='async' and t.info or t.accent)
      local text=tostring(a.text or a.label or '')
      if s.numbered then text=tostring(i)..'. '..text end
      local fitted=fit(text,lw,28,px,s,2)
      out.messages[a.id]={data=data,head=head,x=lx,y=y-30,width=lw,text=fitted.text,font=fitted.font_size,
        progress=m.progress,opacity=m.progress>0 and 1 or 0,head_opacity=m.progress>=1 and 1 or 0,label_opacity=m.label_opacity,
        color=color,fill=m.kind=='call' and color or '#00000000',dash=m.kind=='return' and (s.return_dash or '6 4') or '',
        stroke_width=s.selected_id==a.id and 3 or positive(s.line_width,'sequence line_width',2)}
    end
    local function span(a,name)
      local selected=a.participants or participantIds
      list(selected,name..' participants',16);assert(#selected>0,name..' requires participants')
      local lo,hi=math.huge,-math.huge
      for _,id in ipairs(selected) do assert(positions[id],name..' references an unknown participant');lo=math.min(lo,positions[id]);hi=math.max(hi,positions[id]) end
      return lo,hi
    end
    for _,a in ipairs(frames) do
      local from,to=anchors(a,'sequence loop');local lo,hi=span(a,'sequence loop')
      local at=a.at~=nil and nonnegative(a.at,'sequence loop at') or nil
      if from and to then
        local fp=nonnegative(a.padding,'sequence loop padding',18)
        local x=math.max(2,lo-fp);local width=math.min(w-2,hi+fp)-x
        assert(width>18,'sequence loop must leave room for its label')
        local tabHeight=math.min(24,math.max(12,rowHeight-36))
        local y=from.y-34-tabHeight
        local bottom=to.y+math.max(rowHeight*.4,to.item.from==to.item.to and positive(s.self_height,'self_height',math.min(22,rowHeight*.45))+8 or 0)
        local tabWidth=math.min(width-2,180)
        local fitted=fit(a.label or 'loop',tabWidth-14,tabHeight,12,s,1)
        local opacity=animate and at~=nil and fade(time,at,fadeDuration) or 1
        out.loops[a.id]={x=x,y=y,width=width,height=bottom-y,tab_width=tabWidth,tab_height=tabHeight,
          text=fitted.text,font=fitted.font_size,opacity=opacity,color=a.color or t.border}
      end
    end
    for i,a in ipairs(annotations) do
      local lo,hi=span(a,'sequence note')
      local at=a.at~=nil and nonnegative(a.at,'sequence note at') or nil
      local nw=positive(a.width,'sequence note width',math.min(w-2*pad,math.max(140,hi-lo+40)))
      local nh=positive(a.height,'sequence note height',48)
      assert(nw>16 and nh>10,'sequence note must leave room for its text')
      local row=positive(a.row,'sequence note row',i+.5)
      local x=math.max(pad,math.min(w-pad-nw,(lo+hi-nw)/2))
      assert(nw<=w-2*pad,'sequence note width exceeds content')
      local opacity=animate and at~=nil and fade(time,at,fadeDuration) or 1
      local fitted=fit(a.text or '',nw-16,nh-10,px,s,3)
      out.notes[a.id]={x=x,y=60+(row-1-scroll)*rowHeight-nh/2,width=nw,height=nh,
        text=fitted.text,font=fitted.font_size,opacity=opacity,fill=a.fill or s.note_fill or t.surface_alt,color=a.color or t.foreground}
    end
    out.family=s.font_family or t.font_family;out.weight=H.integer(s.font_weight,'sequence font_weight',500,1000)
    out.lifeline_color=s.lifeline_color or t.border;out.lifeline_dash=s.lifeline_dash or '5 5'
    return out
  end)
  bind(body,function(v) return {y=v.body_y,height=v.body_h} end)
  for _,id in ipairs(participantIds) do local p=parts.participants_by_id[id]
    bind(p.header,function(v) local a=v.actors[id];return {x=a.x,y=a.y,width=a.width,height=a.height,fill=a.fill} end)
    bind(p.label,function(v) local a=v.actors[id];return {x=a.x+6,y=a.y+4,width=a.width-12,height=a.subtitle~='' and a.height*.58 or a.height-8,
      text=a.label,font_size=a.font,font_family=v.family,font_weight=v.weight,color=a.color} end)
    bind(p.subtitle,function(v) local a=v.actors[id];return {x=a.x+6,y=a.subtitle_y,width=a.width-12,height=a.height*.38,text=a.subtitle,font_family=v.family} end)
    bind(p.lifeline,function(v) return {data=v.actors[id].lifeline,stroke=v.lifeline_color,stroke_dash_array=v.lifeline_dash} end)
  end
  for _,id in ipairs(messageIds) do local p=parts.by_id[id]
    bind(p.line,function(v) local a=v.messages[id];return {data=a and a.data or '',trim_end=a and a.progress or 0,
      opacity=a and a.opacity or 0,stroke=a and a.color or t.accent,stroke_width=a and a.stroke_width or 2,stroke_dash_array=a and a.dash or ''} end)
    bind(p.arrow,function(v) local a=v.messages[id];return {data=a and a.head or '',opacity=a and a.head_opacity or 0,
      stroke=a and a.color or t.accent,stroke_width=a and a.stroke_width or 2,fill=a and a.fill or '#00000000'} end)
    bind(p.label,function(v) local a=v.messages[id];local b=v.label_background;return {text=a and a.text or '',x=a and a.x or 0,y=a and a.y or 0,width=a and a.width or 1,
      opacity=a and a.label_opacity or 0,font_size=a and a.font or 14,font_family=v.family,font_weight=v.weight,color=a and a.color or t.foreground,
      background_color=b.background_color,background_radius=b.background_radius,background_padding_x=b.background_padding_x,background_padding_y=b.background_padding_y} end)
  end
  for _,id in ipairs(activationIds) do bind(parts.activations_by_id[id],function(v) local a=v.activations[id];return {
    x=a and a.x or 0,y=a and a.y or 0,width=a and a.width or 12,height=a and a.height or 0,opacity=a and a.opacity or 0,fill=a and a.fill or t.surface_alt} end) end
  for _,id in ipairs(loopIds) do local p=parts.loops_by_id[id]
    bind(p.frame,function(v) local a=v.loops[id];return {x=a and a.x or 0,y=a and a.y or 0,width=a and a.width or 0,height=a and a.height or 0,opacity=a and a.opacity or 0,stroke=a and a.color or t.border} end)
    bind(p.tab,function(v) local a=v.loops[id];return {x=a and a.x+1 or 0,y=a and a.y+1 or 0,width=a and a.tab_width or 0,height=a and a.tab_height or 0,opacity=a and a.opacity or 0} end)
    bind(p.label,function(v) local a=v.loops[id];return {text=a and a.text or '',x=a and a.x+8 or 0,y=a and a.y+1 or 0,width=a and a.tab_width-14 or 1,height=a and a.tab_height or 1,
      font_size=a and a.font or 12,font_family=v.family,opacity=a and a.opacity or 0} end)
  end
  for _,id in ipairs(noteIds) do local p=parts.notes_by_id[id]
    bind(p.background,function(v) local a=v.notes[id];return {x=a and a.x or 0,y=a and a.y or 0,width=a and a.width or 0,height=a and a.height or 0,fill=a and a.fill or t.surface_alt,opacity=a and a.opacity or 0} end)
    bind(p.text,function(v) local a=v.notes[id];return {text=a and a.text or '',x=a and a.x+8 or 0,y=a and a.y+5 or 0,width=a and a.width-16 or 1,height=a and a.height-10 or 1,
      font_size=a and a.font or 13,font_family=v.family,font_weight=v.weight,color=a and a.color or t.foreground,opacity=a and a.opacity or 0} end)
  end
  return c
end)
end
