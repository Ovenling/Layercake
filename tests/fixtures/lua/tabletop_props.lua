local M,C=Layercake --[[@as Layercake.FixtureApi]],Layercake.components
local function prop(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b,message)assert(type(a)=='number' and math.abs(a-b)<1e-5,message or tostring(a)..' ~= '..tostring(b))end
local function reject(scene,fn,message)local count=#scene.children;assert(not pcall(fn),message);assert(#scene.children==count,message..' leaked a native root')end
local function named(node,name)node:set{name=name};return node end
local function nativePath(node)
 local data=prop(node,'data');return type(data)=='string' and M._path_from_svg(data) or data
end
local function pathBounds(node)
 return nativePath(node):transformed{x=prop(node,'x') or 0,y=prop(node,'y') or 0,
  anchor_x=prop(node,'anchor_x') or 0,anchor_y=prop(node,'anchor_y') or 0,
  scale_x=prop(node,'scale_x') or 1,scale_y=prop(node,'scale_y') or 1,rotation=prop(node,'rotation') or 0}:bounds()
end
local function courtSeparation(card,width,height)
 local emblem,suit=pathBounds(card.court.emblem),pathBounds(card.court.suit)
 local lower=pathBounds(card.court.bottom_emblem)
 local stroke=(prop(card.court.emblem,'stroke_width') or 0)*math.max(prop(card.court.emblem,'scale_x'),prop(card.court.emblem,'scale_y'))/2
 assert(suit.y-emblem.y-emblem.height-stroke>=width*.04-1e-6,'court emblem outline must leave a visible gap above the center suit')
 assert(emblem.y-stroke>=height*.06,'court emblem must remain within the card face')
 assert(lower.y-stroke-suit.y-suit.height>=width*.04-1e-6,'lower court emblem must leave a visible gap below the center suit')
 assert(lower.y+lower.height+stroke<=height*.94,'lower court emblem must remain within the card face')
 near(emblem.y+emblem.height+lower.y,height,'court emblems must mirror about the card center')
 near(prop(card.court.bottom_emblem,'rotation'),180,'lower court emblem must be upside down')
 for _,node in ipairs{card.court.emblem,card.court.bottom_emblem}do
  assert(prop(node,'stroke')==prop(card.court.suit,'fill'),'both emblems must match the suit color')
  near(prop(node,'opacity'),prop(card.court.suit,'opacity'),'both emblems must match the suit opacity')
 end
