
return function(M,H,UI)
local U,ease,mix=UI.U,UI.ease,UI.mix
local pi,sin=math.pi,math.sin
local colors={'#FBB48E','#AB9CFF','#79DCDC','#F6CA69','#F88DA4','#A5BEF9','#AFDA87','#E7A8F6'}
local function prefix(s,n)
  return s:sub(1,(utf8.offset(s,n+1) or #s+1)-1)
end
local function content(s,v,defaults,title,limit)
  v.title=U.string(s.title,'title',title)
  local items=U.array(s.items==nil and defaults or s.items,'items',2,limit)
  v.items={}
  for i,item in ipairs(items) do
    if type(item)=='string' then item={label=item} end
    assert(type(item)=='table','expected a label or item record')
    local name=U.string(item.label,'label')
    assert(name:find('%S'),'item label cannot be blank')
    local first,last=name:match('^%s*(%S+).-%s+(%S+)%s*$')
    local initials=first and prefix(first,1)..prefix(last,1) or prefix(name,1)
    v.items[i]={label=name,detail=U.string(item.detail,'detail'),meta=U.string(item.meta,'meta'),
      initials=initials:upper(),color=U.color(item.color,colors[i])}
  end
end
local function pulse(p,at)
  return ease(p,at-.035,at)-ease(p,at,at+.038)
end
local function frame(g,t,x,y,w,h)
  g:rect('shadow',x,y+8,w,h,t.shadow,24,{opacity=.46})
  g:rect('panel',x,y,w,h,t.surface,24,{stroke=t.border,stroke_width=1})
end
local function tone(v) return {fill=v.accent} end
local function accent(v) return {stroke=v.accent} end
local function text(g,key,x,y,w,h,size,color,weight,get,align)
  g:text(key,'',x,y,w,h,size,color,{text_align=align or 'left',font_weight=weight},
    function(v) return {text=get(v)} end)
end
local function avatar(g,key,item,x,y,r,t)
  g:circle(key..'_disc',x,y,r,item.color)
  g:text(key..'_initials',item.initials,x-r,y-r,2*r,2*r,math.floor(r*.76),'#172236')
end

local contacts={
  {label='Mina Park',detail='mina@studio.test'},
  {label='Marin Lee',detail='marin@studio.test'},
  {label='Maya Hill',detail='maya@studio.test'},
  {label='Marco Silva',detail='marco@studio.test'},
  {label='Marie Chen',detail='marie@studio.test'},
}
H.named('token_input',UI.builder(740,436,
  {title=true,items=true,selected=true,pick=true,query=true,remove=true},
  function(s,v,t)
    content(s,v,contacts,'Invite teammates',8)
    local n=#v.items
    local selected=U.array(s.selected==nil and {1} or s.selected,'selected',0,2)
    local slots={}
    for pos,index in ipairs(selected) do
      U.integer(index,'selected',nil,1,n)
      assert(not slots[index],'duplicate token')
      slots[index]=pos
    end
    local pick=1
    while slots[pick] do pick=pick+1 end
    v.pick=U.integer(s.pick,'pick',pick,1,n)
    assert(not slots[v.pick],'pick must be an unselected item')
    local picked=v.items[v.pick]
    local query=U.string(s.query,'query',prefix(picked.label,3))
    local function matches(item,q)
      q=q:lower()
      return item.label:lower():find(q,1,true) or item.detail:lower():find(q,1,true)
    end
    assert(#query>0 and utf8.len(query)<=32 and matches(picked,query),'query must match the picked item')
    v.remove=U.integer(s.remove,'remove',selected[1] or 0,0,n)
    assert(v.remove==0 or slots[v.remove] or v.remove==v.pick,'remove must identify a displayed token')
    local p=v.p
    local count=math.floor(utf8.len(query)*ease(p,.06,.32)+.5)
    local typed=prefix(query,count)
    local candidates={}
    for i,item in ipairs(v.items) do
      if not slots[i] and matches(item,typed) then
        candidates[#candidates+1]=i
        if i==v.pick then v.active=#candidates end
      end
    end
    -- Keep a late match within the three-row viewport as earlier results filter out.
    local skip=math.max(0,v.active-3)
    v.active=v.active-skip
    v.rows={}
    for pos=1,3 do
      local index=candidates[skip+pos]
      if index then v.rows[index]=pos end
    end
    v.menuHeight=23+64*math.min(3,#candidates)
    v.menu=ease(p,.07,.16)-ease(p,.51,.59)
    v.add=ease(p,.51,.62)
    v.drop=v.remove~=0 and ease(p,.795,.90) or 0
    v.query=typed
    v.queryX=60+#selected*187
    local metrics=M.text.measure_text(typed,{font_family=s.font_family or t.font_family,font_size=20,
      font_weight=500,width=10000,wrap='none'})
    v.caret=mix(math.min(672,v.queryX+metrics.width),v.queryX+187,v.add)-187*v.drop
    slots[v.pick]=#selected+1
    v.slots=slots
    v.close=54+187*((slots[v.remove] or 1)-1)+156
  end,
  function(g,t,first)
    frame(g,t,14,14,712,402)
    UI.icon(g,'invite','users-round',57,55,27,t.accent,accent)
    text(g,'title',84,30,540,50,25,t.foreground,700,function(v)return v.title end)
    UI.icon(g,'close','x',682,55,23,t.muted)
    g:rect('field',42,95,656,66,t.background,14,{stroke=t.accent,stroke_width=2},accent)
    for i,item in ipairs(first.items) do
      local chip=g:group('chip_'..i,{y=106},function(v)
        local slot=v.slots[i] or 1
        local reveal=i==v.pick and v.add or (v.slots[i] and 1 or 0)
        local close=i==v.remove and v.drop or 0
        local gap=slot>(v.slots[v.remove] or 4) and v.drop or 0
        return {x=54+187*(slot-1-gap),opacity=reveal*(1-close),y=106+7*(1-reveal)-9*close}
      end)
      chip:rect('pill_'..i,0,0,177,44,t.surface_alt,22)
      avatar(chip,'chip_avatar_'..i,item,23,22,17,t)
      text(chip,'chip_label_'..i,49,3,91,38,16,t.foreground,600,function()return item.label end)
      UI.icon(chip,'remove_'..i,'x',156,22,17,t.muted,function(v)
        return {stroke=i==v.remove and v.p>.73 and v.p<.86 and v.accent or t.muted}
      end)
    end
    g:text('query','',first.queryX,106,680-first.queryX,44,20,t.foreground,
      {text_align='left',font_weight=500},function(v)return {text=v.query,opacity=1-v.add}end)
    g:rect('caret',first.caret,115,2,26,t.accent,1,nil,function(v)
      return {x=v.caret,fill=v.accent,opacity=.55+.45*math.cos(v.p*pi*13)^2}
    end)
    g:text('access_heading','Access level',42,192,280,32,20,t.foreground,{text_align='left',font_weight=600})
    g:text('access_info','Can make changes to this project',42,222,426,30,17,t.muted,{text_align='left',font_weight=400})
    g:rect('role',524,198,174,47,t.surface_alt,12)
    g:text('role_label','Can edit',540,198,103,47,17,t.foreground,{font_weight=600})
    UI.icon(g,'role_arrow','chevron-down',669,222,19,t.foreground)
    g:rect('rule',42,289,656,1,t.border,0)
    UI.icon(g,'link','link-2',58,353,24,t.muted)
    g:text('copy','Copy link',82,328,215,50,18,t.foreground,{text_align='left',font_weight=600})
    g:rect('submit',514,325,184,56,t.accent,14,nil,tone)
    UI.icon(g,'mail','send',548,353,20,t.background)
    g:text('submit_text','Send invite',565,325,118,56,17,t.background,{font_weight=700})
    local menu=g:group('suggestions',{x=42},function(v)
      return {y=172-10*(1-v.menu),opacity=v.menu}
    end)
    menu:rect('menu_shadow',0,7,656,206,t.shadow,16,nil,function(v)return {height=v.menuHeight,opacity=.45}end)
    menu:rect('menu_body',0,0,656,206,t.surface_alt,16,{stroke=t.border,stroke_width=1},
      function(v)return {height=v.menuHeight}end)
    menu:rect('highlight',8,8,640,62,t.accent,10,nil,function(v)
      return {fill=v.accent,y=8+64*(v.active-1),opacity=.08+.16*ease(v.p,.33,.48)}
    end)
    for i,item in ipairs(first.items) do
      local suggestion=menu:group('suggestion_'..i,nil,function(v)
        return {y=7+64*((v.rows[i] or 1)-1),opacity=v.rows[i] and 1 or 0}
      end)
      avatar(suggestion,'choice_avatar_'..i,item,43,32,21,t)
      text(suggestion,'choice_label_'..i,79,1,210,62,19,t.foreground,600,function()return item.label end)
      text(suggestion,'detail_'..i,297,1,294,62,17,t.muted,500,function()return item.detail end)
      UI.icon(suggestion,'choose_'..i,'corner-down-left',616,32,21,t.accent,
        function(v)return {opacity=i==v.pick and 1 or 0,stroke=v.accent}end)
    end
    UI.pointer(g,'cursor',function(v)
      local move=ease(v.p,.29,.47)
      local back=ease(v.p,.59,.77)
      return {x=mix(531-256*move,v.close,back),y=mix(mix(375,214+64*(v.active-1),move),128,back),
        press=pulse(v.p,.5)+pulse(v.p,.79),opacity=ease(v.p,.26,.33)*(1-ease(v.p,.80,.91))*
        (v.remove==0 and 1-back or 1)}
    end)
  end,{'items','selected'}))

local songs={
  {label='Underpass',detail='Loft District',meta='3:48',color='#7EE3CD'},
  {label='Soft Focus',detail='Mira Sol',meta='4:12',color='#FC9575'},
  {label='Long Weekend',detail='Hillside Club',meta='2:51',color='#ACC7FD'},
  {label='After the Rain',detail='The Moonlit',meta='3:24',color='#BEACFB'},
  {label='Orbit',detail='Soft Signal',meta='5:06',color='#F3CB76'},
}
local function rowTop(i) return 81+69*(i-1) end
H.named('reorderable_list',UI.builder(696,460,
  {title=true,items=true,from_index=true,to_index=true},
  function(s,v,t)
    content(s,v,songs,'Play queue',5)
    local n=#v.items
    v.from=U.integer(s.from_index,'from_index',math.min(4,n),1,n)
    v.to=U.integer(s.to_index,'to_index',1,1,n)
    local p=v.p
    local travel=ease(p,.22,.74)
    local direction=v.to>v.from and 1 or -1
    local distance=math.abs(v.to-v.from)
    v.lift=ease(p,.13,.23)-ease(p,.76,.86)
    v.y=rowTop(mix(v.from,v.to,travel))
    v.x=36+12*v.lift+7*sin(pi*travel)
    v.gap=rowTop(v.from+direction*math.floor(travel*distance+.5))
    v.rows={}
    for i=1,n do
      local index=i
      local delta=(i-v.from)*direction
      if i==v.from then
        index=mix(v.from,v.to,travel)
      elseif delta>0 and delta<=distance then
        -- A neighboring row yields as the dragged center crosses its midpoint.
        local u=ease(travel*distance-delta+.5,-.34,.39)
        index=i-direction*(u+.085*sin(u*pi*1.8)*u*(1-u)*4)
      end
      v.rows[i]=rowTop(index)
    end
  end,
  function(g,t,first)
    local n=#first.items
    local top=(5-n)*34.5
    local list=g:group('list',{y=top})
    frame(list,t,16,12,664,435-2*top)
    UI.icon(list,'playlist','list-music',57,49,27,t.accent,accent)
    text(list,'title',85,25,400,48,25,t.foreground,700,function(v)return v.title end)
    list:text('count',n..' tracks',490,25,121,48,17,t.muted,{text_align='right',font_weight=500})
    UI.icon(list,'more','ellipsis',641,49,25,t.muted)
    local gap=list:group('insertion',nil,function(v)
      return {x=36,y=v.gap,opacity=v.lift}
    end)
    gap:rect('space',0,0,624,64,t.background,11)
    gap:rect('indicator',8,31,608,3,t.accent,1.5,nil,tone)
    gap:circle('anchor',9,32.5,5.5,t.accent,nil,tone)

    local function track(row,i,suffix)
      local function item(v) return v.items[i or v.from] end
      local function sleeve(v)return {fill=item(v).color}end
      if not i then
        row:rect('lift_shadow',0,7,624,65,t.shadow,12,nil,function(v)return {opacity=.6*v.lift}end)
      end
      row:rect('surface_'..suffix,0,0,624,64,t.surface_alt,12,{stroke=t.surface_alt,stroke_width=2},
        not i and function(v)return {stroke=v.accent}end or nil)
      row:rect('cover_'..suffix,11,8,48,48,t.accent,7,nil,sleeve)
      row:circle('vinyl_'..suffix,35,32,19,'#192034')
      row:circle('groove_'..suffix,35,32,14,nil,{stroke='#586276',stroke_width=1})
      row:circle('disc_'..suffix,35,32,8,t.accent,nil,sleeve)
      row:circle('hole_'..suffix,35,32,2,'#192034')
      text(row,'track_'..suffix,78,3,360,31,19,t.foreground,650,function(v)return item(v).label end)
      text(row,'artist_'..suffix,78,31,360,27,16,t.muted,450,function(v)return item(v).detail end)
      text(row,'time_'..suffix,446,0,84,64,17,t.muted,500,function(v)return item(v).meta end,'right')
      UI.icon(row,'grip_'..suffix,'grip-vertical',590,32,23,t.muted,
        not i and function(v)return {stroke=v.accent}end or nil)
    end
    for i=1,n do
      local row=list:group('row_'..i,{x=36},function(v)
        return {y=v.rows[i],opacity=i==v.from and v.lift>0 and 0 or 1}
      end)
      track(row,i,i)
    end
    -- A separate front layer avoids reparenting when the active item changes.
    local drag=list:group('dragged',nil,function(v)
      return {x=v.x,y=v.y,opacity=v.lift>0 and 1 or 0}
    end)
    track(drag,nil,'lifted')
    UI.pointer(list,'cursor',function(v)
      local entry=ease(v.p,.01,.14)
      local release=ease(v.p,.82,.96)
      return {x=v.x+590-101*(1-entry)-60*release,y=v.y+32+24*(1-entry)+24*release,
        press=v.lift,opacity=entry*(1-release)}
    end)
  end,{'items'}))

local messages={
  {label='Nia Brooks',detail='Here are the final cover options',meta='10:42',color='#F9C777'},
  {label='Studio North',detail='Invoice paid for November',meta='09:58',color='#A098FF'},
  {label='Tao Lin',detail='A new cut of the trailer is ready',meta='09:16',color='#7FDFCC'},
  {label='Alex Fischer',detail='Let’s move the review to Friday',meta='08:25',color='#FF9E89'},
}
local actions={'archive','pin','delete'}
local names={archive='Archive',pin='Pin',delete='Delete'}
local done={archive='Message archived',pin='Message pinned',delete='Message deleted'}
H.named('swipe_actions',UI.builder(730,478,
  {title=true,items=true,row=true,action=true,undo=true},
  function(s,v,t)
    content(s,v,messages,'Inbox',4)
    v.row=U.integer(s.row,'row',2,1,#v.items)
    v.action=U.string(s.action,'action','archive')
    assert(done[v.action],'action must be archive, pin or delete')
    v.undo=U.boolean(s.undo,'undo',true)
    local p=v.p
    v.drag=ease(p,.105,.315)
    local commit=ease(p,.47,.60)
    local restore=v.undo and ease(p,.88,.99) or 0
    local settle=ease(p,.57,.68)-(v.undo and ease(p,.80,.89) or 0)
    v.tray=v.drag*(1-commit)
    v.toast=ease(p,.60,.70)-(v.undo and ease(p,.805,.89) or 0)
    v.dismiss=v.action=='pin' and 0 or commit-restore
    v.shift=-300*v.tray-675*v.dismiss
    v.collapse=v.action=='pin' and 0 or settle
    v.rows={}
    for i=1,#v.items do
      local y=(i-1)*74
      if v.action=='pin' then
        if i==v.row then y=y*(1-settle)
        elseif i<v.row then y=y+74*settle end
      elseif i>v.row then y=y-74*settle end
      v.rows[i]=y
    end
  end,
  function(g,t,first)
    local n=#first.items
    local top=(4-n)*37
    local inbox=g:group('inbox',{y=top})
    local h=86+n*74
    inbox:rect('shadow',15,20,700,h,t.shadow,23,{opacity=.5},
      function(v)return {height=h-74*v.collapse}end)
    inbox:rect('panel',15,12,700,h,t.surface,23,{stroke=t.border,stroke_width=1},
      function(v)return {height=h-74*v.collapse}end)
    UI.icon(inbox,'mail','inbox',57,47,27,t.accent,accent)
    text(inbox,'title',84,24,412,46,25,t.foreground,700,function(v)return v.title end)
    text(inbox,'count',494,27,95,40,16,t.muted,500,function(v)
      local num=n-math.floor(v.collapse+.5)
      return num==1 and '1 new' or num..' new'
    end,'right')
    UI.icon(inbox,'search','search',629,47,22,t.muted)
    UI.icon(inbox,'menu','ellipsis',675,47,24,t.muted)
    local feed=inbox:clip('feed',31,80,668,n*74)
    local tray=feed:group('tray',nil,function(v)
      return {y=(v.row-1)*74,opacity=v.tray,x=72*(1-v.tray)}
    end)
    local colorsByAction={archive=t.accent,pin=t.warning,delete=t.error}
    for j,key in ipairs(actions) do
      local x=379+(j-1)*98
      local button=tray:group(key,{x=x+46,y=34},function(v)
        return {scale=1-(v.action==key and .12*pulse(v.p,.475) or 0)}
      end)
      button:rect(key..'_face',-46,-33,92,66,colorsByAction[key],12,nil,key=='archive' and tone or nil)
      UI.icon(button,key..'_symbol',key=='delete' and 'trash' or key,0,-10,23,t.background)
      button:text(key..'_title',names[key],-45,4,90,24,15,t.background,{font_weight=600})
    end
    for i,item in ipairs(first.items) do
      local message=feed:group('message_'..i,nil,function(v)
        local active=v.row==i
        return {x=active and v.shift or 0,y=v.rows[i],opacity=active and 1-v.dismiss^4 or 1}
      end)
      message:rect('surface_'..i,1,1,666,66,t.surface_alt,12)
      avatar(message,'sender_'..i,item,38,34,23,t)
      message:circle('unread_'..i,56,51,6,t.accent,{stroke=t.surface_alt,stroke_width=2},tone)
      -- Let the avatar slide off the edge, then keep the message readable
      -- in the remaining strip until the user commits to an action.
      local copy=message:clip('copy_'..i,80,0,476,68,nil,function(v)
        local reveal=v.row==i and v.tray or 0
        return {x=80+236*reveal,width=476-144*reveal}
      end)
      text(copy,'name_'..i,0,4,386,30,19,t.foreground,650,function()return item.label end)
      text(copy,'subject_'..i,0,32,476,28,16,t.muted,450,function()return item.detail end)
      message:text('time_'..i,'',535,5,111,30,16,t.muted,{font_weight=500,text_align='right'},function(v)
        return {text=item.meta,opacity=v.row==i and 1-ease(v.tray,0,.45) or 1}
      end)
      UI.icon(message,'pinned_'..i,'pin',633,46,17,t.accent,function(v)
        local pinned=v.action=='pin' and v.row==i
        return {stroke=v.accent,opacity=pinned and (1-ease(v.p,.80,.9)*(v.undo and 1 or 0))*ease(v.p,.52,.64) or 0}
      end)
    end
    local toast=inbox:group('toast',nil,function(v)
      return {x=148,y=h+24-74*v.collapse+14*(1-v.toast),opacity=v.toast}
    end)
    toast:rect('toast_body',0,0,434,58,t.surface_alt,15,{stroke=t.border,stroke_width=1})
    UI.icon(toast,'confirmation','circle-check',33,29,25,t.accent,accent)
    text(toast,'status',58,7,240,44,18,t.foreground,550,function(v)return done[v.action] end)
    local undo=toast:group('undo',nil,function(v)return {opacity=v.undo and 1 or 0}end)
    UI.icon(undo,'undo_icon','undo-2',331,29,21,t.accent,accent)
    undo:text('undo_label','Undo',343,7,77,44,18,t.accent,nil,function(v)return {color=v.accent}end)
    UI.pointer(inbox,'cursor',function(v)
      local p=v.p
      local destination=v.action=='archive' and 456 or (v.action=='pin' and 554 or 652)
      local tap=ease(p,.315,.45)
      local restore=v.undo and ease(p,.535,.77) or 0
      local finish=v.undo and .81 or .53
      local y=114+(v.row-1)*74
      local ty=h+53-(v.action=='pin' and 0 or 74)
      return {x=mix(mix(594-300*v.drag,destination,tap),524,restore),
        y=mix(y,ty,restore),press=ease(p,.07,.115)-ease(p,.29,.325)+pulse(p,.475)+pulse(p,.8),
        opacity=ease(p,0,.07)*(1-ease(p,finish,finish+.08))}
    end)
  end,{'items'}))
end
