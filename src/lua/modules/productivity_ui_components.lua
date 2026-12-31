
return function(M,H,UI)
local U,ease,mix,icon=UI.U,UI.ease,UI.mix,UI.icon
local clear='#00000000'
local function edge(c,w) return {stroke=c,stroke_width=w or 1.4} end
local function left(weight) return {text_align='left',font_weight=weight or 600} end
local function accent(v) return {stroke=v.accent} end
local function pulse(p,at) return ease(p,at-.035,at)-ease(p,at,at+.04) end
local function panel(g,t,w,h)
  g:rect('shadow',10,17,w-20,h-28,t.shadow,23,{opacity=.48})
  g:rect('panel',10,9,w-20,h-28,t.surface,23,edge(t.border))
end
local function text(s,k,default)
  local value=U.string(s,k,default)
  assert(value:find('%S') and not value:find('[\r\n]'),k..' must be one nonempty line')
  return value
end
local function caption(g,t,key,x,y,w,h,px,weight,get)
  g:text(key,'',x,y,w,h,px,t.foreground,left(weight),function(v)return {text=get(v)}end)
end
local function title(g,t,x,y,w)
  caption(g,t,'title',x,y,w,40,23,700,function(v)return v.title end)
end

-- The first two cells define the arithmetic series. Cell B2 starts the
-- selection and the numerical range follows the handle's nearest row.
local gridY=157
H.named('spreadsheet_autofill',UI.builder(784,510,
  {title=true,header=true,rows=true,first=true,step=true},
  function(s,v)
    v.title=text(s.title,'title','Weekly targets')
    v.header=text(s.header,'header','Orders')
    v.rows=U.integer(s.rows,'rows',7,3,7)
    v.h=304/v.rows
    local first=U.integer(s.first,'first',120,-999999,999999)
    local step=U.integer(s.step,'step',40,-999999,999999)
    v.values={}
    for i=1,v.rows do v.values[i]=first+(i-1)*step end
    v.max=math.max(1,math.abs(first),math.abs(v.values[v.rows]))
    local p=v.p
    v.travel=ease(p,.225,.72)
    v.row=2+math.floor((v.rows-2)*v.travel+.5)
    v.press=ease(p,.16,.22)-ease(p,.725,.79)
    v.done=ease(p,.72,.84)
    v.y=gridY+(2+(v.rows-2)*v.travel)*v.h
  end,
  function(g,t,first)
    panel(g,t,784,510)
    icon(g,'sheet','sheet',49,49,25,t.accent,accent)
    title(g,t,75,29,410)
    g:rect('reference_box',557,29,185,41,t.background,10,edge(t.border))
    g:text('reference','',563,29,170,41,17,t.muted,{font_family=t.mono_family},
      function(v)return {text='B2:B'..(v.row+1)}end)
    local h=first.h
    g:rect('table',35,87,714,374,t.background,10)
    g:rect('headings',35,87,714,70,t.surface_alt,10)
    for i,col in ipairs{{'A',84,205,'Period'},{'B',289,185},{'C',474,275,'Distribution'}} do
      g:text('column_'..i,col[1],col[2],88,col[3],28,15,t.muted)
      if i==2 then
        g:text('header','',290,116,183,41,18,t.foreground,nil,function(v)return {text=v.header}end)
      else
        g:text('heading_'..i,col[4],col[2],116,col[3],41,18,t.foreground)
      end
    end
    g:text('index_heading','1',35,116,49,41,15,t.muted)
    for i,x in ipairs{84,289,474} do g:rect('column_rule_'..i,x,87,1,374,t.border) end
    g:rect('header_rule',35,116,714,1,t.border)
    g:rect('range_fill',289,gridY,185,2*h,t.accent,0,nil,function(v)
      return {height=v.row*h,opacity=.12,fill=v.accent}
    end)
    for i=1,first.rows do
      local y=gridY+(i-1)*h
      g:rect('row_rule_'..i,35,y,714,1,t.border)
      g:text('index_'..i,tostring(i+1),35,y,49,h,15,t.muted)
      g:text('week_'..i,'Week '..i,84,y,205,h,18,t.foreground,{font_weight=500})
      g:text('value_'..i,'',289,y,185,h,19,t.foreground,{font_family=t.mono_family},function(v)
        local shown=i<=2 and 1 or i<=v.row and .48+.52*v.done or 0
        return {text=('%d'):format(v.values[i]),opacity=shown}
      end)
      g:rect('bar_track_'..i,499,y+h/2-5,222,10,t.surface_alt,5)
      g:rect('bar_'..i,499,y+h/2-5,1,10,t.accent,5,nil,function(v)
        local active=i<=2 and 1 or ease(v.p,.70+.025*(i-3),.83+.025*(i-3))
        local width=222*math.abs(v.values[i])/v.max*active
        return {width=math.max(.01,width),opacity=width>0 and 1 or 0,
          fill=v.values[i]<0 and '#FB917F' or v.accent}
      end)
    end
    g:rect('selection',289,gridY,185,2*h,clear,2,edge(t.accent,2.5),
      function(v)return {height=h*v.row,stroke=v.accent}end)
    g:rect('handle',467,gridY+2*h-7,14,14,t.accent,3,edge(t.background,2),
      function(v)return {y=gridY+h*v.row-7,fill=v.accent}end)
    local tip=g:group('preview',{x=498},function(v)
      return {y=v.y-40,opacity=v.press}
    end)
    tip:rect('bubble',0,0,134,37,t.surface_alt,10,edge(t.border))
    tip:text('next_value','',0,0,134,37,17,t.foreground,{font_family=t.mono_family},
      function(v)return {text=('%d'):format(v.values[v.row])}end)
    UI.pointer(g,'pointer',function(v)
      local reach=ease(v.p,0,.17)
      return {x=mix(591,474,reach),y=mix(191,v.y,reach),press=v.press,opacity=1-ease(v.p,.77,.91)}
    end)
  end,{'rows'}))

