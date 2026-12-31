
return function(M,H,D)
local sin,cos,pi=math.sin,math.cos,math.pi
local ink,cream,steel,silver='#232337','#FFF1D2','#778197','#D2DBE2'
local function accent(v) return {fill=v.accent} end
local function line(color,width) return {stroke=color,stroke_width=width} end
local function feet(g,x,y,w)
  g:rect('foot_left',x,y,38,12,ink,5)
  g:rect('foot_right',x+w-38,y,38,12,ink,5)
end
local function steam(g,x,y,spread)
  for i=-1,1 do
    g:path('steam'..i,'M0 0 Q-14 -11 0 -22 T0 -46',nil,
      {x=x+i*spread,stroke='#FFF6DB',stroke_width=5},function(v)
        local f=(v.phase*3+i*.36)%1
        return {x=x+i*spread+sin(f*2*pi)*5,y=y-f*42,opacity=sin(f*pi)*.68*v.value}
      end)
  end
end

H.named('espresso_machine',D.builder(function(g,t)
  feet(g,191,310,258)
  g:rect('body',175,57,290,251,'#A1363D',26)
  g:rect('recess',191,112,258,172,ink,12)
  g:rect('steel',199,138,241,135,'#424052',8)
  for i=1,7 do g:rect('flute'..i,209+i*26,152,6,114,'#535062',3) end
  g:rect('rail',200,40,240,21,silver,8)
  g:rect('top',164,53,312,87,'#EE5E43',19)
  g:rect('trim',180,60,278,4,'#FF9671',2)
  for i=0,1 do
    local x=208+224*i
    g:circle('dial'..i,x,97,21,ink)
    g:circle('silver'..i,x,97,16,silver)
    g:rect('mark'..i,x-2,82,4,11,ink,2,{anchor_x=2,anchor_y=15},
      function(v)return {rotation=-50+v.value*85+9*sin(v.turn+i)} end)
  end
  g:rect('display',261,78,118,37,ink,9)
  g:text('badge','',266,80,108,32,14,cream,{font_family=t.mono_family},
    function(v)return {text=v.label,color=v.accent}end)
  g:rect('head',282,140,76,18,silver,4)
  g:rect('portafilter',293,156,54,13,steel,3)
  g:rect('handle',340,149,93,13,ink,6)
  g:rect('nozzle',311,168,18,10,silver,2)
  g:rect('tray',162,284,316,31,'#ED5B42',10)
  g:rect('grate',177,277,286,12,silver,5)
  for i=1,12 do g:rect('vent'..i,173+i*21,279,11,5,steel,2) end
  g:path('cup_handle','M367 219 H382 C406 219 394 253 366 253',nil,line(cream,10))
  g:rect('stream',316,177,8,65,'#CB7539',4,nil,function(v)
    return {width=4+5*v.value+sin(v.turn*6),opacity=v.value}
  end)
  for i=1,3 do
    g:circle('drop'..i,320,182,4,'#FFB95B',nil,function(v)
      local f=(v.phase*4+i/3)%1
      return {y=175+f*f*46,opacity=sin(pi*f)*v.value}
    end)
  end
  g:path('cup','M264 213 H376 Q373 274 340 274 H300 Q267 274 264 213Z',cream)
  g:rect('base',279,270,82,7,'#E1CAB7',3)
  g:rect('band',275,234,90,7,cream,3,nil,accent)
  g:path('coffee','M271 213 Q320 204 369 213 Q320 222 271 213Z','#854122')
  steam(g,320,212,33)
end,{speed=.31,value=.85,label='ARABICA'}))