end
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=481,setup=function(scene)
 assert(type(C.playing_card_hand)=='function','missing playing_card_hand constructor')
 local callbacks=0
 local hand=C.playing_card_hand(scene,{x=2000,width=480,height=300,card_width=80,card_height=120,spread=160,arc=0,at=0,duration=3,
  cards={{id='a',rank='A',suit='hearts',dealt=true,face_up=true,face_content=function(slot,w,h)callbacks=callbacks+1;slot:rectangle{width=w,height=h,fill='#f8dbc1'}end},
   {id='b',rank='K',suit='spades',dealt=true,face_up=true},{id='c',rank='7',suit='clubs',dealt=true,face_up=true}},
  actions={{kind='flip',id='a',at=.5,duration=.5,face_up=false},
   {kind='reorder',order={'c','a','b'},at=1.25,duration=.5},{kind='remove',id='b',at=2,duration=.5}}})
 assert(callbacks==1,'custom face content must be constructed once per stable card')
 near(prop(hand.parts.by_id.a.pips[1],'opacity'),0,'custom ace content replaces its standard center pip')
 assert(hand.parts.content.type=='Clip' and hand.parts.by_id.a.artwork,'card content must be clipped and addressable')
 for _,id in ipairs{'a','b','c'}do
  local p=hand.parts.by_id[id];named(p.root,'card-'..id);named(p.front,'card-front-'..id);named(p.back,'card-back-'..id);named(p.edge,'card-edge-'..id);named(p.surface,'card-surface-'..id)
 end
 local before=prop(hand.parts.by_id.a.root,'x')
 reject(scene,function()hand:set_state{progress=0/0,face_color='#ff0000'}end,'invalid card patch must be atomic')
 near(prop(hand.parts.by_id.a.root,'x'),before)
 reject(scene,function()hand:set_state{face_colour='#ff0000'}end,'unknown card patch field must be rejected')
 reject(scene,function()C.playing_card_hand(scene,{fan_spread=100})end,'unknown card constructor field must be rejected')
 reject(scene,function()hand:set_state{cards={{id='a',rank='A',suit='hearts'}}}end,'card identities are structural')
 reject(scene,function()C.playing_card_hand(scene,{cards={{id='a',rank='A',suit='hearts'},{id='b',rank='4',suit='bad'}}})end,'late malformed suit')
 reject(scene,function()C.playing_card_hand(scene,{cards={{id='a',rank='A',suit='clubs'}},actions={{kind='deal',id='missing',at=0,duration=.5}}})end,'deal requires a declared card')
 reject(scene,function()C.playing_card_hand(scene,{cards={{id='a',rank='A',suit='clubs',dealt=true},{id='b',rank='2',suit='clubs',dealt=true}},actions={{kind='reorder',order={'a','a'},at=0,duration=.5}}})end,'reorder must be a permutation')
 reject(scene,function()C.playing_card_hand(scene,{actions={{kind='fan',at=math.huge,duration=.5}}})end,'nonfinite card schedule')
 local deal=C.playing_card_hand(scene,{x=2000,at=0,duration=2,cards={{id='solo',rank='Q',suit='diamonds'}},actions={{kind='deal',id='solo',at=.5,duration=.5}}})
 named(deal.parts.by_id.solo.root,'card-deal')
 local empty=C.playing_card_hand(scene,{x=2000,cards={},actions={}});assert(#empty.parts.cards==0,'empty hand is supported')
 local minimum=C.playing_card_hand(scene,{x=2000,width=240,height=200,card_width=30,card_height=45,
  cards={{id='ten',rank='10',suit='hearts',dealt=true,face_up=true}},actions={}})
 assert(prop(minimum.parts.by_id.ten.rank,'text')=='10' and prop(minimum.parts.by_id.ten.bottom_rank,'text')=='10','minimum card must preserve the entire two-digit rank')
 local ranks={'A','2','3','4','5','6','7','8','9','10'}
 local numbered={};for _,rank in ipairs(ranks)do numbered[#numbered+1]={id=rank,rank=rank,suit='hearts',dealt=true,face_up=true}end
 local proof=C.playing_card_hand(scene,{x=2000,width=1000,height=300,card_width=100,card_height=144,cards=numbered,actions={}})
 for _,rank in ipairs(ranks)do
  local card=proof.parts.by_id[rank]
  near(prop(card.bottom_rank,'rotation'),180,'lower rank must read from the opposite end')
  near(prop(card.rank,'x')+prop(card.bottom_rank,'x')+prop(card.rank,'width'),100,'rank boxes must reflect about the card center')
  near(prop(card.rank,'y')+prop(card.bottom_rank,'y')+prop(card.rank,'height'),144,'rank boxes must reflect about the card center')
  near(prop(card.corner,'x')+prop(card.bottom_corner,'x')+24,100,'corner suit centers must reflect horizontally')
  near(prop(card.corner,'y')+prop(card.bottom_corner,'y')+24,144,'corner suit centers must reflect vertically')
  assert(#card.pips==(tonumber(rank)or 1),'each numeral must have exactly its value in pips')
  local lower=0
  for _,pip in ipairs(card.pips)do if prop(pip,'y')+12>72 then near(prop(pip,'rotation'),180,'lower pips must face the opposite player');lower=lower+1 end end
  if rank~='A'then assert(lower>0,'numbered cards need lower pips')end
 end
 local function pipAt(rank,x,y)
  for _,pip in ipairs(proof.parts.by_id[rank].pips)do if math.abs(prop(pip,'x')+12-x)<1e-5 and math.abs(prop(pip,'y')+12-y)<1e-5 then return pip end end
 end
 assert(pipAt('A',50,72),'ace must have one centered emblem')
 assert(pipAt('7',50,51.84) and not pipAt('7',50,72),'seven uses its extra pip above center')
 assert(pipAt('8',50,51.84) and pipAt('8',50,92.16),'eight uses two centered inner pips')
 assert(pipAt('9',50,72),'nine has a central pip')
 assert(pipAt('10',50,43.2) and pipAt('10',50,100.8),'ten has two center-column pips')
 local court=C.playing_card_hand(scene,{x=2000,card_width=100,card_height=144,cards={
  {id='J',rank='J',suit='diamonds',dealt=true,face_up=true},{id='Q',rank='Q',suit='clubs',dealt=true,face_up=true},
  {id='K',rank='K',suit='hearts',dealt=true,face_up=true}},actions={}})
 local emblems={}
 for _,rank in ipairs{'J','Q','K'}do
  local card=court.parts.by_id[rank]
  assert(#card.pips==0,'court center uses one dedicated suit path')
  assert(card.court and card.court.suit and card.court.emblem and card.court.bottom_emblem,'court faces need matching emblems above and below the suit')
  assert(card.court.suit.type=='Path' and card.court.emblem.type=='Path' and card.court.bottom_emblem.type=='Path','court symbols must use native paths')
  assert(#card.court.root.children==3,'court center must contain two emblems and one suit')
  assert(prop(card.court.suit,'data')==prop(card.corner,'data'),'court center must display its actual suit')
  near(prop(card.court.suit,'x')+12,50,'court suit must share the ace horizontal center')
  near(prop(card.court.suit,'y')+12,72,'court suit must share the ace vertical center')
  near(prop(card.court.suit,'scale_x'),prop(proof.parts.by_id.A.pips[1],'scale_x'),'court suit must be as large as the ace')
  near(prop(card.court.suit,'scale_y'),prop(card.court.suit,'scale_x'),'suit proportions must be preserved')
  courtSeparation(card,100,144)
  near(nativePath(card.court.bottom_emblem):length(),nativePath(card.court.emblem):length(),'both ends must use the same emblem')
  assert(prop(card.court.emblem,'fill')=='#00000000' and prop(card.court.emblem,'stroke_width')>0,'court emblems must be open outlines rather than filled silhouettes')
  assert(prop(card.court.emblem,'stroke_cap')=='round' and prop(card.court.emblem,'stroke_join')=='round','court outlines need rounded Lucide strokes')
  emblems[rank]=nativePath(card.court.emblem):length();assert(emblems[rank]>0,'each rank needs actual emblem geometry')
  local expected=M._lucide_path(({K='crown',Q='chess-queen',J='swords'})[rank])
  near(emblems[rank],expected:length(),'court emblem must use the recognizable Lucide symbol for its rank')
  assert(card.face.type=='Rectangle' and card.back_face.type=='Rectangle','native rounded card silhouettes must remain analytic rectangles')
 end
 assert(emblems.K~=emblems.Q and emblems.K~=emblems.J and emblems.Q~=emblems.J,'crown, chess queen and crossed swords must have distinct geometry')
 local king=court.parts.by_id.K;local previousInk=prop(king.court.emblem,'stroke');local previousFace=prop(king.face,'fill')
 reject(scene,function()court:set_state{back_color='#286343',red_color='bad-color'}end,'invalid court colors must be atomic')
 assert(prop(king.court.emblem,'stroke')==previousInk and prop(king.face,'fill')==previousFace,'rejected palette must not repaint court artwork')
 court:set_state{back_color='#286343',red_color='#901f48',black_color='#24354f',face_color='#f2e2ce'}
 assert(prop(king.court.emblem,'stroke')~=previousInk and prop(king.face,'fill')~=previousFace,'court artwork follows changed face and suit palettes')
 for _,card in ipairs(court.parts.cards)do
  courtSeparation(card,100,144)
  assert(prop(card.court.suit,'fill')==prop(card.rank,'color') and prop(card.court.emblem,'stroke')==prop(card.rank,'color') and prop(card.court.bottom_emblem,'stroke')==prop(card.rank,'color'),'all court symbols follow their actual red or black rank palette')
 end
 local customCourt=C.playing_card_hand(scene,{x=2000,cards={{id='custom',rank='K',suit='spades',dealt=true,face_up=true,
  face_content=function(slot,w,h)callbacks=callbacks+1;slot:rectangle{width=w*2,height=h*2,fill='#bb2255'}end}},actions={}})
 local custom=customCourt.parts.by_id.custom
 near(prop(custom.court.root,'opacity'),0,'custom faces hide both standard court symbols')
 near(prop(custom.artwork.root,'opacity'),1,'custom face slot must be visible')
 assert(prop(custom.rank,'text')=='K' and prop(custom.corner,'opacity')==1,'custom faces preserve corner rank and suit')
 customCourt:set_state{progress=.75,black_color='#24354f'}
 near(prop(custom.court.root,'opacity'),0,'state patches must not reveal replaced court art')
 assert(callbacks==2,'custom face callbacks must remain construction-only')
 local miniatures=C.playing_card_hand(scene,{x=2000,width=240,height=200,card_width=30,card_height=45,
  cards={{id='K',rank='K',suit='spades',dealt=true,face_up=true,color='#456789'},
   {id='Q',rank='Q',suit='diamonds',dealt=true,face_up=true,color='#456789'},
   {id='J',rank='J',suit='clubs',dealt=true,face_up=true,color='#456789'}},actions={}})
 local customInk=prop(miniatures.parts.by_id.K.rank,'color')
 miniatures:set_state{red_color='#901f48',black_color='#24354f'}
 for _,miniature in ipairs(miniatures.parts.cards)do
  near(prop(miniature.court.suit,'x')+12,15,'miniature center suit remains centered horizontally')
  near(prop(miniature.court.suit,'y')+12,22.5,'miniature center suit remains centered vertically')
  near(prop(miniature.court.suit,'scale_x')*24,10.8,'miniature center suit scales with card width')
  courtSeparation(miniature,30,45)
  assert(prop(miniature.court.emblem,'stroke')==customInk and prop(miniature.rank,'color')==customInk,'per-card ink must override the changed hand palette')
 end
 -- A circular fan has one radius and tangent card angles. A shallow parabolic
 -- offset or merely rotating a straight row breaks these independent values.
 local fanCards={};for i=1,5 do fanCards[i]={id=tostring(i),rank=tostring(i+1),suit='spades',dealt=true,face_up=true}end
 local fan=C.playing_card_hand(scene,{x=2000,width=640,height=360,card_width=60,card_height=90,cards=fanCards,actions={},spread=400,arc=60})
 local center=fan.parts.cards[3].root
 near(prop(fan.parts.cards[1].root,'x'),90,'circular fan must preserve the authored chord span')
 near(prop(fan.parts.cards[5].root,'x'),490,'circular fan must preserve the authored chord span')
 near(prop(fan.parts.cards[1].root,'y')-prop(center,'y'),53.5898384862245,'edge card must follow the circle sagitta')
 near(prop(fan.parts.cards[2].root,'y')-prop(center,'y'),13.6296694843727,'inner card must share the circle radius')
 near(prop(fan.parts.cards[2].root,'x'),186.472381958992,'inner card must use angular spacing on the circle')
 near(prop(fan.parts.cards[1].root,'rotation'),-30,'left card must be tangent to the fan circle')
 near(prop(fan.parts.cards[2].root,'rotation'),-15,'inner card must be tangent to the fan circle')
 fan:set_state{arc=-60}
 near(prop(fan.parts.cards[1].root,'y')-prop(center,'y'),-53.5898384862245,'negative arc must reverse the bend')
 fan:set_state{arc=0}
 for _,card in ipairs(fan.parts.cards)do near(prop(card.root,'y'),135,'arc=0 must remain a straight row');near(prop(card.root,'rotation'),0)end
 local animatedFan=C.playing_card_hand(scene,{x=2000,width=640,height=360,card_width=60,card_height=90,cards=fanCards,spread=400,arc=0,duration=2,progress=.5,
  actions={{kind='fan',spread=400,arc=60,at=0,duration=2}}})
 near(prop(animatedFan.parts.cards[1].root,'y')-prop(animatedFan.parts.cards[3].root,'y'),26.3304995174792,'intermediate fan must remain circular')
 C.playing_card_hand(scene,{x=12,y=15,width=360,height=280,at=0,duration=4})
end}
local render=demo.render
local function find(node,name)if node.props and node.props['layer-id']==name then return node end;for _,child in ipairs(node.children or {})do local hit=find(child,name);if hit then return hit end end end
function demo.render(frame,props,format)
 local tree=render(frame,props,format);local time=frame/(format.fps or 60)
 local function p(name)return assert(find(tree,name),'missing named node '..name).props end
 local a,b,c=p('card-a'),p('card-b'),p('card-c')
 if time<=.5 then near(a.x,120);near(b.x,200);near(c.x,280);near(p('card-front-a').opacity,1);near(p('card-back-a').opacity,0)end
 if math.abs(time-.75)<1e-6 then assert(p('card-surface-a')['scale-x']<.001,'flipping card must turn edge-on');assert(#p('card-edge-a').data>0,'edge thickness must remain visible')end
 if time>=1 then near(p('card-front-a').opacity,0);near(p('card-back-a').opacity,1)end
 if time>=1.75 and time<=2 then near(a.x,200);near(b.x,280);near(c.x,120);assert(c['z-index']<a['z-index'] and a['z-index']<b['z-index'],'reorder updates native depth')end
 if time>=2.5 then near(b.opacity,0,'removed card stays hidden')end
 if time<=.5 then near(p('card-deal').opacity,0)elseif time>=1 then near(p('card-deal').opacity,1)end
 return tree
end
return demo
