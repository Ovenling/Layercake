
return function(M,H,D)
local sin=math.sin
local ink,slate,mist,paper='#192034','#404D68','#97ACC3','#FFF0CE'
local coral,gold='#F36152','#FFBC50'
local function accent(v) return {fill=v.accent} end
local function label(v) return {text=v.label} end
local function line(c,w) return {stroke=c,stroke_width=w} end
local function ease(x)
  x=math.max(0,math.min(1,x))
  return x*x*(3-2*x)
end

H.named('instant_camera',D.builder(function(g)
  -- The print travels behind the front shell, which masks its leading edge.
  local print=g:group('print',{x=239},function(v)
    local f=v.phase%1
    return {y=72+121*(ease((f-.12)/.54)-ease((f-.88)/.12))}
  end)
  print:rect('border',0,0,162,143,paper,3)
  print:rect('sky',8,8,146,104,coral,2)
  print:circle('sun',110,54,25,gold)
  print:path('peaks','M8 88 L55 44 L124 108 L154 90 V112 H8Z','#643768')
  print:path('ridge','M8 86 L49 103 L89 75 L154 88 V112 H8Z',ink)
  print:text('caption','',9,113,144,27,13,ink,nil,label)
  g:rect('shutter',195,41,58,26,coral,8)
  g:rect('shell',154,54,332,163,paper,20)
  g:rect('lower',154,144,332,72,slate,12)
  g:rect('top_trim',173,143,294,12,slate)
  for i,c in ipairs{coral,gold,'#7CC7A7','#5A8ADB'} do
    g:rect('stripe'..i,167+10*i,98,10,45,c)
  end
  g:rect('finder',397,70,68,51,ink,10)
  g:rect('glass',405,78,52,35,'#467594',5)
  g:rect('glint',411,82,24,5,mist,2)
  g:rect('flash',174,69,65,26,mist,7)
  g:rect('bulb',179,74,55,16,'#FFFFFF',4,nil,function(v)
    return {opacity=.4+.6*math.exp(-600*(v.phase%1-.1)^2)}
  end)
  g:circle('rim',318,126,68,ink)
  g:circle('lens',318,126,55,slate,line(mist,3))
  g:circle('iris',318,126,45,ink,{anchor_x=45,anchor_y=45},
    function(v)return {scale=.98-.85*math.exp(-500*(v.phase%1-.08)^2)}end)
  g:circle('reflection',301,111,12,paper,{opacity=.85},accent)
  g:circle('spot',333,145,6,mist)
  g:rect('outlet',211,197,218,19,ink,7)
  g:path('burst','M171 47 L151 25 M153 63 L127 57 M193 35 L188 14',nil,line(paper,6),
    function(v)return {opacity=v.value*math.exp(-180*(v.phase%1-.12)^2)}end)
end,{speed=.27,value=1,label='SUMMER'}))

