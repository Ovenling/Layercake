
return function(M,H,D)
local pi,sin,cos=math.pi,math.sin,math.cos
local ink,slate,steel,silver='#152134','#354861','#8298b2','#dce8ed'
local cream,gold,orange,coral='#fff0cc','#f9bb59','#e37239','#e75444'
local clear='#00000000'
local function at(x,y) return {x=x,y=y,anchor_x=0,anchor_y=0} end
local function accent(v) return {fill=v.accent} end
local function label(v) return {text=v.label} end
local function spin(v) return {rotation=v.phase*360} end
local function outline(color,width)
  return {stroke=color,stroke_width=width}
end
local function spokes(n,r1,r2)
  local p=M.path()
  for i=1,n do
    local a=2*pi*i/n
    p:move_to(r1*cos(a),r1*sin(a)):line_to(r2*cos(a),r2*sin(a))
  end
  return p
end
local function feet(g,x,y,w)
  for i,dx in ipairs{0,w-44} do
    g:rect('foot_'..i,x+dx,y,44,18,slate,5)
  end
end

H.named('record_player',D.builder(function(g,t)
  g:rect('plinth',82,32,476,302,'#743f36',25)
  g:rect('deck',82,24,476,298,'#e6a269',25,outline('#ffcc90',3))
  g:path('veneer','M 414 33 L 414 314 M 425 33 L 425 314 M 97 244 L 97 271 M 536 60 L 536 202',nil,outline('#c88456',2))
  g:circle('platter',250,177,141,ink)
  g:circle('rim',250,172,140,silver)
  g:circle('record',250,172,134,'#131928',outline(slate,3))
  local disc=g:group('disc',at(250,172),spin)
  disc:path('strobe',spokes(80,135,139),nil,outline(ink,2))
  disc:path('reflection','M -47 -14 L -129 -24 Q -123 -67 -88 -97 L -35 -34 Z M 44 18 L 127 29 Q 115 73 86 98 L 36 33 Z','#394660')
  for i,r in ipairs{61,66,79,90,95,110,124} do
    disc:circle('groove_'..i,0,0,r,clear,outline('#46516b',1))
  end
  disc:circle('label_disc',0,0,49,t.accent,nil,accent)
  disc:path('print','M -29 20 L 29 20 M -20 26 L 20 26 M -10 33 L 10 33',nil,outline(ink,3))
  disc:text('label','',-42,-31,84,22,14,ink,{font_weight=800},label)
  g:circle('spindle',250,172,6,silver,outline(ink,2))
  g:circle('mount',454,79,38,ink,outline('#b9774b',4))
  local arm=g:group('arm',at(454,79),function(v)
    return {rotation=13*v.value+.75*sin(v.turn)}
  end)
  local tube='M 16 -37 L -51 113 Q -57 126 -72 133 L -117 159'
  arm:path('arm_edge',tube,nil,outline(ink,15))
  arm:path('tube',tube,nil,outline(silver,8))
  arm:rect('counterweight',1,-51,33,32,slate,5,{rotation=24,anchor_x=16,anchor_y=16})
  arm:path('cartridge','M -125 153 L -86 130 L -74 151 L -113 174 Z',coral,outline(ink,3))
  arm:circle('stylus',-111,157,4,cream)
  g:circle('bearing',454,79,21,steel,outline(silver,5))
  g:circle('joint',454,79,7,ink)
  g:rect('control_strip',431,222,100,75,slate,9,outline(ink,4))
  g:circle('play_button',460,259,19,t.accent,nil,accent)
  g:path('play_icon','M 455 249 L 469 259 L 455 269 Z',ink)
  g:rect('track',500,233,6,54,ink,3)
  g:rect('fader',490,239,26,12,cream,3,nil,function(v) return {y=274-v.value*39} end)
end,{speed=.55,value=.42,label='SIDE A'}))