local months={'January','February','March','April','May','June','July','August','September','October','November','December'}
local lengths={31,28,31,30,31,30,31,31,30,31,30,31}
local function calendar(year,month)
  local daysBefore=0
  local leap=year%4==0 and (year%100~=0 or year%400==0)
  for i=1,month-1 do daysBefore=daysBefore+lengths[i] end
  if month>2 and leap then daysBefore=daysBefore+1 end
  -- 1 January, year 1 was Monday. No locale, timezone or wall clock needed.
  local y=year-1
  return (365*y+y//4-y//100+y//400+daysBefore)%7,lengths[month]+(month==2 and leap and 1 or 0)
end
local function cell(offset,day)
  local n=offset+day-1
  return 329+n%7*61,158+(n//7)*48
end
H.named('date_range_picker',UI.builder(766,470,
  {month=true,year=true,first_day=true,last_day=true},
  function(s,v)
    v.month=U.integer(s.month,'month',9,1,12)
    v.year=U.integer(s.year,'year',2026,1,9999)
    v.offset,v.days=calendar(v.year,v.month)
    v.first=U.integer(s.first_day,'first_day',8,1,v.days)
    v.last=U.integer(s.last_day,'last_day',math.max(v.first,18),v.first,v.days)
    local p=v.p
    local a,b=cell(v.offset,v.first)
    local c,d=cell(v.offset,v.last)
    local reach,travel,apply=ease(p,.025,.175),ease(p,.245,.59),ease(p,.675,.845)
    local x,y=mix(a,c,travel),mix(b,d,travel)
    local row=math.floor((y-158)/48+.5)
    local column=math.floor((x-329)/61+.5)
    v.hover=U.clamp(row*7+column-v.offset+1,v.first,v.last)
    v.pointer={x=mix(mix(616,x,reach),158,apply),y=mix(mix(64,y,reach),397,apply),
      press=pulse(p,.192)+pulse(p,.62)+pulse(p,.872),opacity=1-ease(p,.892,.977)}
    v.start=ease(p,.185,.245)
    v.endPress=ease(p,.60,.65)
    v.accept=ease(p,.873,.935)
  end,
  function(g,t)
    panel(g,t,766,470)
    icon(g,'calendar','calendar-range',52,65,25,t.accent,accent)
    g:text('heading','Date range',78,43,181,44,23,t.foreground,left(700))
    g:rect('divider',278,36,1,390,t.border)
    for i,label in ipairs{'Start date','End date'} do
      local y=125+100*(i-1)
      g:text('label_'..i,label,42,y,195,26,17,t.muted,left(500))
      g:text('date_'..i,'',42,y+28,207,45,26,t.foreground,left(700),function(v)
        local active=i==1 and v.start>0 or v.p>.255
        return {text=active and ('%d %s %d'):format(i==1 and v.first or v.hover,
          months[v.month]:sub(1,3),v.year) or '—',opacity=i==2 and .7+.3*v.endPress or 1}
      end)
    end
    g:text('count','',42,310,210,35,17,t.muted,left(550),function(v)
      local count=v.hover-v.first+1
      return {text=count..(count==1 and ' day' or ' days'),opacity=v.start}
    end)
    g:rect('apply',41,371,205,49,t.accent,13,nil,function(v)
      return {fill=v.accent,opacity=.36+.64*v.endPress}
    end)
    g:text('apply_label','',41,371,205,49,18,t.background,nil,
      function(v)return {text=v.accept>.5 and 'Applied' or 'Apply'}end)
    icon(g,'previous','chevron-left',329,65,22,t.muted)
    icon(g,'next','chevron-right',695,65,22,t.muted)
    g:text('month','',357,40,310,48,24,t.foreground,nil,
      function(v)return {text=months[v.month]..' '..('%d'):format(v.year)}end)
    for i,label in ipairs{'Mo','Tu','We','Th','Fr','Sa','Su'} do
      g:text('weekday_'..i,label,299+(i-1)*61,93,60,34,16,t.muted)
    end
    -- One continuous highlight per calendar row with circular end caps.
    for row=0,5 do
      g:rect('range_'..(row+1),329,137+row*48,1,42,t.accent,0,nil,function(v)
        local origin=row*7+1-v.offset
        local l=math.max(v.first,origin)
        local r=math.min(v.hover,origin+6)
        local x=329+(l-origin)*61-(l>v.first and 21 or 0)
        local right=329+(r-origin)*61+(r<v.hover and 21 or 0)
        return {x=x,width=math.max(1,right-x),fill=v.accent,opacity=r>=l and .19*v.start or 0}
      end)
    end
    for i=1,2 do
      g:circle('endpoint_'..i,0,0,21,t.accent,nil,function(v)
        local x,y=cell(v.offset,i==1 and v.first or v.hover)
        return {x=x-21,y=y-21,fill=v.accent,
          opacity=i==1 and v.start or v.first~=v.hover and .56+.44*v.endPress or 0}
      end)
    end
    for day=1,31 do
      g:text('day_'..day,tostring(day),0,0,48,42,18,t.foreground,{font_weight=600},function(v)
        local x,y=cell(v.offset,day)
        local selected=day==v.first or day==v.hover
        return {x=x-24,y=y-21,opacity=day<=v.days and 1 or 0,
          color=v.start>.5 and selected and t.background or t.foreground}
      end)
    end
    UI.pointer(g,'pointer',function(v)return v.pointer end)
  end))

local function hourLabel(hour) return ('%02d:%02d'):format(math.floor(hour),(hour%1)*60) end
local function dayX(day) return 312+(day-1)*174 end
local function slotY(hour) return 119+(hour-9)*64 end
local days={'Monday','Tuesday','Wednesday'}
H.named('drag_to_schedule',UI.builder(870,498,
  {task=true,day=true,hour=true,hours=true},
  function(s,v)
    v.task=text(s.task,'task','Record intro')
    v.day=U.integer(s.day,'day',2,1,3)
    v.hour=U.number(s.hour,'hour',10.5,9,13)
    v.hours=U.number(s.hours,'hours',math.min(2,14-v.hour),1,14-v.hour)
    assert(v.hour*2%1==0 and v.hours*2%1==0,'use half-hour increments')
    local p=v.p
    local move=ease(p,.165,.505)
    v.lift=ease(p,.10,.18)-ease(p,.52,.59)
    v.arrived=ease(p,.485,.55)
    v.resize=ease(p,.65,.72)-ease(p,.868,.92)
    local length=mix(1,v.hours,ease(p,.704,.87))
    v.length=math.floor(length*2+.5)*.5
    v.x=mix(43,dayX(v.day)+6,move)
    v.y=mix(129,slotY(v.hour)+3,move)-38*math.sin(move*math.pi)
    v.h=64*v.length-6
    v.range=hourLabel(v.hour)..' – '..hourLabel(v.hour+v.length)
    local reach=ease(p,.008,.105)
    local grip=ease(p,.535,.68)
    v.pointer={x=mix(132,v.x+82,reach),y=mix(225,v.y+mix(24,length*64-11,grip),reach),
      press=U.clamp(v.lift+v.resize),opacity=1-ease(p,.89,.985)}
  end,
  function(g,t)
    panel(g,t,870,498)
    icon(g,'calendar','calendar-days',51,52,26,t.accent,accent)
    g:text('title','Weekly planner',79,30,329,44,24,t.foreground,left(700))
    icon(g,'previous','chevron-left',768,52,22,t.muted)
    icon(g,'next','chevron-right',819,52,22,t.muted)
    g:rect('rule',11,82,848,1,t.border)
    g:rect('divider',236,83,1,395,t.border)
    g:text('backlog','Unscheduled',42,89,172,32,17,t.muted,left())
    g:rect('origin',43,129,162,58,t.background,10)
    g:rect('other',43,197,162,55,t.surface_alt,10,nil,function(v)
      return {y=197-v.arrived*68}
    end)
    g:text('other_task','Color review',43,197,162,55,17,t.foreground,nil,function(v)
      return {y=197-v.arrived*68}
    end)
    for i,label in ipairs(days) do
      local x=dayX(i)
      g:text('weekday_'..i,label,x,83,174,36,17,t.foreground)
      g:rect('column_'..i,x,119,1,320,t.border)
    end
    for hour=9,14 do
      g:rect('rule_'..hour,312,slotY(hour),522,1,t.border)
      g:text('hour_'..hour,('%02d'):format(hour),249,slotY(hour)-15,49,30,15,t.muted)
      if hour<14 then g:rect('half_'..hour,312,slotY(hour)+32,522,1,t.border,0,{opacity=.35}) end
    end
    for i,event in ipairs{{'Planning',9.5,'#B6A4F6'},{'Playback',12,'#FBB588'}} do
      local eventGroup=g:group('event_'..i,{y=slotY(event[2])+3},function(v)
        return {x=dayX((v.day+i-1)%3+1)+6}
      end)
      eventGroup:rect('event_card_'..i,0,0,162,58,event[3],9,{opacity=.19})
      eventGroup:rect('stripe_'..i,0,5,4,48,event[3],2)
      eventGroup:text('event_name_'..i,event[1],14,3,135,26,17,event[3],left())
      eventGroup:text('event_time_'..i,hourLabel(event[2]),14,27,130,23,15,event[3],left(500))
    end
    g:rect('destination',0,0,164,60,clear,9,
      {stroke=t.accent,stroke_width=2,stroke_dash_array='5 5'},function(v)
        return {x=dayX(v.day)+5,y=slotY(v.hour)+2,opacity=ease(v.p,.31,.42)-v.arrived,stroke=v.accent}
      end)
    local block=g:group('task',nil,function(v)return {x=v.x,y=v.y}end)
    block:rect('drop',0,8,162,58,t.shadow,10,nil,function(v)return {opacity=v.lift*.62}end)
    block:rect('block',0,0,162,58,t.accent,10,nil,function(v)return {fill=v.accent,height=v.h}end)
    icon(block,'grip','grip-vertical',19,29,20,t.background,function(v)return {opacity=1-v.arrived}end)
    block:text('task_name','',32,0,124,30,17,t.background,left(700),function(v)
      return {text=v.task,x=32-20*v.arrived,y=13-12*v.arrived}
    end)
    block:text('range','',12,24,140,23,15,t.background,left(550),
      function(v)return {text=v.range,opacity=v.arrived}end)
    block:rect('resize',61,50,40,4,t.background,2,nil,function(v)
      return {y=v.h-8,opacity=v.arrived*(.5+.5*v.resize)}
    end)
    UI.pointer(g,'pointer',function(v)return v.pointer end)
  end))
end
