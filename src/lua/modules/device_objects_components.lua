
return function(M,H,D)
local pi,sin,cos=math.pi,math.sin,math.cos
local ink,slate,metal,silver='#162237','#354760','#798BA1','#D7E2EA'
local ivory,red,gold='#FFF1CF','#EB5044','#FFC064'
local function line(c,w) return {stroke=c,stroke_width=w} end
local function accent(v) return {fill=v.accent} end
local function label(v) return {text=v.label} end
local function at(x,y) return {x=x,y=y} end
local function ease(x)
  x=math.max(0,math.min(x,1))
  return x*x*(3-2*x)
end
local function feet(g,x,y,w)
  g:rect('left_foot',x,y,48,16,slate,5)
  g:rect('right_foot',x+w-48,y,48,16,slate,5)
end

H.named('desk_fan',D.builder(function(g,t)
  local teal,dark='#31B6AD','#18777E'
  g:rect('sole',194,310,252,23,slate,11)
  g:path('stand','M206 316 Q212 289 269 289 L293 206 H347 L371 289 Q428 289 434 316 Z',dark,line(silver,3))
  g:rect('trim',242,297,156,10,teal,5)
  g:rect('switch',259,294,22,15,t.accent,4,nil,function(v)return {x=247+124*v.value,fill=v.accent}end)
  g:rect('yoke',162,123,316,39,slate,12,line(silver,3))
  g:circle('back',320,149,126,'#701A3948',line(metal,6))
  local rotor=g:group('rotor',at(320,149),function(v)return {rotation=v.phase*360*v.value}end)
  for i=1,3 do
    local blade=rotor:group('vane_'..i,{rotation=120*i})
    blade:path('blade_'..i,'M-16 -6 Q-78 -94 -26 -105 C20 -120 83 -78 67 -49 Q60 -33 23 -21 L13 10 Z',teal,line(dark,3))
    blade:path('rim_'..i,'M-40 -76 Q-31 -123 42 -82',nil,line('#8AEADC',5))
    blade:path('shadow_'..i,'M-13 -3 L17 -20 Q73 -46 69 -56 Q77 -38 21 -16 L12 12Z',dark)
  end
  local guard=M.path()
  for i=1,20 do
    local a=i*pi/10
    guard:move_to(24*cos(a),24*sin(a)):line_to(127*cos(a),127*sin(a))
  end
  g:path('guard',guard,nil,{x=320,y=149,stroke=silver,stroke_width=2.4})
  for i,r in ipairs{59,97,127} do g:circle('wire_'..i,320,149,r,nil,line(silver,i==3 and 5 or 2.5)) end
  g:circle('hub',320,149,29,dark,line(silver,4))
  g:circle('badge',320,149,18,t.accent,nil,accent)
  g:path('emblem','M311 154 L317 144 L323 154 L329 144',nil,line(ink,3))
  for i=1,6 do
    local side=i%2==1 and -1 or 1
    local y=86+math.floor((i-1)/2)*64
    g:rect('air_'..i,0,y,44,4,silver,2,nil,function(v)
      local f=(v.phase*2+i*.377)%1
      return {x=298+side*(174+65*f),opacity=.65*v.value*sin(pi*f)^2}
    end)
  end
end,{speed=1.36,value=.72}))