H.named('cassette_deck',D.builder(function(g,t)
  g:rect('shell',77,31,486,304,ink,26,outline(steel,4))
  g:rect('face',77,24,486,299,slate,24,outline(silver,3))
  g:rect('paper',104,46,432,206,cream,16)
  g:path('stripes','M 104 179 L 536 179 L 536 231 L 104 231 Z',orange)
  g:rect('stripe',104,217,432,17,t.accent,0,nil,accent)
  g:rect('tag',122,59,36,33,ink,6)
  g:text('side','A',122,59,36,33,22,cream,{font_weight=800})
  g:text('label','',170,54,302,38,24,ink,{font_weight=800},label)
  g:path('rule','M 170 94 L 512 94 M 478 68 L 511 68 M 478 76 L 511 76',nil,outline(ink,3))
  g:rect('well',148,106,344,129,ink,64,outline('#b46a38',3))
  g:rect('window',266,148,108,43,steel,10)
  local ticks=M.path()
  for i=0,8 do
    local x=280+i*10
    ticks:move_to(x,153):line_to(x,i%4==0 and 167 or 160)
  end
  g:path('scale',ticks,nil,outline(silver,2))
  g:rect('indicator',276,174,8,12,ink,2,nil,function(v) return {x=276+80*v.value} end)
  for i,x in ipairs{214,426} do
    local function radius(v)
      local ratio=i==1 and 1-v.value or v.value
      return math.sqrt(38^2+(60^2-38^2)*ratio)
    end
    local pack=g:group('tape_'..i,at(x,170),function(v) return {scale=radius(v)/60} end)
    pack:circle('winding_'..i,0,0,60,'#7d493b',outline('#d38051',2))
    local hub=g:group('hub_'..i,at(x,170),function(v)
      return {rotation=-360*v.phase*48/radius(v)}
    end)
    hub:circle('spool_'..i,0,0,33,cream)
    hub:circle('opening_'..i,0,0,23,ink)
    hub:path('teeth_'..i,spokes(6,16,25),nil,outline(cream,6))
    hub:circle('mark_'..i,0,-28,4,coral)
  end
  g:path('head_cover','M 137 322 L 163 264 L 477 264 L 503 322 Z','#263448',outline(steel,3))
  g:rect('head',284,278,72,27,ink,6)
  for i,x in ipairs{202,252,388,438} do
    g:circle('roller_'..i,x,294,(i==1 or i==4) and 12 or 8,ink,outline(steel,3))
  end
  for i,p in ipairs{{94,43},{546,43},{94,303},{546,303}} do
    g:circle('screw_'..i,p[1],p[2],5,silver)
  end
end,{speed=.45,value=.36,label='MIXTAPE'}))

H.named('reel_projector',D.builder(function(g,t)
  local function lamp(v) return {opacity=v.value*(.86+.14*cos(v.turn*14))} end
  local beam=g:group('beam',nil,lamp)
  beam:path('haze','M 446 194 L 615 122 L 615 301 L 446 233 Z','#38ffcb70')
  beam:path('light','M 446 194 L 615 156 L 615 265 L 446 233 Z','#66ffdf93')
  beam:path('core','M 446 194 L 615 199 L 615 222 L 446 233 Z','#99fff8cb')
  feet(g,106,318,255)
  g:path('arms','M 149 88 L 191 185 M 322 88 L 282 185',nil,outline(steel,19))
  g:path('film','M 149 32 L 322 32 Q 378 32 378 88 L 378 172',nil,outline(ink,8))
  g:rect('lens_barrel',368,177,81,73,slate,6,outline(ink,4))
  g:rect('focus_ring',404,176,21,75,steel,4)
  g:rect('lens',431,168,23,91,ink,6,outline(steel,4))
  g:rect('glow',448,179,7,69,cream,4,nil,lamp)
  g:rect('housing',83,148,300,174,slate,21,outline(steel,4))
  g:rect('cover',95,159,275,142,'#ebaf59',14)
  g:rect('badge',112,185,126,24,ink,5)
  g:rect('pilot',123,192,38,10,t.accent,3,nil,accent)
  g:path('vents','M 121 229 L 219 229 M 121 244 L 219 244 M 121 259 L 219 259 M 121 274 L 219 274',nil,outline('#965034',7))
  g:circle('drive',304,231,44,ink,outline(cream,5))
  local hub=g:group('drive_hub',at(304,231),spin)
  hub:circle('drive_ring',0,0,27,slate)
  hub:path('dial','M 0 0 L 0 -30',nil,outline(t.accent,8),function(v) return {stroke=v.accent} end)
  for i,x in ipairs{149,322} do
    g:circle('film_roll_'..i,x,91,71,ink,outline(silver,5))
    local reel=g:group('reel_'..i,at(x,91),spin)
    reel:circle('rim_'..i,0,0,62,clear,outline(steel,8))
    reel:path('spokes_'..i,spokes(6,12,59),nil,outline(steel,13))
    reel:path('spoke_lights_'..i,spokes(6,25,55),nil,outline(silver,3))
    reel:circle('reel_center_'..i,0,0,22,silver)
    reel:circle('pin_'..i,0,0,11,slate)
    reel:circle('dot_'..i,0,-44,5,t.accent,nil,accent)
  end
end,{speed=.32,value=.85}))

