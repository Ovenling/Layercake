
return function(M,H,D)
local sin,cos=math.sin,math.cos
local brass,cream,ink='#CF8641','#FFE4A6','#172238'
local function line(c,w) return {stroke=c,stroke_width=w} end

H.named('seismograph',D.builder(function(g,t)
  g:rect('case',60,46,520,275,'#466080',24,line('#809DBB',4))
  g:rect('bed',85,73,470,205,ink,12)
  g:rect('paper',108,89,426,177,'#F6E9CB',2)
  local function signal(v,x)
    local a=(x-447)/48+v.turn
    return 177-v.value*(.12+.88*(.5+.5*cos(a))^4)*
      (38*sin(13*a)+21*sin(22*a)+11*sin(31*a))
  end
  for i=1,7 do g:rect('row'..i,108,88+22*i,426,1,'#D2B9A5') end
  for i=0,17 do g:rect('column'..i,124+22*i,89,1,177,'#D2B9A5') end
  g:path('trace','M0 0',nil,line('#BE3842',2.6),function(v)
    local p=M.path():move_to(109,signal(v,109))
    for x=110,447 do p:line_to(x,signal(v,x)) end
    return {data=p}
  end)
  for i,x in ipairs{93,514} do
    g:rect('roller'..i,x,81,30,193,'#8DA2B3',12)
    g:rect('glint'..i,x+6,88,7,180,'#D3DDE2',3)
  end
  g:path('arm','M0 0',nil,line(ink,11),function(v)
    return {data=M.path():move_to(539,104):line_to(447,signal(v,447))}
  end)
  g:circle('hinge',539,104,17,brass,line(ink,4))
  g:circle('pen',447,177,7,'#FF6059',line(ink,2),function(v)
    return {y=signal(v,447)-7}
  end)
  g:circle('light',107,299,7,cream,nil,function(v)
    return {fill=v.accent,opacity=.6+.4*sin(5*v.turn)}
  end)
  g:text('channel','',124,282,220,32,14,cream,{font_family=t.mono_family,text_align='left'},
    function(v)return {text=v.label,color=v.accent}end)
  g:rect('slot',429,295,109,7,ink,3)
end,{speed=.23,value=.92,label='CHANNEL 01'}))
end