H.named('stand_mixer',D.builder(function(g)
  local blue,lit='#326BD8','#609BFF'
  feet(g,187,309,282)
  g:rect('base',166,285,326,31,blue,14)
  g:path('pedestal','M383 110 H458 Q437 210 476 292 H350 Q414 227 383 110Z',blue)
  g:path('inset','M387 126 H423 Q443 252 383 281 H361 Q416 211 387 126Z','#214899')
  local head=g:group('head',{x=425,y=88},function(v)
    return {rotation=.55*sin(6*v.turn)*v.value}
  end)
  head:rect('shaft',-175,10,14,96,steel,6)
  for i=1,3 do
    head:path('whisk'..i,'M0 0 C-66 59 -42 106 0 106 C42 106 66 59 0 0',nil,
      {x=-168,y=49,stroke=cream,stroke_width=5},function(v)
        return {scale_x=.14+.86*math.abs(cos(v.turn*3*v.value+i*pi/3))}
      end)
  end
  head:rect('collar',-204,21,72,30,ink,10)
  head:rect('motor',-237,-54,267,86,blue,40)
  head:rect('hood',-218,-38,203,7,lit,3)
  head:rect('stripe',-243,-16,266,24,steel,8,nil,accent)
  head:circle('hinge',0,0,25,ink)
  head:circle('hub',0,0,17,silver)
  head:rect('slot',-11,-2,22,4,steel,2)
  head:rect('speed_track',-136,-9,94,9,ink,4)
  head:circle('lever',-130,-5,9,cream,nil,function(v)return {x=-139+82*v.value} end)
  g:path('batter','M151 181 Q170 159 202 174 Q289 152 365 181Z','#F9CD80',nil,function(v)
    local crest=250+64*sin(v.turn*3)*v.value
    return {data=('M151 181 Q197 161 %.2f 171 Q%.2f 147 365 181Z'):format(crest,crest+14)}
  end)
  g:path('bowl_handle','M168 187 C100 162 111 248 190 240',nil,line(silver,10))
  g:path('bowl','M151 180 H365 Q362 280 290 286 H226 Q154 279 151 180Z',steel)
  g:path('shine','M172 190 H308 Q301 260 273 279 H229 Q186 272 172 190Z',silver)
  g:path('glint','M191 204 Q197 244 222 257',nil,line('#FCFFFF',8))
  g:rect('rim',143,175,230,15,'#F1F3F6',7)
  for i=1,7 do
    g:circle('splash'..i,250,170,2+i%3,'#FFD484',nil,function(v)
      local f=(v.phase*3+i*.37)%1
      return {x=251+(-1)^i*(18+f*70),y=171-(17+i*2)*sin(pi*f)*v.value,opacity=sin(pi*f)*v.value}
    end)
  end
end,{speed=.47,value=.85}))

H.named('simmering_pot',D.builder(function(g)
  g:rect('burner',172,294,296,23,ink,10)
  g:rect('burner_lip',187,301,266,5,steel,2)
  for i=1,13 do
    g:path('flame'..i,'M0 0 Q-14 -4 0 -33 Q14 -4 0 0Z','#FF9544',
      {x=180+i*20,y=294},function(v)
        return {scale_y=(.65+.3*sin(i*4+v.turn*7))*v.value,opacity=v.value}
      end)
  end
  g:rect('left_handle',111,174,78,32,ink,12,{stroke='#ED5544',stroke_width=8})
  g:rect('right_handle',451,174,78,32,ink,12,{stroke='#ED5544',stroke_width=8})
  g:path('pot','M163 159 H477 L461 254 Q457 278 425 278 H215 Q183 278 179 254Z','#D94C3F')
  g:path('enamel','M187 170 H440 L433 252 Q430 269 415 269 H218 Q202 268 198 244Z','#FA7651')
  g:rect('reflection',211,181,12,66,'#FFA77A',6)
  g:rect('badge',279,198,82,38,ink,18)
  g:text('mark','',284,198,72,38,13,cream,nil,function(v)return {text=v.label,color=v.accent}end)
  g:rect('lip',150,145,340,20,cream,10)
  g:rect('soup',158,143,324,13,'#F6B643',6)
  steam(g,318,134,67)
  local lid=g:group('lid',{x=320,y=142},function(v)
    return {y=146-17*math.abs(sin(3*v.turn))*v.value,rotation=3.5*sin(v.turn*3)*v.value}
  end)
  lid:path('dome','M-155 0 Q-110 -54 0 -54 Q110 -54 155 0Z','#F25D43')
  lid:path('dome_shine','M-111 -17 Q-72 -39 -24 -40',nil,line('#FFBA8B',7))
  lid:rect('edge',-167,-8,334,12,'#AE3542',6)
  lid:rect('knob',-33,-70,66,20,ink,9)
  lid:rect('knob_shine',-24,-66,40,4,steel,2)
end,{speed=.29,value=.9,label='SOUP'}))

