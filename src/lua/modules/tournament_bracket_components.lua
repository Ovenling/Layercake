
return function(M,D,H)
local named=H.named
named('tournament_bracket',function(parent,o,t)
  local entrants,by=D.records(o.entrants,'bracket entrants')
  local ordered={};local seeded=false
  for _,v in ipairs(entrants) do seeded=seeded or v.seed~=nil;ordered[#ordered+1]=v end
  if seeded then
    local seen={}
    for _,v in ipairs(ordered) do
      local seed=D.positive(v.seed,'entrant seed');assert(seed%1==0 and not seen[seed],'entrant seeds must be unique integers');seen[seed]=true
    end
    table.sort(ordered,function(a,b) return a.seed<b.seed end)
  end
  local mw=D.positive(o.match_width,'match_width',240)
  local mh=D.positive(o.match_height,'match_height',104)
  assert(mw>=160 and mh>=90,'matches need match_width >= 160 and match_height >= 90')
  local gap=H.size(o,'gap',24);local roundGap=D.positive(o.round_gap,'round_gap',140)
  local power=#ordered>0 and 2 or 0
  while power<#ordered do power=power*2 end
  local seeds={1,2};local size=2
  while size<power do
    local nextSeeds={};for _,seed in ipairs(seeds) do nextSeeds[#nextSeeds+1]=seed;nextSeeds[#nextSeeds+1]=size*2+1-seed end
    seeds=nextSeeds;size=size*2
  end
  local rounds,matches,matchBy={}, {},{}
  local count=power/2;local round=1
  while count>=1 do
    rounds[round]={}
    for i=1,count do
      local id='r'..round..'-m'..i
      local match={id=id,round=round,index=i,x=(round-1)*(mw+roundGap),y=(i-.5)*2^(round-1)*(mh+gap)-(mh+gap)/2}
      if round==1 then match.entrants={ordered[seeds[(i-1)*2+1]],ordered[seeds[(i-1)*2+2]]}
      else match.sources={rounds[round-1][(i-1)*2+1],rounds[round-1][(i-1)*2+2]} end
      rounds[round][i]=match;matches[#matches+1]=match;matchBy[id]=match
    end
    count=count/2;round=round+1
  end
  local function event(match,timing,at)
    assert(type(timing)=='table' and by[timing.winner],'match winner refers to an unknown entrant')
    local scores=D.array(timing.scores,'match scores');assert(#scores==0 or #scores==2,'scores need two values')
    local copied={}
    for i,value in ipairs(scores) do copied[i]=H.finite(value,'score');assert(value>=0,'score must be non-negative') end
    local e={match=match.id,winner=timing.winner,scores=copied,at=at,duration=H.size(timing,'duration',.4),easing=timing.easing}
    H.ease(0,e.easing);return e
  end
  local events={}
  for _,result in ipairs(D.array(o.results,'bracket results')) do
    assert(type(result)=='table' and matchBy[result.match],'result refers to an unknown match')
    local e=event(matchBy[result.match],result,-math.huge);e.duration=0;events[#events+1]=e
  end
  local function standings(time,source)
    local state={}
    for _,match in ipairs(matches) do
      local slots,progress={},{}
      if match.round==1 then
        slots[1]=match.entrants[1] and match.entrants[1].id;slots[2]=match.entrants[2] and match.entrants[2].id
        progress={1,1}
      else
        for i,previous in ipairs(match.sources) do local value=state[previous.id];slots[i]=value.winner;progress[i]=value.progress end
      end
      local winner=match.round==1 and ((slots[1] and not slots[2]) and slots[1] or (slots[2] and not slots[1]) and slots[2]) or nil
      local current
      for _,e in ipairs(source) do if e.match==match.id and time>=e.at then current=e end end
      if current then
        assert(match.round==1 or (slots[1] and slots[2]),'match needs two resolved opponents')
        assert(current.winner==slots[1] or current.winner==slots[2],'winner must belong to the actual matchup')
        winner=current.winner
      end
      state[match.id]={slots=slots,slot_progress=progress,winner=winner,scores=current and current.scores or {},
        progress=current and D.phase(time,current.at,current.duration,current.easing) or 1}
    end
    return state
  end
  standings(0,events)
  local w=#rounds>0 and (#rounds-1)*(mw+roundGap)+mw or 0
  local h=power>0 and power/2*(mh+gap)-gap or 0
  local c,control=D.make(parent,o,t,w,h);c.parts.rounds={};c.parts.entrants=ordered
  for _,match in ipairs(matches) do
    if match.sources then
      for _,source in ipairs(match.sources) do
        local x1,x2=source.x+mw,match.x;local y1,y2=source.y+mh/2,match.y+mh/2;local mid=(x1+x2)/2
        D.edge(c,source.id,match.id,('M %g %g L %g %g L %g %g L %g %g'):format(x1,y1,mid,y1,mid,y2,x2,y2),match.round-1)
      end
    end
  end
  for _,match in ipairs(matches) do
    local title=match.round==#rounds and 'Final' or 'Round '..match.round..' · '..match.index
    local part=D.card(c,match.id,title,match.x,match.y,mw,mh,match.round-1)
    part.label:set{x=14,y=0,width=mw-28,height=26,font_size=14,color=t.muted,text_align='left'}
    part.slots={}
    for i=1,2 do
      local group=part.root:group{x=0,y=26+(i-1)*(mh-30)/2,width=mw,height=(mh-30)/2}
      local marker=H.rect(group,4,4,3,(mh-30)/2-8,o.accent or t.accent,1)
      local label=group:text{x=14,y=0,width=mw-66,height=(mh-30)/2,font_size=math.min(c._style.font,20),font_family=t.font_family,color=t.foreground,vertical_align='center',wrap='none'}
      local score=group:text{x=mw-46,y=0,width=32,height=(mh-30)/2,font_size=18,font_family=t.mono_family,color=t.muted,vertical_align='center',text_align='right'}
      part.slots[i]={root=group,label=label,score=score,marker=marker}
    end
    c.parts.rounds[match.round]=c.parts.rounds[match.round] or {};table.insert(c.parts.rounds[match.round],part)
  end
  local currentState
  control.extra=function(time)
    local state=standings(time,events);currentState=state
    for _,match in ipairs(matches) do
      local part,value=c.parts.by_id[match.id],state[match.id];part.winner=value.winner
      for i=1,2 do
        local id=value.slots[i];local slot=part.slots[i]
        local label=id and tostring(by[id].name or by[id].label or id) or (match.round==1 and 'BYE' or 'Awaiting winner')
        local measured=M.text.measure_text(label,{font_size=math.min(c._style.font,20),font_family=t.font_family,width=100000,wrap='none'})
        local font=math.min(c._style.font,20)*math.min(1,(mw-66)/math.max(1,measured.width))
        slot.id=id;slot.label:set{text=label,font_size=font,opacity=id and value.slot_progress[i] or 1}
        slot.score:set{text=value.scores[i]~=nil and tostring(value.scores[i]) or '–'}
        slot.marker:set{opacity=id and id==value.winner and value.progress or 0}
      end
    end
    c.parts.winner=#rounds>0 and state[rounds[#rounds][1].id].winner or nil
  end
  control.edge_weight=function(edge)
    local source,target=currentState[edge.from],currentState[edge.to]
    if not source.winner then return 0 end
    return source.progress*(target.winner and target.winner~=source.winner and 1-target.progress or 1)
  end
  function c:animate(stage,timing) return control.animate(self,stage,timing) end
  function c:highlight(stage,ids,timing) return control.highlight(self,stage,ids,timing) end
  function c:advance(stage,id,timing)
    assert(matchBy[id],'advance refers to an unknown match');timing=timing or {}
    local e=event(matchBy[id],timing,H.finite(timing.at,'at',0));local candidate={}
    for i,value in ipairs(events) do candidate[i]=value end;e.order=#candidate+1;candidate[#candidate+1]=e
    table.sort(candidate,function(a,b) return a.at==b.at and (a.order or 0)<(b.order or 0) or a.at<b.at end)
    for _,value in ipairs(candidate) do standings(value.at,candidate) end
    control.bind(stage);events=candidate;control.paint(control.time);return self
  end
  control.paint(0);return c
end)
end
