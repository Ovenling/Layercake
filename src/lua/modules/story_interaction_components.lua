
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local function palette(s,t)
 return {ink=U.color(s.color,t.foreground),muted=U.color(s.muted_color,t.muted),accent=U.color(s.accent,t.accent),
  surface=U.color(s.surface_color,t.surface),alt=U.color(s.secondary_color,t.surface_alt),border=U.color(s.border_color,t.border),
  success=U.color(s.success_color,t.success),error=U.color(s.error_color,t.error)}
end
local function text(s,t,value,x,y,w,h,scale,color,weight,align,lines,exact)
 return U.text(value,x,y,w,h,t,{font_size=math.max(8,math.floor((s.font_size or 16)*(scale or 1))),
  font_family=s.font_family or t.font_family,font_weight=weight or s.font_weight or 500,color=color,
  align=align,lines=lines,truncate=not exact})
end
local function opacity(s)return U.number(s.reveal,'reveal',1,0,1)end
local function tint(color)return '#26'..color:sub(4)end
local function count(v,k)return U.integer(v,k,0,0,1000000000000)end
local function number(v)return M.text.format_number(v,{decimals=0,grouping=true})end
local function percentage(v)
 return(M.text.format_number(v*100,{decimals=2,grouping=false}):gsub('0+$',''):gsub('%.$',''))..'%'
end
local answersDefault={{id='make',label='Make something',votes=24},{id='share',label='Share an idea',votes=16}}
local quizDefault={{id='a',label='Keep every detail'},{id='b',label='Make the useful part clear'},{id='c',label='Add more noise'}}
local function answers(s,initial,defaults)
 local a=U.records(s.answers,'answers',defaults,2,4)
 U.same_records(a,U.records(initial.answers,'answers',defaults,2,4),'answers');return a
end
local function selected(value,a,key,default)
 value=U.string(value,key,default or '');local found=value==''
 for _,item in ipairs(a)do if item.id==value then found=true end end
 assert(found,key..' must name an answer');return value
end
local function base(n,w,h,t)
 return H.rect(n,1,1,w-2,h-2,t.surface,20,{stroke=t.border,stroke_width=1})
end
local function connect_labels(p,bind,keys)for _,key in ipairs(keys)do bind(p[key],function(v)return v[key]end)end end
local function connect_background(p,bind)
 bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end)
end
local function answer_geometry(w,h,size,quiz)
 local top=h*(quiz and .35 or .36);local gap=8;local rh=(h*(quiz and .39 or .43)-gap*(size-1))/size
 return top,rh,gap,w-36
