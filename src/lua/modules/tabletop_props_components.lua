
return function(M,H)
local P=require('layercake.motion_props_helpers')(M,H)
local common={x=true,y=true,width=true,height=true,opacity=true,name=true,font_size=true,font_family=true,font_weight=true,
 at=true,duration=true,progress=true,title=true}
local function options(s,allowed)
 for key in pairs(s)do assert(common[key] or allowed[key],'unsupported tabletop option: '..tostring(key))end
end
local handOptions={cards=true,actions=true,card_width=true,card_height=true,spread=true,arc=true,deck_x=true,deck_y=true,remove_x=true,remove_y=true,
 thickness=true,face_color=true,back_color=true,red_color=true,black_color=true,edge_color=true,shadow_color=true,back_pattern_color=true,caption=true}
local function id(value,label)
 value=P.string(value,label);assert(#value>0 and #value<=128 and not value:find('[%c]'),label..' must be a nonempty ID up to 128 bytes');return value
end
local function one(value,label,values,default)
 value=P.string(value,label,default);assert(values[value],label..' is unsupported');return value
end
local function copy(a)local b={};for k,v in pairs(a)do b[k]=type(v)=='table' and copy(v) or v end;return b end
local function path(n)return n:path{fill='#00000000',stroke_width=0}end
local function label(value,x,y,w,h,s,t,px,color,align)
 return P.text(value,x,y,w,h,t,{font_family=s.font_family or t.font_family,font_size=s.font_size or px,font_weight=s.font_weight or 600,color=color or t.foreground,align=align or 'left'})
end
local function cardIndex(value,x,y,w,h,s,t,px,color)
 local family,weight=s.font_family or t.font_family,s.font_weight or 600
 -- Unlike a UI label, a miniature card index must shrink with its card and
 -- must never replace a two-digit rank with an ellipsis.
 local fit=M.text.fit_text(value,{width=w,height=h,font_family=family,font_weight=weight,
  min_font_size=1,max_font_size=s.font_size or math.max(1,px),wrap='none',max_lines=1})
 return {text=value,x=x,y=y,width=w,height=h,font_family=family,font_weight=weight,font_size=fit.font_size,
  color=color,text_align='center',vertical_align='center',wrap='none'}
end
local suits={hearts=true,diamonds=true,clubs=true,spades=true}
local ranks={A=true,['2']=true,['3']=true,['4']=true,['5']=true,['6']=true,['7']=true,['8']=true,['9']=true,['10']=true,J=true,Q=true,K=true}
local suitPaths={
 hearts='M 12 22 C 8 18 1 13 1 7 C 1 0 9 -1 12 5 C 15 -1 23 0 23 7 C 23 13 16 18 12 22 Z',
 diamonds='M 12 0 L 22 12 L 12 24 L 2 12 Z',
 spades='M 12 0 C 8 5 1 10 1 15 C 1 21 8 23 11 17 L 8 24 H 16 L 13 17 C 16 23 23 21 23 15 C 23 10 16 5 12 0 Z',
 clubs='M 12 0 C 5 0 4 8 9 11 C 1 6 -2 17 4 20 C 7 22 10 20 11 17 L 8 24 H 16 L 13 17 C 14 20 17 22 20 20 C 26 17 23 6 15 11 C 20 8 19 0 12 0 Z',
}
local defaultCards={{id='ace',rank='A',suit='spades'},{id='king',rank='K',suit='hearts'},{id='queen',rank='Q',suit='clubs'},{id='jack',rank='J',suit='diamonds'},{id='ten',rank='10',suit='spades'}}
local function cardsOf(s)
 local cards=P.records(s.cards,'cards',defaultCards,0,12);local out,by={},{}
 for i,a in ipairs(cards)do
  local card={id=id(a.id,'card ID'),rank=one(a.rank,'card rank',ranks,'A'),suit=one(a.suit,'card suit',suits,'spades'),
   face_up=P.boolean(a.face_up,'face_up',false),dealt=P.boolean(a.dealt,'dealt',false),face_content=a.face_content,
   face_color=a.face_color,back_color=a.back_color,color=a.color}
  assert(a.face_content==nil or type(a.face_content)=='function','face_content must be a callback')
  for _,k in ipairs{'face_color','back_color','color'}do if a[k]~=nil then P.color(a[k])end end
  out[i]=card;by[card.id]=card
 end;return out,by
end
local function defaultActions(cards,duration,w)
 local out={};local deals,flips={},{}
 for _,card in ipairs(cards)do if not card.dealt then deals[#deals+1]=card end;if not card.face_up then flips[#flips+1]=card end end
 for i,card in ipairs(deals)do out[#out+1]={kind='deal',id=card.id,at=(i-1)*.28*duration/math.max(1,#deals),duration=.28*duration/math.max(1,#deals)}end
 if #cards>0 then out[#out+1]={kind='fan',at=.30*duration,duration=.14*duration,spread=w*.48,arc=60}end
 for i,card in ipairs(flips)do out[#out+1]={kind='flip',id=card.id,at=(.46+(i-1)*.28/math.max(1,#flips))*duration,duration=.28*duration/math.max(1,#flips),face_up=true}end
 if #cards>1 then
  local order={};for i=#cards,1,-1 do order[#order+1]=cards[i].id end
  out[#out+1]={kind='reorder',order=order,at=.76*duration,duration=.10*duration}
  out[#out+1]={kind='remove',id=cards[#cards].id,at=.88*duration,duration=.10*duration}
 end;return out
end
local actionKinds={deal=true,fan=true,flip=true,reorder=true,remove=true}
local function handTimeline(s,cards,by,duration,w)
 local state={order={},active={},faces={},spread=P.number(s.spread,'spread',w*.06,0,w*.8),arc=P.number(s.arc,'arc',0,-70,70)}
 for _,card in ipairs(cards)do state.active[card.id]=card.dealt;state.faces[card.id]=card.face_up and 0 or 1;if card.dealt then state.order[#state.order+1]=card.id end end
 local first=copy(state);local actions=s.actions;if actions==nil then actions=defaultActions(cards,duration,w)end
 actions=P.array(actions,'actions',0,128);local timeline,finish={},0
 for _,a in ipairs(actions)do
  assert(type(a)=='table','actions entries must be tables')
  local event={kind=one(a.kind,'action kind',actionKinds),at=P.number(a.at,'action at',0,0,86400),duration=P.number(a.duration,'action duration',.3,.000001,86400),before=copy(state)}
  assert(event.at>=finish-1e-9,'card actions must be chronological and nonoverlapping');finish=event.at+event.duration
  assert(finish<=duration+1e-9,'card actions must finish within duration')
  if event.kind=='fan' then
   state.spread=P.number(a.spread,'fan spread',w*.48,0,w*.8);state.arc=P.number(a.arc,'fan arc',60,-70,70)
  elseif event.kind=='reorder' then
   local order=P.array(a.order,'reorder order',0,12);assert(#order==#state.order,'reorder must include every dealt card')
   local seen={};state.order={}
   for _,key in ipairs(order)do key=id(key,'reorder card ID');assert(state.active[key] and not seen[key],'reorder must be a permutation of dealt card IDs');seen[key]=true;state.order[#state.order+1]=key end
  else
   event.id=id(a.id,'action card ID');assert(by[event.id],'action requires a declared card ID')
   if event.kind=='deal' then
    assert(not state.active[event.id],'cannot deal an already dealt card');state.active[event.id]=true;state.order[#state.order+1]=event.id
   else
    assert(state.active[event.id],'card action requires a dealt card')
    if event.kind=='flip' then
     local face=a.face_up;if face==nil then face=state.faces[event.id]~=0 end
     state.faces[event.id]=P.boolean(face,'flip face_up',true) and 0 or 1
    else
     state.active[event.id]=false;for i,key in ipairs(state.order)do if key==event.id then table.remove(state.order,i);break end end
    end
   end
  end
  event.after=copy(state);timeline[#timeline+1]=event
 end;return first,timeline
end
local function handPose(state,cards,w,h,cw,ch,deckX,deckY)
 local out={};local indices={};for i,key in ipairs(state.order)do indices[key]=i end
 local half=math.abs(state.arc)*math.pi/360;local sign=state.arc<0 and -1 or 1
 local radius=half>1e-8 and state.spread/(2*math.sin(half)) or 0
 local sag=radius*(1-math.cos(half))
 for _,card in ipairs(cards)do
  local index=indices[card.id];local offset=index and (#state.order>1 and (index-1)/(#state.order-1)-.5 or 0) or 0
  local angle=offset*half*2
  -- Card centers share a circle, with the authored spread as its horizontal
  -- chord. Their rotations are its tangents. Recenter the sag within the
  -- existing label-safe canvas without changing the explicit straight row.
  local x=half>1e-8 and radius*math.sin(angle) or offset*state.spread
  local y=sign*(radius*(1-math.cos(angle))-(#state.order>1 and sag*.45 or 0))
  out[card.id]={x=index and w/2+x-cw/2 or deckX,y=index and h*.5-ch/2+y or deckY,
   rotation=index and offset*state.arc or -9,flip=state.faces[card.id],opacity=index and 1 or 0,z=index or 0}
 end;return out
end
local function handSample(s,cards,by,elapsed,duration,w,h,cw,ch)
 local state,events=handTimeline(s,cards,by,duration,w)
 local dx=P.number(s.deck_x,'deck_x',w*.16-cw/2,-w,w*2);local dy=P.number(s.deck_y,'deck_y',h*.64-ch/2,-h,h*2)
 local rx=P.number(s.remove_x,'remove_x',w+cw,-w*2,w*3);local ry=P.number(s.remove_y,'remove_y',-ch,-h*2,h*3)
 for _,event in ipairs(events)do
  if elapsed<event.at then break end
  if elapsed>=event.at+event.duration then state=event.after else
   local before=handPose(event.before,cards,w,h,cw,ch,dx,dy);local after=handPose(event.after,cards,w,h,cw,ch,dx,dy)
   local q=P.smooth((elapsed-event.at)/event.duration)
   if event.kind=='fan' then
    local current=copy(event.before)
    current.spread=current.spread+(event.after.spread-current.spread)*q
    current.arc=current.arc+(event.after.arc-current.arc)*q
    return handPose(current,cards,w,h,cw,ch,dx,dy)
   end
   if event.kind=='remove' then after[event.id].x=rx;after[event.id].y=ry;after[event.id].rotation=before[event.id].rotation+24 end
   for _,card in ipairs(cards)do
    local a,b=before[card.id],after[card.id]
    for _,k in ipairs{'x','y','rotation','flip','opacity'}do a[k]=a[k]+(b[k]-a[k])*q end
    a.z=q>=.5 and b.z or a.z
    if card.id==event.id then
     if event.kind=='deal' then a.y=a.y-math.sin(q*math.pi)*ch*.12;a.z=#cards+1 end
     if event.kind=='flip' then a.y=a.y-math.sin(q*math.pi)*ch*.12;a.z=#cards+1 end
     if event.kind=='remove' then a.opacity=1-q;a.z=#cards+1 end
    end
    if event.kind=='reorder' then a.y=a.y-math.sin(q*math.pi)*ch*.18*(b.x>a.x and 1 or -1)end
   end;return before
  end
 end;return handPose(state,cards,w,h,cw,ch,dx,dy)
end
-- Normalized centers follow conventional pip layouts. The seven's single
-- inner pip points upward; the eight and ten use paired inner pips.
local pipLayouts={
 A={{.5,.5}},
 ['2']={{.5,.25},{.5,.75}},
 ['3']={{.5,.22},{.5,.5},{.5,.78}},
 ['4']={{.31,.22},{.69,.22},{.31,.78},{.69,.78}},
 ['5']={{.31,.22},{.69,.22},{.5,.5},{.31,.78},{.69,.78}},
 ['6']={{.31,.22},{.69,.22},{.31,.5},{.69,.5},{.31,.78},{.69,.78}},
 ['7']={{.31,.22},{.69,.22},{.5,.36},{.31,.5},{.69,.5},{.31,.78},{.69,.78}},
 ['8']={{.31,.22},{.69,.22},{.5,.36},{.31,.5},{.69,.5},{.5,.64},{.31,.78},{.69,.78}},
 ['9']={{.31,.2},{.69,.2},{.31,.4},{.69,.4},{.5,.5},{.31,.6},{.69,.6},{.31,.8},{.69,.8}},
 ['10']={{.31,.2},{.69,.2},{.5,.3},{.31,.4},{.69,.4},{.31,.6},{.69,.6},{.5,.7},{.31,.8},{.69,.8}},
}
local function pipPositions(rank)return pipLayouts[rank] or {}end
local function suitAt(suit,cx,cy,size,ink,rotation,opacity)
 -- Anchors are in unscaled local coordinates. Center around (12,12) before
 -- scaling, so changing pip size never shifts its position or its rotation.
 return {data=suitPaths[suit],x=cx-12,y=cy-12,anchor_x=12,anchor_y=12,scale_x=size/24,scale_y=size/24,
  rotation=rotation or 0,fill=ink,opacity=opacity or 1}
end
-- Cache the bundled Lucide paths once. Open, rounded outlines keep the queen's
-- points and the jack's crossed swords distinct at small card sizes.
local courtEmblems={}
for rank,name in pairs{K='crown',Q='chess-queen',J='swords'}do
 local data=M._lucide_path(name);courtEmblems[rank]={data=data,bounds=data:bounds()}
end
local function courtView(rank,suit,cw,ch,ink,visible)
 local emblem=courtEmblems[rank];if not emblem then return nil end
 local scale=math.min(cw*.32,ch*.24)/24;local stroke=2
 local suitTop=ch*.5-cw*.18;local gap=math.max(1.5,cw*.05)
 -- The complete stroked emblem sits above the suit's 24-unit viewport, not
 -- merely above its center. Account for the outline's lower half-stroke too.
 local bottom=emblem.bounds.y+emblem.bounds.height+stroke/2
 local topY=suitTop-gap-(bottom-12)*scale-12
 local function ornament(y,rotation)
  return {data=emblem.data,x=cw*.5-12,y=y,anchor_x=12,anchor_y=12,
   scale_x=scale,scale_y=scale,rotation=rotation,fill='#00000000',stroke=ink,stroke_width=stroke,
   stroke_cap='round',stroke_join='round',opacity=1}
 end
 return {root={width=cw,height=ch,opacity=visible and 1 or 0},
  emblem=ornament(topY,0),bottom_emblem=ornament(ch-topY-24,180),
  suit=suitAt(suit,cw*.5,ch*.5,cw*.36,ink)}
end
H.named('playing_card_hand',function(parent,o,t)
 local function view(s,ctx,w,h)
  options(s,handOptions)
  local cards,by=cardsOf(s);local elapsed,duration=P.elapsed(s,ctx)
  local cw=P.number(s.card_width,'card_width',math.min(w*.19,h*.32),30,w*.6);local ch=P.number(s.card_height,'card_height',cw*1.44,45,h*.8)
  local thickness=P.number(s.thickness,'thickness',2,.25,8);local sampled=handSample(s,cards,by,elapsed,duration,w,h,cw,ch)
  local face=P.color(s.face_color,'#fffaf0');local back=P.color(s.back_color,'#354987');local red=P.color(s.red_color,'#be354d');local black=P.color(s.black_color,'#17283c')
  local border=P.color(s.edge_color,'#c9c5bb');local accent=P.color(s.back_pattern_color,'#c8d7f2');local shadow=P.color(s.shadow_color,'#0c1526')
  local out={cards={},title=label(P.string(s.title,'title','A hand in motion'),20,10,w-40,28,s,t,17,t.foreground,'center'),
   caption=label(P.string(s.caption,'caption','DEAL  /  FAN  /  FLIP  /  REORDER'),20,h-39,w-40,22,s,t,10,t.muted,'center'),
   empty=label('Empty hand',20,h*.5-14,w-40,28,s,t,16,t.muted,'center')};out.empty.opacity=#cards==0 and 1 or 0
  for i,card in ipairs(cards)do
   local pose=sampled[card.id];local angle=pose.flip*math.pi;local cosine=math.cos(angle);local sx=math.max(.00001,math.abs(cosine));local projected=cw*sx;local edge=thickness*math.abs(math.sin(angle));local left=(cw-projected)/2
   local ink=P.color(card.color,(card.suit=='hearts' or card.suit=='diamonds') and red or black);local front=cosine>=0
   local cardFace=P.color(card.face_color,face);local cardBack=P.color(card.back_color,back)
   local indexX,indexY,indexW,indexH=cw*.035,ch*.025,cw*.19,ch*.13
   local q={root={x=pose.x,y=pose.y,width=cw,height=ch,anchor_x=cw/2,anchor_y=ch/2,rotation=pose.rotation,opacity=pose.opacity,z_index=pose.z},
    -- Native rounded rectangles remain eligible for analytic GPU coverage;
    -- large curved paths can exceed its work budget and fall back to meshes.
    shadow={width=projected+edge+8,height=ch+6,radius=7,x=left-2,y=5,fill=shadow,opacity=.15},
    edge={data=P.path({{left+projected,1},{left+projected+edge,3},{left+projected+edge,ch+1},{left+projected,ch-1}},true),fill=border,opacity=edge>.001 and 1 or 0},
    surface={x=left,y=0,scale_x=sx,width=cw,height=ch},
    front={opacity=front and 1 or 0},back={opacity=front and 0 or 1},
    face={width=cw,height=ch,radius=6,fill=cardFace,stroke=border,stroke_width=.8},
    back_face={width=cw,height=ch,radius=6,fill=cardBack,stroke=border,stroke_width=.8},
    back_border={width=cw-12,height=ch-12,radius=3,x=6,y=6,fill='#00000000',stroke=accent,stroke_width=1},
    shading={width=cw,height=ch,radius=6,fill='#15203a',opacity=(1-sx)*.26},
    rank=cardIndex(card.rank,indexX,indexY,indexW,indexH,s,t,math.floor(cw*.19),ink),
    bottom_rank=cardIndex(card.rank,cw-indexX-indexW,ch-indexY-indexH,indexW,indexH,s,t,math.floor(cw*.19),ink),
    ink=ink,pattern=accent,pips={},artwork={opacity=card.face_content and 1 or 0}}
   q.bottom_rank.rotation=180;q.bottom_rank.anchor_x=indexW/2;q.bottom_rank.anchor_y=indexH/2
   local pipSize=(card.rank=='A' and .36 or .16)*cw
   for j,pos in ipairs(pipPositions(card.rank))do
    q.pips[j]=suitAt(card.suit,cw*pos[1],ch*pos[2],pipSize,ink,pos[2]>.5 and 180 or 0,card.face_content and 0 or 1)
   end
   local small=cw*.12;local cornerX,cornerY=indexX+indexW/2,ch*.19
   q.corner=suitAt(card.suit,cornerX,cornerY,small,ink)
   q.bottom_corner=suitAt(card.suit,cw-cornerX,ch-cornerY,small,ink,180)
   q.court=courtView(card.rank,card.suit,cw,ch,ink,not card.face_content)
   out.cards[i]=q
  end;return out
 end
 return P.build(parent,o,t,640,360,240,200,view,function(n,w,h,initial)
  local cards=cardsOf(initial);local cw=initial.card_width or math.min(w*.19,h*.32);local ch=initial.card_height or cw*1.44
  local p={title=P.label(n,t),caption=P.label(n,t),empty=P.label(n,t),cards={},by_id={}}
  for i,card in ipairs(cards)do
   local q={root=n:group{width=cw,height=ch}};q.shadow=q.root:rectangle{};q.edge=path(q.root);q.surface=q.root:group{width=cw,height=ch}
   q.back=q.surface:group{width=cw,height=ch};q.back_face=q.back:rectangle{};q.back_border=q.back:rectangle{};q.pattern={}
   for j=0,6 do
    local y=ch*.18+j*ch*.10
    q.pattern[#q.pattern+1]=q.back:path{data=P.path({{cw*.19,y},{cw*.5,y-ch*.075},{cw*.81,y},{cw*.5,y+ch*.075}},true),fill='#00000000',stroke_width=.7,opacity=.55}
   end
   q.medallion=q.back:path{data='M 12 0 L 24 12 L 12 24 L 0 12 Z',x=cw*.5-12,y=ch*.5-12,fill='#00000000',stroke_width=1.5}
   q.front=q.surface:group{width=cw,height=ch};q.face=q.front:rectangle{}
   if card.rank=='J' or card.rank=='Q' or card.rank=='K' then
    q.court={root=q.front:group{width=cw,height=ch}}
    q.court.emblem=path(q.court.root);q.court.bottom_emblem=path(q.court.root);q.court.suit=path(q.court.root)
   end
   q.artwork=P.slot(q.front,cw*.17,ch*.25,cw*.66,ch*.50,card.face_content)
   q.rank=P.label(q.front,t);q.bottom_rank=P.label(q.front,t);q.corner=path(q.front);q.bottom_corner=path(q.front);q.pips={}
   for j=1,#pipPositions(card.rank)do q.pips[j]=path(q.front)end;q.shading=q.surface:rectangle{}
   p.cards[i]=q;p.by_id[card.id]=q
  end;return p
 end,function(p,bind)
  for _,key in ipairs{'title','caption','empty'}do bind(p[key],function(v)return v[key]end)end
  for i,q in ipairs(p.cards)do
   for _,key in ipairs{'root','shadow','edge','surface','front','back','face','back_face','back_border','shading','rank','bottom_rank','corner','bottom_corner'}do bind(q[key],function(v)return v.cards[i][key]end)end
   if q.court then
    for _,key in ipairs{'root','emblem','bottom_emblem','suit'}do bind(q.court[key],function(v)return v.cards[i].court[key]end)end
   end
   bind(q.artwork.root,function(v)return v.cards[i].artwork end)
   for _,node in ipairs(q.pattern)do bind(node,function(v)return{stroke=v.cards[i].pattern}end)end
   bind(q.medallion,function(v)return{stroke=v.cards[i].pattern}end)
   for j,node in ipairs(q.pips)do bind(node,function(v)return v.cards[i].pips[j]end)end
  end
 end,{'cards','actions','card_width','card_height'})
end)

end