H.named('clapperboard',D.builder(function(g,t)
  g:rect('board',133,140,374,192,ink,13,outline(steel,4))
  g:rect('slate',141,177,358,146,'#273849',8)
  g:path('rules','M 157 254 L 483 254 M 157 296 L 483 296 M 268 254 L 268 296 M 370 254 L 370 296',nil,outline(silver,2))
  g:text('label','',156,182,328,69,40,cream,{font_weight=800},label)
  g:text('format','35 mm',162,257,98,36,18,silver)
  g:text('speed','24 fps',274,257,90,36,18,silver)
  g:text('mode','INT',381,257,92,36,18,t.accent,nil,function(v) return {color=v.accent} end)
  g:rect('lower_jaw',132,139,376,39,ink,5,outline(silver,2))
  local function stripes(board,key,top)
    local slashes=M.path()
    local shift=top and 22 or -22
    for i=0,4 do
      local x=55+61*i+(top and 0 or 22)
      slashes:move_to(x,2):line_to(x+31,2):line_to(x+31+shift,37):line_to(x+shift,37):close()
    end
    board:path(key,slashes,cream)
  end
  local fixed=g:group('fixed',at(132,139))
  stripes(fixed,'lower_stripes',false)
  local jaw=g:group('jaw',at(154,137),function(v)
    local p=v.phase%1
    -- Raise slowly, hold for a beat, then snap shut with a short rebound.
    local lift
    if p<.46 then lift=.5-.5*cos(pi*p/.46)
    elseif p<.59 then lift=1
    elseif p<.75 then lift=1-((p-.59)/.16)^2
    elseif p<.84 then lift=.08*sin(pi*(p-.75)/.09)
    else lift=0 end
    return {rotation=-13*v.value*lift}
  end)
  jaw:rect('upper_jaw',-22,-39,376,39,ink,5,outline(silver,2))
  local panel=jaw:group('moving',at(-22,-39))
  stripes(panel,'upper_stripes',true)
  jaw:rect('top_mark',-5,-35,34,31,t.accent,3,nil,accent)
  g:path('hinge','M 130 116 L 158 116 L 187 175 L 130 175 Z',steel,outline(ink,3))
  g:circle('pivot',154,137,8,ink,outline(silver,3))
  g:circle('bolt',144,162,5,silver)
  g:circle('bolt_right',167,162,5,silver)
  g:path('impact','M 524 119 L 540 105 M 530 138 L 558 138 M 524 157 L 540 171',nil,outline(t.accent,6),
    function(v) return {stroke=v.accent,opacity=v.value*math.max(0,1-math.abs(v.phase%1-.77)*16)} end)
end,{speed=.53,value=.9,label='SCENE 01'}))

H.named('metronome',D.builder(function(g,t)
  feet(g,222,320,196)
  g:path('cabinet','M 207 314 L 281 37 Q 284 24 296 24 L 344 24 Q 356 24 359 37 L 433 314 Z','#8a4536',outline('#ef9561',4))
  g:path('veneer','M 217 305 L 288 39 L 352 39 L 423 305 Z','#ba603b')
  g:path('scale','M 254 244 L 293 48 L 347 48 L 386 244 Z',ink,outline(gold,4))
  g:path('inlay','M 302 54 L 285 234 L 355 234 L 338 54 Z',cream)
  local ticks=M.path()
  for i=0,20 do
    local y=61+i*8
    local x=300-i*.72
    local size=i%4==0 and 13 or 6
    ticks:move_to(x,y):line_to(x+size,y):move_to(640-x,y):line_to(640-x-size,y)
  end
  g:path('ticks',ticks,nil,outline('#8a4536',2))
  g:rect('base',199,301,242,26,'#8a4536',7,outline(orange,4))
  g:rect('trim',209,305,222,5,gold,2)
  g:rect('plaque',275,260,90,29,ink,5,outline(gold,2))
  g:path('emblem','M 298 274 L 308 274 L 314 268 L 322 281 L 329 274 L 342 274',nil,outline(t.accent,3),
    function(v) return {stroke=v.accent} end)
  local arm=g:group('pendulum',at(320,236),function(v) return {rotation=28*sin(v.turn)} end)
  arm:rect('rod',-5,-213,10,227,silver,4,outline(slate,2))
  arm:circle('tip',0,-207,7,gold,outline(ink,2))
  local weight=arm:group('weight',nil,function(v) return {y=-65-112*v.value} end)
  weight:path('brass','M -25 -12 L 25 -12 L 18 14 L -18 14 Z',gold,outline(ink,3))
  weight:rect('edge',-24,-11,48,6,cream,2)
  weight:rect('index',-19,0,38,6,t.accent,2,nil,accent)
  g:circle('pivot',320,236,18,gold,outline(ink,4))
  g:circle('screw',320,236,9,'#b55b30')
  g:path('slot','M 315 236 L 325 236',nil,outline(cream,3))
end,{speed=.84,value=.55}))