end
local function answer_nodes(n,w,h,t,initial,defaults,quiz)
 local a=U.records(initial.answers,'answers',defaults,2,4);local top,rh,gap,rw=answer_geometry(w,h,#a,quiz);local out={}
 for i,item in ipairs(a)do
  local q={root=n:group{x=18,y=top+(i-1)*(rh+gap),width=rw,height=rh}}
  q.background=H.rect(q.root,0,0,rw,rh,t.surface_alt,8,{stroke=t.border,stroke_width=1})
  q.track=q.background;q.fill=H.rect(q.root,0,0,0,rh,t.accent,8)
  q.mark=q.root:ellipse{x=10,y=(rh-18)/2,width=18,height=18,fill=t.surface}
  q.letter=U.label(q.root,t);q.label=U.label(q.root,t)
  if not quiz then q.votes=U.label(q.root,t);q.percent=U.label(q.root,t)end
  out[item.id]=q
 end
 return out
end
local function connect_answers(p,bind,quiz)
 for id,q in pairs(p.answers)do
  bind(q.background,function(v)return{fill=v.answers[id].background,stroke=v.answers[id].stroke}end)
  bind(q.fill,function(v)return{width=v.answers[id].width,fill=v.answers[id].fill}end)
  bind(q.mark,function(v)return{fill=v.answers[id].mark}end)
  for _,key in ipairs(quiz and {'letter','label'}or {'letter','label','votes','percent'})do bind(q[key],function(v)return v.answers[id][key]end)end
 end
end
H.named('story_poll',function(parent,o,t)
 return U.build(parent,o,t,520,340,280,240,function(s,ctx,w,h,initial)
  local p=palette(s,t);local a=answers(s,initial,answersDefault);local chosen=selected(s.selected,a,'selected');local shown=opacity(s)
  local v={palette=p,answers={}};local top,rh,gap,rw=answer_geometry(w,h,#a,false);local total=0;local counts={}
  for i,item in ipairs(a)do counts[i]=count(item.votes,'votes');total=total+counts[i]end
  v.eyebrow=text(s,t,'THE COMMUNITY DECIDES',20,16,w-40,20,.65,p.accent,700)
  v.question=text(s,t,U.string(s.question,'question','What should we make next?'),20,h*.14,w-40,h*.16,1.35,p.ink,700,'left',2)
  v.total=text(s,t,number(total)..' votes',20,h*.85,w*.5-20,h*.09,.8,p.muted,500,'left',1,true)
  v.status=text(s,t,chosen=='' and 'Choose your answer' or 'Your vote is in',w*.5,h*.85,w*.5-20,h*.09,.72,p.accent,600,'right')
  for i,item in ipairs(a)do local ratio=total==0 and 0 or counts[i]/total;local active=item.id==chosen
   v.answers[item.id]={background=p.alt,stroke=active and p.accent or p.border,fill=tint(p.accent),width=rw*ratio*shown,mark=active and p.accent or p.surface,
    letter=text(s,t,string.char(64+i),10,(rh-18)/2,18,18,.65,active and p.surface or p.muted,700,'center'),
    label=text(s,t,U.string(item.label,'answer label',item.id),38,0,rw*.48-38,rh,.9,p.ink,600),
    votes=text(s,t,number(counts[i]),rw*.48,0,rw*.25-6,rh,.75,p.muted,500,'right',1,true),
    percent=text(s,t,('%.1f%%'):format(ratio*100),rw*.74,0,rw*.26-12,rh,.85,p.ink,700,'right',1,true)}
   v.answers[item.id].percent.opacity=shown
  end
  return v
 end,function(n,w,h,initial)
  local p={background=base(n,w,h,t)}
  for _,key in ipairs{'eyebrow','question','total','status'}do p[key]=U.label(n,t)end
  p.answers=answer_nodes(n,w,h,t,initial,answersDefault,false);return p
 end,function(p,bind)
  connect_background(p,bind);connect_labels(p,bind,{'eyebrow','question','total','status'});connect_answers(p,bind,false)
 end)
end)
H.named('quiz_sticker',function(parent,o,t)
 return U.build(parent,o,t,520,360,280,280,function(s,ctx,w,h,initial)
  local p=palette(s,t);local a=answers(s,initial,quizDefault);local chosen=selected(s.selected,a,'selected')
  local right=selected(s.correct,a,'correct',a[2].id);assert(right~='','correct must name an answer')
  local shown=opacity(s);local v={palette=p,answers={}};local top,rh,gap,rw=answer_geometry(w,h,#a,true)
  v.eyebrow=text(s,t,'A QUICK KNOWLEDGE CHECK',20,16,w-40,20,.65,p.accent,700)
  v.question=text(s,t,U.string(s.question,'question','What makes an idea worth sharing?'),20,h*.13,w-40,h*.16,1.3,p.ink,700,'left',2)
  local correctLetter='';for i,item in ipairs(a)do if item.id==right then correctLetter=string.char(64+i)end end
  local result=chosen=='' and 'The answer is '..correctLetter or chosen==right and 'Correct answer' or 'Try again · correct answer '..correctLetter
  v.result={opacity=shown};v.result_label=text(s,t,result,0,0,w-40,h*.065,.85,chosen==right and p.success or p.accent,700)
  v.explanation=text(s,t,U.string(s.explanation,'explanation','Clarity gives a useful thought room to land.'),0,h*.075,w-40,h*.11,.8,p.muted,500,'left',2)
  for i,item in ipairs(a)do local active=item.id==chosen;local resolved=shown>0 and item.id==right;local wrong=shown>0 and active and chosen~=right
   local accent=resolved and p.success or wrong and p.error or p.accent
   v.answers[item.id]={background=p.alt,stroke=(active or resolved)and accent or p.border,fill=tint(accent),width=rw*shown*((resolved or wrong)and 1 or 0),mark=(active or resolved)and accent or p.surface,
    letter=text(s,t,string.char(64+i),10,(rh-18)/2,18,18,.65,(active or resolved)and p.surface or p.muted,700,'center'),
    label=text(s,t,U.string(item.label,'answer label',item.id),38,0,rw-50,rh,.9,p.ink,600)}
  end
  return v
 end,function(n,w,h,initial)
  local p={background=base(n,w,h,t)};p.eyebrow=U.label(n,t);p.question=U.label(n,t);p.answers=answer_nodes(n,w,h,t,initial,quizDefault,true)
  p.result=n:group{x=20,y=h*.79,width=w-40,height=h*.19};p.result_label=U.label(p.result,t);p.explanation=U.label(p.result,t);return p
 end,function(p,bind)
  connect_background(p,bind);connect_labels(p,bind,{'eyebrow','question','result_label','explanation'});connect_answers(p,bind,true)
  bind(p.result,function(v)return v.result end)
 end)
end)
H.named('question_sticker',function(parent,o,t)
 return U.build(parent,o,t,520,340,280,240,function(s,ctx,w,h)
  local p=palette(s,t);local shown=opacity(s);local v={palette=p,reveal=shown}
  v.eyebrow=text(s,t,'ASK ME ANYTHING',22,16,w-44,20,.7,p.accent,700)
  v.prompt=text(s,t,U.string(s.prompt,'prompt','What would you love to know?'),22,h*.15,w-44,h*.19,1.4,p.ink,700,'left',2)
  v.hint=text(s,t,'A little curiosity goes a long way.',22,h*.87,w-44,h*.08,.72,p.muted)
  v.response=text(s,t,U.string(s.response,'response','The best ideas begin with a good question.'),18,h*.05,w-80,h*.22,1.05,p.ink,600,'left',3)
  v.author=text(s,t,U.string(s.author,'author','Alex Morgan'),18,h*.285,w-80,h*.065,.75,p.accent,700)
  return v
 end,function(n,w,h,initial)
  local p={background=base(n,w,h,t)};p.eyebrow=U.label(n,t);p.prompt=U.label(n,t)
  p.response_panel=n:group{x=22,y=h*.41,width=w-44,height=h*.39}
  p.response_background=H.rect(p.response_panel,0,0,w-44,h*.39,t.surface_alt,12)
  p.response_rule=H.rect(p.response_panel,0,12,3,h*.39-24,t.accent,1.5)
  p.response=U.label(p.response_panel,t);p.author=U.label(p.response_panel,t);p.hint=U.label(n,t);return p
 end,function(p,bind)
  connect_background(p,bind);connect_labels(p,bind,{'eyebrow','prompt','response','author','hint'})
  bind(p.response_panel,function(v)return{opacity=v.reveal}end)
  bind(p.response_background,function(v)return{fill=v.palette.alt}end);bind(p.response_rule,function(v)return{fill=v.palette.accent}end)
 end)
end)
H.named('emoji_slider',function(parent,o,t)
 return U.build(parent,o,t,520,300,280,240,function(s,ctx,w,h)
  local p=palette(s,t);local value=U.number(s.value,'value',.65,0,1);local average=s.average
  if average~=nil and average~=false then average=U.number(average,'average',nil,0,1)end
  local v={palette=p,value_number=value,average_number=average};local face=44;local range=w-88
  v.eyebrow=text(s,t,'A FEELING, ON A SCALE',22,16,w-44,20,.65,p.accent,700)
  v.prompt=text(s,t,U.string(s.prompt,'prompt','How much do you love this idea?'),22,h*.16,w-44,h*.19,1.3,p.ink,700,'left',2)
  v.face={x=44+range*value-face/2};v.fill={width=range*value,fill=p.accent}
  v.average={x=44+range*(average or 0),opacity=average~=nil and average~=false and 1 or 0,fill=p.ink}
  v.value=text(s,t,percentage(value),22,h*.75,w-44,h*.10,1.15,p.ink,700,'center',1,true)
  v.average_label=text(s,t,average~=nil and average~=false and ('Community average '..percentage(average))or 'Make it your own',22,h*.88,w-44,h*.065,.7,p.muted,500,'center',1,true)
  v.mouth={data=('M 12 26 Q 22 %g 32 26'):format(26+12*value),stroke=p.surface}
  return v
 end,function(n,w,h,initial)
  local p={background=base(n,w,h,t)};p.eyebrow=U.label(n,t);p.prompt=U.label(n,t)
  p.track=H.rect(n,44,h*.57-4,w-88,8,t.surface_alt,4);p.fill=H.rect(n,44,h*.57-4,0,8,t.accent,4)
  p.average=H.rect(n,0,h*.57-15,2,30,t.foreground,1)
  p.face=n:group{x=0,y=h*.57-22,width=44,height=44}
  p.face_background=p.face:ellipse{width=44,height=44,fill=t.accent}
  p.left_eye=p.face:ellipse{x=13,y=15,width=4,height=5,fill=t.surface};p.right_eye=p.face:ellipse{x=27,y=15,width=4,height=5,fill=t.surface}
  p.mouth=p.face:path{data='M 12 26 Q 22 34 32 26',fill='#00000000',stroke=t.surface,stroke_width=2.5,stroke_cap='round'}
  p.value=U.label(n,t);p.average_label=U.label(n,t);return p
 end,function(p,bind)
  connect_background(p,bind);connect_labels(p,bind,{'eyebrow','prompt','value','average_label'})
  for _,key in ipairs{'face','fill','average','mouth'}do bind(p[key],function(v)return v[key]end)end
  bind(p.track,function(v)return{fill=v.palette.alt}end);bind(p.face_background,function(v)return{fill=v.palette.accent}end)
  bind(p.left_eye,function(v)return{fill=v.palette.surface}end);bind(p.right_eye,function(v)return{fill=v.palette.surface}end)
 end)
end)
local units={'days','hours','minutes','seconds'}
H.named('countdown_sticker',function(parent,o,t)
 return U.build(parent,o,t,560,300,320,220,function(s,ctx,w,h)
  local p=palette(s,t);local remaining=U.integer(s.remaining_seconds,'remaining_seconds',90061,0,999999999)
  local values={math.floor(remaining/86400),math.floor(remaining/3600)%24,math.floor(remaining/60)%60,remaining%60}
  local v={palette=p,units={}};local tw=(w-56)/4
  v.eyebrow=text(s,t,'SOMETHING GOOD IS COMING',22,16,w-44,20,.65,p.accent,700)
  v.title=text(s,t,U.string(s.title,'title','The next chapter starts soon'),22,h*.17,w-44,h*.16,1.3,p.ink,700,'left',2)
  v.status=text(s,t,remaining==0 and U.string(s.expired_label,'expired_label','It’s time!')or U.string(s.active_label,'active_label','Save the moment'),22,h*.84,w-44,h*.10,.85,p.accent,600,'center')
  -- Validate hidden labels too, so expired patches cannot conceal malformed text.
  U.string(s.expired_label,'expired_label','It’s time!');U.string(s.active_label,'active_label','Save the moment')
  for i,key in ipairs(units)do
   v.units[key]={value=text(s,t,('%02d'):format(values[i]),0,h*.035,tw,h*.20,2,p.ink,700,'center',1,true),
    label=text(s,t,key:upper(),0,h*.245,tw,h*.065,.58,p.muted,600,'center',1,true)}
  end
  return v
 end,function(n,w,h,initial)
  local p={background=base(n,w,h,t),units={}};p.eyebrow=U.label(n,t);p.title=U.label(n,t);local tw=(w-56)/4
  for i,key in ipairs(units)do local q={root=n:group{x=22+(i-1)*(tw+4),y=h*.43,width=tw,height=h*.34}}
   q.background=H.rect(q.root,0,0,tw,h*.34,t.surface_alt,12);q.value=U.label(q.root,t);q.label=U.label(q.root,t);p.units[key]=q
  end
  p.status=U.label(n,t);return p
 end,function(p,bind)
  connect_background(p,bind);connect_labels(p,bind,{'eyebrow','title','status'})
  for key,q in pairs(p.units)do bind(q.background,function(v)return{fill=v.palette.alt}end)
   bind(q.value,function(v)return v.units[key].value end);bind(q.label,function(v)return v.units[key].label end)
  end
 end)
end)
end