H.named('transistor_radio',D.builder(function(g,t)
  g:path('antenna','M429 111 L555 22',nil,line(metal,7))
  g:path('aerial','M493 66 L555 22',nil,line(silver,4))
  g:circle('tip',555,22,6,silver)
  g:path('handle','M156 114 V74 Q156 44 188 44 H452 Q484 44 484 74 V114',nil,line('#A04C38',16))
  g:path('handle_trim','M178 40 H462',nil,line('#ED9260',5))
  feet(g,134,308,372)
  g:rect('body',96,89,448,223,'#B05233',25)
  g:rect('face',96,81,448,223,gold,25,line(ivory,4))
  g:rect('grille',114,100,184,184,'#512E34',22)
  g:circle('cone',206,192,82,ink,line('#FF9866',3))
  local speaker=g:group('speaker',at(206,192),function(v)
    return {scale=.9+v.value*.09*(sin(4*v.turn)+cos(7*v.turn))}
  end)
  speaker:circle('rim',0,0,57,slate,line(metal,3))
  speaker:circle('center',0,0,31,'#512E34',line('#EFA568',3))
  for i=1,15 do g:rect('bar_'..i,113,104+11*i,186,5,gold,2) end
  g:rect('panel',313,100,214,97,ink,13)
  local ticks=M.path()
  for i=0,40 do
    local x=331+i*4.4
    ticks:move_to(x,143):line_to(x,143-(i%10==0 and 15 or 8))
  end
  g:path('ticks',ticks,nil,line(ivory,1.8))
  for i=0,4 do g:text('band_'..i,tostring(88+5*i),315+44*i,104,32,22,13,ivory,{font_family=t.mono_family}) end
  g:rect('scale',329,144,181,3,t.accent,1,nil,accent)
  g:text('label','',330,159,180,23,17,t.accent,{font_family=t.mono_family},function(v)return {text=v.label,color=v.accent}end)
  local function tune(v)return v.value+.12*math.min(v.value,1-v.value)*sin(v.turn)end
  g:rect('needle',333,107,4,49,red,2,nil,function(v)return {x=329+176*tune(v)}end)
  for i,x in ipairs{351,489} do
    g:circle('knob_'..i,x,249,33,'#9E5136')
    g:circle('cap_'..i,x,245,30,ivory,line(ink,3))
    g:rect('pointer_'..i,x-2,218,4,14,ink,2,{anchor_x=2,anchor_y=27},function(v)
      return {rotation=i==1 and -135+270*v.value or -135+270*tune(v)}
    end)
  end
  for i=1,5 do
    g:rect('vu_'..i,390+10*i,240,6,15,ink,3,nil,function(v)
      local h=6+v.value*(23+19*sin(i*1.4+v.turn*3))
      return {height=h,y=264-h}
    end)
  end
end,{speed=.46,value=.63,label='FM STEREO'}))

H.named('dot_matrix_printer',D.builder(function(g,t)
  local resin,shade='#E4DCCE','#B3AFAF'
  feet(g,123,314,394)
  g:rect('rear',108,118,424,124,shade,14)
  g:rect('well',133,128,374,64,slate,9)
  g:rect('sheet',177,26,286,177,'#FFF9ED',3,line('#BACBDC',2))
  -- Feed paper while the carriage pauses at either end of its travel.
  local function sweep(v) return (v.phase*2)%1 end
  local function feed(v) return 20*ease((sweep(v)-.76)/.24) end
  for i=1,8 do
    local y=46+20*(i-1)
    local rowGroup=g:group('row_'..i,nil,function(v)
      return {y=y-feed(v),opacity=ease((y-feed(v)-34)/8)}
    end)
    for j,x in ipairs{187,453} do rowGroup:circle('hole_'..j..'_'..i,x,0,4,metal) end
    rowGroup:rect('rule_'..i,198,-2,244,1,'#C5DDDD')
    local function row(v)
      local f=math.floor(v.phase*2)
      local full=.52+.48*math.abs(sin((i+f)*pi/5))
      local extent=i<7 and full or i==7 and math.min(full,ease(sweep(v)/.76)) or 0
      local width=226*v.value*extent
      local right=(i+f)%2==0
      return {x=320-113*v.value+(right and 226*v.value-width or 0),width=math.max(.1,width),opacity=width>0 and 1 or 0}
    end
    rowGroup:rect('line_'..i,207,-10,80,5,slate,1,nil,row)
  end
  g:rect('perforation_l',197,26,2,170,'#A1BACB')
  g:rect('perforation_r',441,26,2,170,'#A1BACB')
  g:rect('rail',118,160,404,11,metal,5,line(silver,2))
  local head=g:group('head',nil,function(v)
    local progress=ease(sweep(v)/.76)
    if v.phase%1>=.5 then progress=1-progress end
    return {x=207+226*(.5+(progress-.5)*v.value),y=157}
  end)
  head:rect('pin',-13,-14,26,18,slate,4)
  head:rect('cartridge',-30,-5,60,42,ink,7,line(metal,3))
  head:rect('stripe',-20,5,40,8,t.accent,3,nil,accent)
  g:rect('base',81,180,478,138,shade,13)
  g:rect('deck',81,180,478,112,resin,13)
  g:rect('lip',81,183,478,17,ivory,7)
  g:rect('mouth',123,209,258,60,slate,8)
  for i=1,5 do g:rect('vent_'..i,128,207+10*i,248,4,ink,2) end
  g:text('label','',405,206,136,24,16,ink,{font_family=t.mono_family},label)
  g:rect('control',402,239,138,34,ink,8)
  for i=1,3 do g:rect('key_'..i,397+i*22,247,16,16,i==1 and red or resin,3) end
  g:circle('lamp',516,256,7,t.accent,nil,function(v)
    return {fill=v.accent,opacity=.65+.35*sin(7*v.turn)}
  end)
end,{speed=.48,value=1,label='MATRIX 24'}))

end