H.named('newtons_cradle',D.builder(function(g,t)
  g:rect('base',40,288,560,43,slate,12,outline(steel,3))
  g:rect('top',40,281,560,27,steel,11,outline(silver,2))
  g:rect('inset',74,288,492,11,ink,5)
  local stand='M 56 293 L 56 70 Q 56 40 90 40 L 550 40 Q 584 40 584 70 L 584 293'
  g:path('stand',stand,nil,outline(steel,18))
  g:path('edge',stand,nil,outline(silver,6))
  g:rect('trim',203,314,234,8,t.accent,3,nil,accent)
  for i=1,5 do
    local x=320+(i-3)*58
    g:rect('collar_'..i,x-13,26,26,28,slate,5,outline(silver,2))
    -- Only one end bob can leave the group at a time. At the zero
    -- crossing its velocity transfers directly to the opposite bob.
    local function swing(v)
      local angle=34*v.value*sin(v.turn)
      return i==1 and math.max(angle,0) or i==5 and math.min(angle,0) or 0
    end
    local moving=i==1 or i==5
    local arm=g:group('arm_'..i,at(x,47),moving and function(v) return {rotation=swing(v)} end)
    arm:path('strings_'..i,'M -8 0 L 0 186 L 8 0',nil,outline(silver,2.4))
    local bob=arm:group('bob_'..i,at(0,189),moving and function(v) return {rotation=-swing(v)} end)
    bob:circle('ball_'..i,0,0,28.5,ink,outline(steel,1))
    bob:path('metal_'..i,'M -28 0 A 28 28 0 0 1 28 0 Q 5 -10 -28 3 Z',steel)
    bob:path('reflection_'..i,'M -25 7 Q -5 27 24 9 Q 2 41 -25 7 Z',t.accent,nil,accent)
    bob:path('glint_'..i,'M -20 -9 Q -14 -22 -2 -21',nil,outline(cream,5))
  end
end,{speed=.47,value=.85}))

H.named('ferris_wheel',D.builder(function(g,t)
  local wheel=g:group('wheel',at(320,151),spin)
  wheel:circle('rim',0,0,121,clear,outline(gold,6))
  wheel:circle('inner_rim',0,0,97,clear,outline(orange,4))
  wheel:path('spokes',spokes(8,8,121),nil,outline(steel,5))
  wheel:path('lights',spokes(48,111,113),nil,outline(cream,5))
  local lattice=M.path()
  for i=0,7 do
    local a=i*pi/4
    lattice:move_to(121*cos(a),121*sin(a)):line_to(97*cos(a+pi/8),97*sin(a+pi/8))
      :line_to(121*cos(a+pi/4),121*sin(a+pi/4))
  end
  wheel:path('lattice',lattice,nil,outline(orange,2))
  g:path('legs','M 231 321 L 320 151 L 409 321 M 257 272 L 383 272',nil,outline(steel,14))
  g:path('glint','M 231 321 L 320 151 L 409 321',nil,outline(silver,4))
  g:rect('base',168,318,304,19,slate,8,outline(steel,3))
  g:circle('bearing',320,151,26,ink,outline(gold,5))
  g:circle('center',320,151,16,t.accent,nil,accent)
  for i=1,8 do
    local cabin=g:group('cabin_'..i,nil,function(v)
      local a=v.turn+i*pi/4
      return {x=320+121*cos(a),y=151+121*sin(a),rotation=6*v.value*sin(3*a)}
    end)
    cabin:path('frame_'..i,'M -15 27 L -15 11 L 0 0 L 15 11 L 15 27 Z',ink,outline(steel,3))
    cabin:rect('windows_'..i,-12,12,24,12,'#acddeb',2)
    cabin:path('seat_'..i,'M -22 23 L 22 23 L 17 39 L -17 39 Z',i%2==0 and coral or t.accent,outline(ink,2),
      i%2==1 and accent or nil)
    cabin:circle('pivot_'..i,0,0,5,cream,outline(ink,2))
  end
end,{speed=.072,value=.65}))
end
