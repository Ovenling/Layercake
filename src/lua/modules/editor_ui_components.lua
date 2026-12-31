
return function(M,H,UI)
local U,ease,mix,icon=UI.U,UI.ease,UI.mix,UI.icon
local ink,clear='#14202F','#00000000'
local function line(color,width) return {stroke=color,stroke_width=width or 1.5} end
local function accent(v) return {fill=v.accent} end
local function start(weight) return {text_align='left',font_weight=weight or 550} end
local function name(value,field)
  local label=U.string(value,field)
  assert(label:find('%S') and utf8.len(label)<=128,field..' needs 1 to 128 characters')
  return label
end
local function point(p,field,n)
  U.array(p,field,n,n)
  for _,x in ipairs(p) do U.number(x,field,nil,0,1) end
  return p
end
local function panel(g,t,w,h)
  g:rect('shadow',8,12,w-16,h-14,t.shadow,24,{opacity=.62})
  g:rect('panel',6,4,w-12,h-14,t.surface,22,line(t.border))
end

-- Each participant owns an independent interval on the common progress track.
local participants={
  {name='Nora',color='#C5A3FF',from={.076,.39},to={.44,.55},selection={.236,.272,.236,.25},at=0,duration=.74},
  {name='Milo',from={.895,.71},to={.72,.442},selection={.578,.297,.134,.238},
    comment='Love the warmer sky!',at=.12,duration=.82},
}
local function collaborators(s,v,t,initial)
  v.overlay=U.boolean(s.overlay,'overlay',false)
  local list=U.array(s.cursors==nil and participants or s.cursors,'cursors',1,6)
  assert(#list==#(initial.cursors or participants),'cursor count is fixed')
  v.people={}
  for i,c in ipairs(list) do
    assert(type(c)=='table','cursors must contain records')
    local a,b=point(c.from,'from',2),point(c.to,'to',2)
    local at=U.number(c.at,'at',0,0,.999)
    local duration=U.number(c.duration,'duration',1-at,.001,1-at)
    local u=U.clamp((v.p-at)/duration)
    local motion=ease(u,0,.61)
    local x=mix(a[1],b[1],motion)*864
    local y=mix(a[2],b[2],motion)*486+math.sin(motion*math.pi)*(i%2==0 and 32 or -38)
    local rect=c.selection==nil and {0,0,0,0} or point(c.selection,'selection',4)
    assert(rect[1]+rect[3]<=1.000001 and rect[2]+rect[4]<=1.000001,'selection exceeds canvas')
    local who=name(c.name,'name')
    local note=U.string(c.comment,'comment')
    local width=U.clamp(27+utf8.len(who)*11,72,172)
    local size=U.clamp(52+utf8.len(note)*9.5,124,284)
    local above=c.selection and math.min(y,rect[2]*486) or y
    local noteY=above>66 and above-62 or math.min(428,y+62)
    v.people[i]={x=x,y=y,name=who,color=U.color(c.color,v.accent),width=width,
      tagX=x+width+38>864 and -width-8 or 22,tagY=y>430 and -40 or 18,
      box={x=rect[1]*864,y=rect[2]*486,width=math.max(.1,rect[3]*864),height=math.max(.1,rect[4]*486)},
      selected=c.selection and ease(u,.44,.64) or 0,press=ease(u,.53,.6)-ease(u,.6,.69),
      note=note,noteX=U.clamp(x-size*.55,6,858-size),noteY=noteY,
      noteWidth=size,appear=note~='' and ease(u,.64,.79) or 0}
  end
end

local function artboard(g,t)
  panel(g,t,864,486)
  icon(g,'frame','frame',40,35,25,t.accent)
  g:text('document','Postcards',68,14,145,42,20,t.foreground,start(650))
  icon(g,'next','chevron-right',193,35,19,t.muted)
  g:text('page','Front',213,14,126,42,19,t.muted,start(500))
  icon(g,'comments','message-square',710,35,21,t.muted)
  g:rect('divider',741,24,1,22,t.border)
  g:text('zoom','100%',756,14,64,42,17,t.foreground)
  icon(g,'expand','chevron-down',831,35,17,t.muted)
  g:rect('workspace',7,66,850,385,t.background,0)
  local grid=M.path()
  for i=0,33 do for j=0,14 do
    local x,y=24+i*25,83+j*25
    grid:move_to(x,y):line_to(x+1,y)
  end end
  g:path('grid',grid,nil,{stroke=t.border,stroke_width=2,opacity=.55})
  -- A print with two selectable motifs. All geometry stays local to the page.
  local art=g:group('print',{x=175,y=103})
  art:rect('paper_shadow',4,8,514,314,'#52060A16',3)
  art:rect('paper',0,0,514,314,'#FFE9BA',3)
  art:circle('sun',382,99,54,'#FF6539')
  art:path('clouds','M270 80 H360 Q377 80 380 86 H270 Z M390 112 H478 V118 H390 Z','#FFF4D7')
  art:text('headline','RIVER',34,34,196,66,56,'#164243',start(900))
  art:text('headline_2','BEND',34,93,196,66,56,'#164243',start(900))
  art:path('hill','M0 207 Q125 153 200 183 Q280 191 346 166 Q441 118 514 154 V314 H0 Z','#EC8554')
  art:path('valley','M0 220 Q104 169 228 211 Q296 228 386 172 Q477 126 514 148 V314 H0 Z','#489C85')
  art:path('river','M292 203 C428 184 510 185 393 227 Q334 252 465 314 H205 Q415 241 363 220 Q356 204 292 203 Z','#FFE9BA')
  art:path('ridge','M0 172 Q161 201 249 265 Q291 286 351 314 H0 Z M514 228 Q443 261 403 314 H514 Z','#164243')
  art:text('edition','VOL. 06',36,257,140,36,17,'#FFE9BA',{font_family=t.mono_family,text_align='left'})
end

H.named('collaborative_cursors',UI.builder(864,486,{overlay=true,cursors=true},collaborators,function(g,t,first)
  if not first.overlay then artboard(g,t) end
  for i in ipairs(first.people) do
    local key='user_'..i
    local function user(v)return v.people[i]end
    local region=g:group('selection_'..i,nil,function(v)
      local c=user(v)
      return {x=c.box.x,y=c.box.y,opacity=c.selected}
    end)
    region:rect(key..'_tint',0,0,1,1,t.accent,1,{opacity=.13},function(v)
      local c=user(v)
      return {width=c.box.width,height=c.box.height,fill=c.color}
    end)
    region:rect(key..'_frame',0,0,1,1,clear,1,line(t.accent,2.5),function(v)
      local c=user(v)
      return {width=c.box.width,height=c.box.height,stroke=c.color}
    end)
    for j=0,3 do
      region:rect(key..'_handle_'..j,0,0,8,8,'#FFFFFF',1,line(ink,2),function(v)
        local c=user(v)
        return {x=(j%2)*c.box.width-4,y=math.floor(j/2)*c.box.height-4,stroke=c.color}
      end)
    end
  end
  for i in ipairs(first.people) do
    local function user(v)return v.people[i]end
    local cursor=g:group('cursor_'..i,nil,function(v)
      local c=user(v)
      return {x=c.x,y=c.y,scale=1-.12*c.press,opacity=v.show_cursor and 1 or 0}
    end)
    cursor:path('arrow_'..i,'M0 0 L9 31 L16 18 L31 13 Z',t.accent,line(ink,2),function(v)return {fill=user(v).color}end)
    local tag=cursor:group('tag_'..i,nil,function(v)return {x=user(v).tagX,y=user(v).tagY}end)
    tag:rect('pill_'..i,0,0,88,33,t.accent,11,line(ink,1.5),function(v)return {width=user(v).width,fill=user(v).color}end)
    tag:text('name_'..i,'',8,0,156,33,17,ink,nil,function(v)
      return {text=user(v).name,width=user(v).width-16}
    end)
    local note=g:group('comment_'..i,nil,function(v)
      local c=user(v)
      return {x=c.noteX,y=c.noteY+10*(1-c.appear),opacity=c.appear}
    end)
    note:rect('bubble_'..i,0,0,200,49,t.surface_alt,14,line(t.accent,2),function(v)
      return {width=user(v).noteWidth,stroke=user(v).color}
    end)
    icon(note,'note_'..i,'message-square',23,24,20,t.accent,function(v)return {stroke=user(v).color}end)
    note:text('message_'..i,'',42,0,234,49,16,t.foreground,start(550),function(v)
      return {text=user(v).note,width=user(v).noteWidth-50}
    end)
  end
end,{'overlay'}))

local tracks={
  {kind='title',name='Titles',clips={
    {name='River Bend',start=.6,duration=2.6},
    {name='June 2026',start=8,duration=3.2}}},
  {kind='video',name='Footage',clips={
    {name='Hills',start=0,duration=3.5},
    {name='Sunset',start=3.5,duration=2.59,color='#FFB479'},
    {name='Lake',start=8,duration=4,color='#9DABFF'}}},
  {kind='audio',name='Audio',clips={{name='Daybreak',start=0,duration=12}}},
}
local trackIcons={title='type',video='film',audio='music-2'}
local trackX,span=169,716
local function sequence(s,v,t)
  local length=U.number(s.length,'length',12,.25,86400)
  local px=span/length
  local rows=U.array(s.tracks==nil and tracks or s.tracks,'tracks',1,4)
  local scale=s.tracks and 1 or length/12
  local ti=U.integer(s.trim_track,'trim_track',s.tracks and 1 or 2,1,#rows)
  local height=math.min(122,290/#rows)
  local palette={title='#C5A3FF',video='#83BCFF',audio=t.accent}
  v.tracks={}
  for i,row in ipairs(rows) do
    assert(type(row)=='table' and trackIcons[row.kind],'expected a video, audio or title track')
    local track={kind=row.kind,name=name(row.name,'track name'),y=124+(i-1)*height,h=height-8,clips={}}
    v.tracks[i]=track
    local right=0
    for j,item in ipairs(U.array(row.clips,'clips',1,8)) do
      assert(type(item)=='table','expected a clip record')
      local left=U.number(item.start,'start',nil,0)*scale
      assert(left>=right-1e-8,'clips overlap or are out of order')
      right=left+U.number(item.duration,'duration',nil,26/(px*scale))*scale
      assert(right<=length+1e-8,'clip exceeds timeline length')
      if item.samples~=nil then
        for _,a in ipairs(U.array(item.samples,'samples',1,512)) do U.number(a,'sample',nil,-1,1) end
      end
      track.clips[j]={name=name(item.name,'clip name'),start=left,finish=right,
        x=left*px,w=(right-left)*px-3,color=U.color(item.color,palette[row.kind]),samples=item.samples}
    end
  end
  local track=v.tracks[ti]
  local ci=U.integer(s.trim_clip,'trim_clip',s.tracks and 1 or 2,1,#track.clips)
  local clip=track.clips[ci]
  local ceiling=track.clips[ci+1] and track.clips[ci+1].start or length
  local minimum=clip.start+26/px
  local auto=not s.tracks and ti==2 and ci==2
  local target=U.number(s.trim_to,'trim_to',auto and 7.9*scale or clip.finish,minimum-1e-8,ceiling+1e-8)
  local snap=U.boolean(s.snap,'snap',true)
  local move=ease(v.p,.28,.69)
  local raw=mix(clip.finish,target,move)
  local edge,dist=raw,11/px
  -- The nearest valid boundary on any lane wins within eleven display pixels.
  if snap and move>0 and target~=clip.finish then
    for _,other in ipairs(v.tracks) do for _,c in ipairs(other.clips) do
      if c~=clip then
        for _,cut in ipairs{c.start,c.finish} do
          local delta=math.abs(raw-cut)
          if cut>=minimum and cut<=ceiling and delta<dist then edge,dist=cut,delta end
        end
      end
    end end
  end
  clip.w=(edge-clip.start)*px-3
  v.ti,v.ci,v.length=ti,ci,length
  v.edge=trackX+edge*px-3
  v.guide=snap and dist<11/px and 1-ease(v.p,.79,.91) or 0
  v.snap=snap
  local play=U.number(s.playhead,'playhead',length*(.07+.8*v.p),0,length)
  v.play=trackX+play*px
  v.clock=('%02d:%02d.%02d'):format(math.floor(play/60),math.floor(play%60),math.floor(play*100)%100)
  v.pointer={x=mix(trackX+span*.72,v.edge-7,ease(v.p,.02,.26)),
    y=mix(80,track.y+track.h*.5,ease(v.p,.02,.26)),press=ease(v.p,.25,.30)-ease(v.p,.69,.74),
    opacity=target~=clip.finish and 1-ease(v.p,.79,.91) or 0}
end

local function waveform(g,key,w,h,values)
  local shape=M.path()
  local n=math.ceil(w/4)
  local middle=27+(h-27)*.5
  for i=1,n do
    local x=i*4-2
    local amp=values and math.abs(values[1+math.floor((i-1)*#values/n)]) or
      (.35+.65*math.abs(math.sin(i*.13)))*(.23+.77*U.random(218,i))
    local d=math.max(.7,(h-33)*.5*amp)
    shape:move_to(x,middle-d):line_to(x,middle+d)
  end
  g:path(key,shape,nil,line(ink,2.3))
end

local function strip(g,key,w,h,color)
  local count=math.ceil(w/66)
  local step=w/count
  for i=1,count do
    local tile=g:group(key..i,{x=(i-1)*step,y=26,scale_x=step/66,scale_y=(h-26)/54})
    tile:rect(key..'bg'..i,0,0,66,54,color,0)
    tile:circle(key..'sun'..i,18+29*i/count,15,9,'#FFF3C1')
    tile:path(key..'hill'..i,'M0 28 L13 18 L23 27 L39 17 L66 36 V54 H0Z','#66312A53')
    tile:path(key..'land'..i,'M0 29 Q25 46 48 32 L66 25 V54 H0Z','#AA263155')
    tile:path(key..'water'..i,'M0 44 L42 39 L66 45 V54 H0Z',ink)
    tile:rect(key..'cut'..i,0,0,1,54,ink,0,{opacity=.35})
  end
end

H.named('video_timeline',UI.builder(912,444,
  {length=true,tracks=true,trim_track=true,trim_clip=true,trim_to=true,snap=true,playhead=true},
  sequence,function(g,t,first)
  panel(g,t,912,444)
  g:circle('play_button',48,41,19,t.accent,nil,accent)
  icon(g,'play','play',49,41,19,ink)
  g:text('timecode','',81,19,139,44,21,t.foreground,
    {font_family=t.mono_family,text_align='left'},function(v)return {text=v.clock}end)
  g:rect('tools_rule',231,26,1,30,t.border)
  icon(g,'cut','scissors',266,41,22,t.muted)
  icon(g,'undo','undo-2',310,41,22,t.muted)
  icon(g,'redo','redo-2',354,41,22,t.muted)
  g:rect('snap_box',648,23,42,36,t.accent,8,nil,function(v)return {fill=v.accent,opacity=v.snap and .17 or 0}end)
  icon(g,'snap','magnet',669,41,21,t.accent,function(v)return {stroke=v.snap and v.accent or t.muted}end)
  icon(g,'minus','minus',723,41,16,t.muted)
  g:rect('zoom',742,39,106,4,t.border,2)
  g:circle('thumb',794,41,7,t.foreground)
  icon(g,'plus','plus',871,41,16,t.muted)
  g:rect('rule',7,76,898,1,t.border)
  g:rect('lanes',157,77,740,343,t.background,10)
  for i=0,24 do
    local x=trackX+span*i/24
    local major=i%4==0
    g:rect('tick_'..i,x,major and 105 or 111,1,major and 10 or 4,t.muted,0)
    if major then
      local val=first.length*i/24
      local text
      if first.length>=3600 then text=('%d:%02d'):format(math.floor(val/3600),math.floor(val/60)%60)
      elseif first.length>=60 then text=('%d:%02d'):format(math.floor(val/60),math.floor(val%60))
      else text=('%.3g'):format(val)..'s' end
      g:text('time_'..i,text,x-34-(i==24 and 16 or 0),80,68,22,14,t.muted,{font_family=t.mono_family,font_weight=500})
    end
  end
  for i,row in ipairs(first.tracks) do
    local y,h=row.y,row.h
    icon(g,'kind_'..i,trackIcons[row.kind],40,y+h/2,20,t.muted)
    g:text('track_'..i,'',59,y,91,h,17,t.foreground,start(600),function()return {text=row.name}end)
    g:rect('lane_'..i,trackX,y,span,h,t.surface,8)
    for j,item in ipairs(row.clips) do
      local k='clip_'..i..'_'..j
      local trim=i==first.ti and j==first.ci
      local extent=trim and ((row.clips[j+1] and row.clips[j+1].x or span)-item.x-3) or item.w
      local function resize(v)return {width=v.tracks[i].clips[j].w}end
      local clip=g:clip(k,trackX+item.x,y,item.w,h,nil,trim and resize or nil)
      clip:rect(k..'_body',0,0,item.w,h,item.color,7,nil,trim and resize or nil)
      if row.kind=='audio' then waveform(clip,k..'_wave',extent,h,item.samples)
      elseif row.kind=='video' then strip(clip,k..'_frame_',extent,h,item.color)
      else
        icon(clip,k..'_type','type',18,h/2,18,ink)
      end
      local title=row.kind=='title'
      clip:text(k..'_name','',title and 34 or 10,0,math.max(8,extent-(title and 37 or 15)),
        title and h or 26,16,ink,start(650),function()return {text=item.name}end)
      if trim then
        clip:rect('selection',1,1,item.w-2,h-2,clear,6,line('#FFFDF4',2.5),function(v)
          return {width=v.tracks[i].clips[j].w-2}
        end)
        local handle=clip:group('trim_handle',nil,function(v)return {x=v.tracks[i].clips[j].w-13}end)
        handle:rect('grip',0,1,12,h-2,'#FFFDF4',3)
        handle:rect('notch',5,h/2-9,2,18,ink,1)
      end
    end
  end
  local guide=g:group('snap_guide',nil,function(v)return {x=v.edge+2,opacity=v.guide}end)
  guide:rect('guide',0,105,2,314,'#FFBF52',1)
  guide:path('indicator','M-6 102 L1 112 L8 102 Z','#FFBF52')
  local playhead=g:group('playhead',nil,function(v)return {x=v.play}end)
  playhead:rect('play_line',-1,111,2,308,'#F95C77',1)
  playhead:path('play_pin','M-8 100 H8 V110 L0 118 L-8 110 Z','#F95C77')
  UI.pointer(g,'pointer',function(v)return v.pointer end)
end,{'tracks','length','trim_track','trim_clip'}))
end
