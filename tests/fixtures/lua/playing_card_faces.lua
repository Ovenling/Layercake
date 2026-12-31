local M=Layercake
local function verifyCourt(card)
 if not card.court then return end
 assert(card.court.suit.type=='Path' and card.court.emblem.type=='Path' and card.court.bottom_emblem.type=='Path','court proof must use native suit and rank-emblem paths')
 assert(#card.court.root.children==3,'court proof must contain two emblems and one suit')
 assert(card.court.bottom_emblem:_property_value('rotation')==180,'lower emblem must be upside down')
 assert(card.court.emblem:_property_value('stroke-width')>0 and card.court.emblem:_property_value('fill')=='#00000000','court proof must show outlined rank symbols')
end
return M.composition{width=1100,height=680,fps=60,duration_in_frames=121,setup=function(scene)
 local rows={
  {{'A','spades'},{'2','hearts'},{'3','clubs'},{'4','diamonds'},{'5','hearts'},{'6','clubs'},{'7','spades'}},
  {{'8','diamonds'},{'9','spades'},{'10','hearts'},{'J','clubs'},{'Q','diamonds'},{'K','hearts'}},
 }
 scene:rectangle{width=1100,height=680,fill='#18392f'}
 for row,values in ipairs(rows)do
  local cards={};for _,value in ipairs(values)do cards[#cards+1]={id=value[1],rank=value[1],suit=value[2],dealt=true,face_up=true}end
  local hand=scene.add:playing_card_hand{x=20,y=(row-1)*330,width=1060,height=320,card_width=134,card_height=193,
   cards=cards,actions={},spread=(#cards-1)*140,arc=0,title='',caption='',font_family='DejaVu Sans'}
  for _,card in ipairs(hand.parts.cards)do verifyCourt(card)end
 end
 scene:text{text='MINIMUM 30 × 45',x=220,y=630,width=180,height=30,font_family='DejaVu Sans',font_size=12,color='#bcd2c7',vertical_align='center'}
 local miniatures=scene.add:playing_card_hand{x=380,y=548,width=340,height=200,card_width=30,card_height=45,
  cards={{id='K',rank='K',suit='hearts',dealt=true,face_up=true},{id='Q',rank='Q',suit='clubs',dealt=true,face_up=true},
   {id='J',rank='J',suit='diamonds',dealt=true,face_up=true}},actions={},spread=90,arc=0,title='',caption='',font_family='DejaVu Sans'}
 for _,card in ipairs(miniatures.parts.cards)do verifyCourt(card)end
end}