H.named('toaster',D.builder(function(g)
  feet(g,180,309,280)
  g:rect('back',177,140,286,126,'#AD6043',27)
  g:rect('slot',193,145,254,24,ink,12)
  for i=1,2 do
    local bread=g:group('slice'..i,{x=180+i*95,y=154},function(v)
      local f=(v.phase-.035*i)%1
      local jump=math.max(0,1-((f-.4)/.32)^2)
      return {y=166-jump*90*v.value,rotation=(i==1 and -1 or 1)*(6+10*jump)}
    end)
    bread:path('crust'..i,'M-52 70 V0 C-78 -55 76 -55 52 0 V70Z','#C97138')
    bread:path('toast'..i,'M-43 65 V0 C-67 -41 65 -41 43 0 V65Z','#FFE1A0')
    for j=1,8 do
      bread:circle('crumb'..i..'_'..j,31*sin(j*17),j*5-15,1.8+j%3,'#E8AD58')
    end
  end
  g:rect('lever_track',458,179,14,93,steel,6)
  g:rect('lever',460,212,48,17,'#FB864F',8,nil,function(v)
    return {y=246-63*math.max(0,sin(v.turn-.45))*v.value}
  end)
  g:rect('body',152,158,311,154,'#E9B347',34,nil,accent)
  g:rect('shine',177,171,235,7,'#FFFFFF',3,{opacity=.52})
  g:rect('panel',315,191,126,96,ink,20)
  g:circle('knob',363,238,35,steel)
  g:circle('dial',363,238,29,cream)
  g:rect('setting',360,213,6,17,'#E45B42',3,{anchor_x=3,anchor_y=25},
    function(v)return {rotation=-115+230*v.value} end)
  for i=1,3 do
    g:circle('light'..i,416,201+i*18,5,'#FF7050',nil,function(v)
      return {opacity=.3+.7*math.max(0,cos(v.turn-i*.6))}
    end)
  end
  g:text('logo','',172,208,122,44,22,ink,nil,function(v)return {text=v.label}end)
  g:rect('trim',173,297,270,5,ink,2,{opacity=.4})
end,{speed=.36,value=.92,label='TOAST'}))

H.named('kitchen_scale',D.builder(function(g,t)
  local function weight(v) return v.value*(.67+.32*sin(v.turn)) end
  g:rect('foot',193,300,254,26,'#317D82',12)
  g:path('base','M204 305 L241 160 Q320 109 399 160 L436 305Z',cream,nil,accent)
  local pan=g:group('tray',{},function(v)return {y=weight(v)*17}end)
  pan:rect('stem',298,110,44,62,steel,10)
  for i=1,4 do
    local x=({245,320,395,343})[i]
    local y=({94,85,96,55})[i]
    pan:circle('fruit'..i,x,y,i==4 and 27 or 35,({'#DF5447','#FABB4F','#F47447','#E8514C'})[i])
    pan:path('leaf'..i,'M0 0 Q2 -17 26 -16 Q22 2 0 0Z','#5DB58B',{x=x,y=y-23})
    pan:circle('spot'..i,x-13,y-12,6,cream,{opacity=.55})
  end
  pan:path('bowl','M152 99 H488 Q441 156 320 156 Q199 156 152 99Z',steel)
  pan:rect('rim',147,95,346,11,silver,5)
  pan:path('pan_shine','M194 115 Q241 144 299 142',nil,line(silver,7))
  g:circle('case',320,229,91,ink)
  g:circle('face',320,229,82,cream)
  for i=0,24 do
    g:rect('tick'..i,318,154,4,i%4==0 and 12 or 6,steel,2,
      {anchor_x=2,anchor_y=75,rotation=-132+11*i})
  end
  g:text('reading','',268,253,104,27,16,ink,{font_family=t.mono_family},
    function(v)return {text=('%.2f kg'):format(weight(v)*3)} end)
  g:path('needle','M-5 10 L0 -63 L5 10Z','#DF4134',{x=320,y=229},
    function(v)return {rotation=-132+264*weight(v)} end)
  g:circle('pivot',320,229,9,ink)
end,{speed=.25,value=.83}))
end