H.named('typewriter',D.builder(function(g,t)
  local function count(v)
    return math.floor(math.min(1,(v.phase%1)*1.4)*math.min(17,utf8.len(v.label)))
  end
  local pitch=11.45
  local carriage=g:group('carriage',{},function(v)
    return {x=95-count(v)*pitch*(1-ease((v.phase%1-.9)*10))}
  end)
  carriage:rect('platen',111,126,408,34,ink,15)
  carriage:rect('roller_left',101,122,24,42,mist,8)
  carriage:rect('roller_right',510,122,24,42,mist,8)
  carriage:rect('sheet',162,25,312,137,paper,5)
  for i,w in ipairs{200,247,179} do
    carriage:rect('line'..i,188,35+11*i,w,4,'#C7B9A6',2)
  end
  carriage:text('copy','',225,82,241,36,19,ink,{font_family=t.mono_family,text_align='left'},
    function(v)
      local stop=utf8.offset(v.label,count(v)+1)
      return {text=v.label:sub(1,stop-1)}
    end)
  carriage:rect('cursor',225,89,3,23,coral,1,nil,function(v)
    return {x=225+pitch*count(v),opacity=.5+.5*sin(12*v.turn)}
  end)
  g:rect('base',111,265,418,62,ink,18)
  g:path('case','M143 168 Q145 152 164 152 H476 Q495 152 497 168 L529 288 Q533 312 506 312 H134 Q107 312 111 288Z',coral,nil,accent)
  g:rect('bank',145,190,350,96,slate,12)
  g:rect('ribbon',182,151,276,27,ink,10)
  for i=0,1 do
    g:circle('spool'..i,206+228*i,164,19,slate,line(ink,5))
    g:circle('bearing'..i,206+228*i,164,6,paper)
  end
  g:rect('hammer',315,130,10,40,coral,3,nil,function(v)
    return {y=140-22*v.value*math.max(0,sin(v.turn*18))^5}
  end)
  for row,keys in ipairs{'QWERTYUIOP','ASDFGHJKL','ZXCVBNM,.'} do
    for i=1,#keys do
      local x,y=320+33*(i-(#keys+1)/2),181+28*row
      local letter=keys:sub(i,i)
      local key=g:group('key_'..letter,{x=x,y=y},function(v)
        local n=count(v)
        local pos=n>0 and utf8.offset(v.label,n)
        local down=pos and v.phase%1<.72 and v.label:sub(pos,pos):upper()==letter
        return {y=y+(down and v.value*5 or 0),scale=down and .86 or 1}
      end)
      key:circle('cap_'..letter,0,0,11,paper,line(ink,3))
      key:text('letter_'..letter,letter,-10,-10,20,20,12,ink)
    end
  end
  g:rect('space',228,287,184,15,ink,6)
end,{speed=.21,value=.85,label='ON THE RECORD'}))

H.named('rubber_stamp',D.builder(function(g,t)
  local function strike(v)
    local f=v.phase%1
    return ease((f-.18)/.16)-ease((f-.39)/.28)
  end
  g:rect('shadow',106,224,428,104,slate,8)
  g:rect('paper',99,215,438,103,paper,8)
  for i=0,3 do
    g:rect('rule'..i,120,234+i*17,61-i*6,4,'#C0B69F',2)
    g:rect('stub'..i,460,235+i*17,44,4,'#C0B69F',2)
  end
  local mark=g:group('mark',{x=319,y=264,rotation=-6},function(v)
    local f=v.phase%1
    return {opacity=v.value*ease((f-.32)/.025)*(1-ease((f-.83)/.17))}
  end)
  mark:rect('seal',-108,-32,216,64,'#00000000',7,line('#C63E39',5))
  mark:rect('inner',-101,-25,202,50,'#00000000',3,line('#C63E39',1))
  mark:text('word','',-95,-25,190,50,30,'#C63E39',{font_family=t.mono_family},label)
  local stamp=g:group('stamp',{x=320},function(v)
    local hit=strike(v)
    return {y=36+121*hit,rotation=-5*(1-hit),scale_y=1-.11*hit^6}
  end)
  stamp:path('handle','M-65 100 Q-20 66 -50 40 C-88 -10 88 -10 50 40 Q20 66 65 100Z','#A14338')
  stamp:path('shine','M-24 67 Q-24 52 -32 33 Q-46 10 4 13',nil,line('#FB9464',10))
  stamp:rect('wood',-115,82,230,48,'#DB8050',11)
  stamp:rect('trim',-106,90,212,6,gold,3)
  stamp:rect('pad',-106,121,212,16,ink,5)
  stamp:rect('rubber',-97,134,194,8,coral,2,nil,accent)
  for i=-1,1,2 do
    g:path('impact'..i,'M0 0 L27 -22 M9 18 L41 15',nil,
      {x=320+i*145,y=175,scale_x=i,stroke=gold,stroke_width=7},
      function(v)return {opacity=strike(v)^7}end)
  end
end,{speed=.4,value=.95,label='APPROVED'}))
end
