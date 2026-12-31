
return function(M,H)
local named,finite,size,rect,label,line,root,component=H.named,H.finite,H.size,H.rect,H.label,H.line,H.root,H.component
local function int(v,k,d,lo,hi) v=finite(v,k,d);assert(v%1==0 and v>=lo and v<=hi,k..' out of range');return v end
local function color(v,d) v=v or d;assert(type(v)=='string','color must be a string');return M.text._math_color(v) end
local function boolean(v,k,d) if v==nil then return d end;assert(type(v)=='boolean',k..' must be boolean');return v end
local function fixed(s,w,h,keys)
 assert(s.width==nil or s.width==w,'width is fixed');assert(s.height==nil or s.height==h,'height is fixed')
 for k,v in pairs(keys or {})do assert(s[k]==nil or s[k]==v,k..' is fixed')end
end
local function radial(cx,cy,r,angle) return cx+math.sin(angle)*r,cy-math.cos(angle)*r end
local function hand(cx,cy,length,angle) local x,y=radial(cx,cy,length,angle);return('M %g %g L %g %g'):format(cx,cy,x,y)end
named('analog_clock',function(parent,o,t)
 local w,h=size(o,'width',220),size(o,'height',220);assert(w>40 and h>40,'clock bounds must exceed 40')
 local n=root(parent,o,w,h);local parts={ticks={},numbers={}};local cx,cy=w/2,h/2;local r=math.min(w,h)/2-4
 parts.face=n:ellipse{x=cx-r,y=cy-r,width=r*2,height=r*2,fill=o.face_color or t.surface,stroke=t.border,stroke_width=2}
 for j=0,59 do local a=j*math.pi/30;local x,y=radial(cx,cy,r*.91,a);local xx,yy=radial(cx,cy,r*(j%5==0 and .81 or .87),a);parts.ticks[j+1]=line(n,x,y,xx,yy,t.muted,j%5==0 and 2 or 1)end
 for j=1,12 do local x,y=radial(cx,cy,r*.68,j*math.pi/6);local box=math.min(24,r*.3);parts.numbers[j]=label(n,tostring(j),x-box/2,y-box/2,box,box,t,r*.13,t.foreground,{text_align='center'})end
 parts.hour=line(n,cx,cy,cx,cy-r*.45,t.foreground,5);parts.minute=line(n,cx,cy,cx,cy-r*.65,t.foreground,3);parts.second=line(n,cx,cy,cx,cy-r*.76,t.accent,1.5)
 parts.hub=n:ellipse{x=cx-4,y=cy-4,width=8,height=8,fill=t.accent}
 local c,bind=component(n,parts,o,function(s)
  fixed(s,w,h);local seconds=finite(s.seconds,'seconds',0);local sec=seconds%43200
  return{hour=hand(cx,cy,r*.45,sec/43200*2*math.pi),minute=hand(cx,cy,r*.65,sec/3600*2*math.pi),second=hand(cx,cy,r*.76,sec/60*2*math.pi),color=color(s.hand_color,t.foreground),accent=color(s.second_color,t.accent),show=boolean(s.show_seconds,'show_seconds',true)}
 end)
 bind(parts.hour,function(v)return{data=v.hour,stroke=v.color}end);bind(parts.minute,function(v)return{data=v.minute,stroke=v.color}end);bind(parts.second,function(v)return{data=v.second,stroke=v.accent,opacity=v.show and 1 or 0}end);bind(parts.hub,function(v)return{fill=v.accent}end);return c
end)
named('thermometer',function(parent,o,t)
 local w,h=size(o,'width',140),size(o,'height',280);assert(w>80 and h>100,'thermometer needs width >80 and height >100')
 local n=root(parent,o,w,h);local parts={ticks={},labels={}};local cx=w*.32;local top,bottom=20,h-65;local span=bottom-top;local tube=math.min(16,w*.12);local bulb=tube*.9
 parts.tube=rect(n,cx-tube/2,top,tube,span+10,t.surface_alt,tube/2);parts.fill=rect(n,cx-tube*.3,bottom,tube*.6,0,t.accent,tube*.3)
 parts.bulb=n:ellipse{x=cx-bulb,y=bottom-bulb/2,width=bulb*2,height=bulb*2,fill=t.accent}
 for i=0,4 do local y=bottom-span*i/4;parts.ticks[i+1]=line(n,cx+tube,y,cx+tube+7,y,t.muted,1);parts.labels[i+1]=label(n,'',cx+tube+12,y-10,w-cx-tube-14,20,t,11,t.muted)end
 parts.value=label(n,'',0,h-35,w,30,t,20,t.foreground,{text_align='center'})
 local c,bind=component(n,parts,o,function(s)
  fixed(s,w,h);local lo,hi=finite(s.min,'min',-20),finite(s.max,'max',50);assert(hi>lo,'max must exceed min');finite(hi-lo,'temperature domain span');local value=finite(s.value,'value',20);assert(value>=lo and value<=hi,'temperature outside domain')
  local unit=s.unit or '°C';assert(type(unit)=='string' and #unit<=16,'unit must be a short string');local decimals=int(s.decimals,'decimals',0,0,3)
  local labels={};for i=0,4 do labels[i+1]=('%g'):format(lo+(hi-lo)*i/4)end
  return{p=(value-lo)/(hi-lo),text=('%.'..decimals..'f%s'):format(value,unit),labels=labels,color=color(s.color,t.accent)}
 end)
 bind(parts.fill,function(v)return{height=span*v.p,y=bottom-span*v.p,fill=v.color}end);bind(parts.bulb,function(v)return{fill=v.color}end);bind(parts.value,function(v)return{text=v.text}end)
 for i,node in ipairs(parts.labels)do bind(node,function(v)return{text=v.labels[i]}end)end;return c
end)
named('battery_indicator',function(parent,o,t)
 local w,h=size(o,'width',260),size(o,'height',110);assert(w>=120 and h>60,'battery requires width >= 120 and height > 60');local count=int(o.segments,'segments',5,1,32)
 local n=root(parent,o,w,h);local parts={segments={}};local bh=h-33;local bodyW=w-18;local pad=7;local gap=4;local sw=(bodyW-pad*2-gap*(count-1))/count;assert(sw>0,'too many battery segments for width')
 parts.body=rect(n,0,0,bodyW,bh,t.surface,7,{stroke=t.border,stroke_width=2});parts.terminal=rect(n,bodyW+2,bh*.3,10,bh*.4,t.border,3)
 for i=1,count do parts.segments[i]=rect(n,pad+(i-1)*(sw+gap),pad,sw,bh-pad*2,t.accent,2)end
 parts.value=label(n,'',0,bh+3,bodyW,27,t,18,t.foreground,{text_align='center'})
 parts.charging=n:path{x=bodyW-28,y=bh+4,data='M 14 0 L 2 13 L 10 13 L 6 23 L 20 9 L 12 9 Z',fill=t.accent}
 local c,bind=component(n,parts,o,function(s)
  fixed(s,w,h,{segments=count});local charge=finite(s.charge,'charge',1);assert(charge>=0 and charge<=1,'charge must be 0 to 1')
  return{charge=charge,charging=boolean(s.charging,'charging',false),color=color(s.color,charge<=.2 and t.error or t.accent),inactive=color(s.inactive_color,t.surface_alt)}
 end)
 for i,node in ipairs(parts.segments)do bind(node,function(v)local amount=math.max(0,math.min(1,v.charge*count-i+1));return{fill=amount>0 and v.color or v.inactive,opacity=amount>0 and (.25+.75*amount) or 1}end)end
 bind(parts.value,function(v)return{text=('%d%%'):format(math.floor(v.charge*100+.5)),width=v.charging and bodyW-36 or bodyW}end);bind(parts.charging,function(v)return{opacity=v.charging and 1 or 0,fill=v.color}end);return c
end)
named('compass',function(parent,o,t)
 local w,h=size(o,'width',240),size(o,'height',240);assert(w>70 and h>70,'compass bounds too small');local n=root(parent,o,w,h);local parts={ticks={},cardinals={}};local cx,cy=w/2,h/2-10;local r=math.min(w,h-20)/2-4
 parts.face=n:ellipse{x=cx-r,y=cy-r,width=r*2,height=r*2,fill=o.face_color or t.surface,stroke=t.border,stroke_width=2}
 for j=0,31 do local a=j*math.pi/16;local x,y=radial(cx,cy,r*.93,a);local xx,yy=radial(cx,cy,r*.85,a);parts.ticks[j+1]=line(n,x,y,xx,yy,t.border,1)end
 for i,letter in ipairs{'N','E','S','W'}do local x,y=radial(cx,cy,r*.69,(i-1)*math.pi/2);local box=math.min(26,r*.4);parts.cardinals[i]=label(n,letter,x-box/2,y-box/2,box,box,t,r*.17,i==1 and t.accent or t.muted,{text_align='center'})end
 parts.needle=n:path{data='',fill=t.accent};parts.tail=n:path{data='',fill=t.muted};parts.hub=n:ellipse{x=cx-4,y=cy-4,width=8,height=8,fill=t.foreground}
 parts.value=label(n,'',0,h-27,w,25,t,17,t.foreground,{text_align='center'})
 local c,bind=component(n,parts,o,function(s)
  fixed(s,w,h);local heading=finite(s.heading,'heading',0)%360;local a=heading*math.pi/180;local x,y=radial(cx,cy,r*.55,a);local bx,by=radial(cx,cy,r*.09,a+math.pi/2);local dx,dy=radial(cx,cy,r*.09,a-math.pi/2);local tx,ty=radial(cx,cy,r*.4,a+math.pi)
  local function triangle(x1,y1)return('M %g %g L %g %g L %g %g Z'):format(x1,y1,bx,by,dx,dy)end
  return{needle=triangle(x,y),tail=triangle(tx,ty),text=('%03d°'):format(math.floor(heading+.5)%360),color=color(s.needle_color,t.accent),tail_color=color(s.tail_color,t.muted)}
 end)
 bind(parts.needle,function(v)return{data=v.needle,fill=v.color}end);bind(parts.tail,function(v)return{data=v.tail,fill=v.tail_color}end);bind(parts.value,function(v)return{text=v.text}end);return c
end)
local glyphs={['0']='abcdef',['1']='bc',['2']='abdeg',['3']='abcdg',['4']='bcfg',['5']='acdfg',['6']='acdefg',['7']='abc',['8']='abcdefg',['9']='abcdfg',['-']='g',[' ']=''}
named('segmented_display',function(parent,o,t)
 local w,h=size(o,'width',420),size(o,'height',120);assert(w>20 and h>20,'display bounds too small');local digits=int(o.digits,'digits',6,1,32);local n=root(parent,o,w,h);local parts={digits={}}
 local cell=w/digits;local thick=math.min(h*.075,cell*.11);local dw=cell*.72;local dh=h*.84;local top=(h-dh)/2;local left=cell*.1;assert(dw>thick*3,'digit cells too narrow')
 local geo={{left+thick,top,dw-2*thick,thick},{left+dw-thick,top+thick,thick,dh/2-thick*1.5},{left+dw-thick,top+dh/2+thick*.5,thick,dh/2-thick*1.5},{left+thick,top+dh-thick,dw-2*thick,thick},{left,top+dh/2+thick*.5,thick,dh/2-thick*1.5},{left,top+thick,thick,dh/2-thick*1.5},{left+thick,top+dh/2-thick/2,dw-2*thick,thick}}
 for i=1,digits do local p={segments={}};for j,g in ipairs(geo)do p.segments[j]=rect(n,(i-1)*cell+g[1],g[2],g[3],g[4],t.accent,thick*.3)end;p.decimal=n:ellipse{x=(i-1)*cell+cell*.89,y=top+dh-thick,width=thick,height=thick,fill=t.accent};parts.digits[i]=p end
 local c,bind=component(n,parts,o,function(s)
  fixed(s,w,h,{digits=digits});local value=s.value;if value==nil then value='0' end
  if type(value)=='number' then finite(value,'value');local decimals=int(s.decimals,'decimals',0,0,8);value=('%.'..decimals..'f'):format(value)end
  assert(type(value)=='string' and #value<=128,'display value must be a number or short string');local cells={};local decimalSeen=false
  for j=1,#value do local ch=value:sub(j,j);if ch=='.' then assert(#cells>0 and not decimalSeen,'decimal must follow a digit and occur once');assert(cells[#cells].ch:match('%d'),'decimal must follow a digit');cells[#cells].dot=true;decimalSeen=true
   else assert(glyphs[ch]~=nil,'display supports digits, minus, spaces and one decimal');assert(ch~='-' or #cells==0,'minus must be leading');cells[#cells+1]={ch=ch,dot=false}end end
  assert(#cells<=digits,'display exceeds digits');local out={};local offset=digits-#cells;for i=1,digits do out[i]=cells[i-offset] or {ch=' ',dot=false}end
  return{cells=out,color=color(s.color,t.accent),inactive=color(s.inactive_color,t.surface_alt)}
 end)
 for i,p in ipairs(parts.digits)do for j,node in ipairs(p.segments)do bind(node,function(v)local ch=v.cells[i].ch;local on=glyphs[ch]:find(('abcdefg'):sub(j,j),1,true);return{fill=on and v.color or v.inactive}end)end;bind(p.decimal,function(v)return{fill=v.cells[i].dot and v.color or v.inactive}end)end;return c
end)
end
