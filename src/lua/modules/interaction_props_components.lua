
return function(M,H)
local U=require('layercake.motion_props_helpers')(M,H)
local function palette(s,t)
 return{ink=U.color(s.color,t.foreground),muted=U.color(s.muted_color,t.muted),accent=U.color(s.accent,t.accent),
  surface=U.color(s.surface_color,t.surface),alt=U.color(s.secondary_color,t.surface_alt),border=U.color(s.border_color,t.border)}
end
local common={x=true,y=true,width=true,height=true,opacity=true,name=true,font_size=true,font_family=true,font_weight=true,
 at=true,duration=true,progress=true,color=true,muted_color=true,accent=true,surface_color=true,secondary_color=true,border_color=true,title=true}
local function options(s,extra)
 for k in pairs(s)do assert(common[k] or extra[k],'unsupported interaction prop option: '..tostring(k))end
end
local function txt(s,t,value,x,y,w,h,px,color,weight,align,lines)
 return U.text(value,x,y,w,h,t,{font_family=s.font_family or t.font_family,font_size=math.max(8,math.floor(px)),
  font_weight=weight or s.font_weight or 500,color=color,align=align,lines=lines})
end
local function card(n,w,h,t)
 return H.rect(n,1,1,w-2,h-2,t.surface,math.min(24,h*.07),{stroke=t.border,stroke_width=1})
end
local function circle(n,x,y,d,fill)
 return n:ellipse{x=x,y=y,width=d,height=d,fill=fill}
end
local function outline(n,data,color,width)
 return n:path{data=data or 'M 0 0 L 1 0',fill='#00000000',stroke=color,stroke_width=width or 2,stroke_cap='round',stroke_join='round'}
end
local function labels(n,t,keys)
 local p={};for _,k in ipairs(keys)do p[k]=U.label(n,t)end;return p
end
local function connectLabels(p,bind,keys)
 for _,k in ipairs(keys)do bind(p[k],function(v)return v[k]end)end
end
local function normalizedPoint(v,k,d)
 if v==nil then v=d end;U.array(v,k,2,2)
 return{U.number(v[1],k..' x',nil,0,1),U.number(v[2],k..' y',nil,0,1)}
end
local kinds={swipe=true,pinch=true,rotate=true,two_finger_drag=true}
local kindLabels={swipe='Swipe',pinch='Pinch',rotate='Rotate',two_finger_drag='Two-finger drag'}
local function gestureRecord(a,duration)
 assert(type(a)=='table','gestures must contain records')
 local kind=U.string(a.kind,'gesture kind','swipe');assert(kinds[kind],'unsupported gesture kind')
 local at=U.number(a.at,'gesture at',0,0,86400)
 local d=U.number(a.duration,'gesture duration',duration,.001,86400)
 assert(at+d<=duration+1e-9,'gesture extends beyond duration')
 return{kind=kind,at=at,duration=d,from=normalizedPoint(a.from,'from',{.22,.52}),to=normalizedPoint(a.to,'to',{.78,.52}),
  center=normalizedPoint(a.center,'center',{.5,.5}),distance=U.number(a.distance,'distance',.5,.02,1),
  to_distance=U.number(a.to_distance,'to_distance',.18,.02,1),angle=U.number(a.angle,'angle',120,-360,360),
  start_angle=U.number(a.start_angle,'start_angle',-60,-360,360)}
end
local function gestures(s,duration)
 local out={}
 if s.gestures~=nil then
  assert(s.kind==nil,'choose kind or gestures')
  local last=0
  for i,a in ipairs(U.array(s.gestures,'gestures',0,64))do
   out[i]=gestureRecord(a,duration);assert(out[i].at>=last,'gestures must be ordered and nonoverlapping');last=out[i].at+out[i].duration
  end
 elseif s.kind~=nil then
  out[1]=gestureRecord({kind=s.kind,from=s.from,to=s.to,center=s.center,distance=s.distance,to_distance=s.to_distance,
   angle=s.angle,start_angle=s.start_angle},duration)
 else
  for i,kind in ipairs{'swipe','pinch','rotate','two_finger_drag'}do out[i]=gestureRecord({kind=kind,at=(i-1)*duration/4,duration=duration/4},duration)end
 end
 -- Single-gesture geometry is validated even when a schedule overrides it.
 if s.from~=nil then normalizedPoint(s.from,'from')end;if s.to~=nil then normalizedPoint(s.to,'to')end
 if s.center~=nil then normalizedPoint(s.center,'center')end
 for _,k in ipairs{'distance','to_distance'}do if s[k]~=nil then U.number(s[k],k,nil,.02,1)end end
 for _,k in ipairs{'angle','start_angle'}do if s[k]~=nil then U.number(s[k],k,nil,-360,360)end end
 return out
end
local function touch(a,index,q)
 local side=index==1 and -1 or 1
 if a.kind=='pinch'then
  local distance=a.distance+(a.to_distance-a.distance)*q
  return a.center[1]+side*distance/2,a.center[2]
 elseif a.kind=='rotate'then
  local angle=(a.start_angle+a.angle*q)*math.pi/180
  return a.center[1]+side*math.cos(angle)*a.distance/2,a.center[2]+side*math.sin(angle)*a.distance/2
 else
  return a.from[1]+(a.to[1]-a.from[1])*q,a.from[2]+(a.to[2]-a.from[2])*q+(a.kind=='two_finger_drag' and side*.09 or 0)
 end
end
H.named('gesture_demonstrator',function(parent,o,t)
 local extra={kind=true,gestures=true,from=true,to=true,center=true,distance=true,to_distance=true,angle=true,start_angle=true,
  contact_radius=true,show_trails=true,show_grid=true}
 return U.build(parent,o,t,640,420,280,240,function(s,ctx,w,h)
  options(s,extra);local p=palette(s,t);local elapsed,duration=U.elapsed(s,ctx);local schedule=gestures(s,duration)
  local radius=U.number(s.contact_radius,'contact_radius',math.min(48,math.min(w,h)*.035),2,48)
  local showTrails=U.boolean(s.show_trails,'show_trails',true);local showGrid=U.boolean(s.show_grid,'show_grid',true)
  local board={x=w*.08,y=h*.21,width=w*.84,height=h*.57}
  local v={palette=p,contacts={},rings={},trails={},guides={},grid_opacity=showGrid and .28 or 0}
  local current=0
  for i,a in ipairs(schedule)do if elapsed>=a.at then current=i else break end end
  local a=schedule[math.max(1,current)];local phase=a and U.clamp((elapsed-a.at)/a.duration)or 0
  local q=U.smooth((phase-.12)/.66)
  local down=a~=nil and current>0 and phase>=.08 and phase<.88
  local visible=a and(a.kind=='swipe' and 1 or 2)or 0
  local status=not a and 'No gestures' or current==0 and 'Ready' or phase<.08 and 'Approach' or down and 'Contact' or phase<1 and 'Release' or 'Complete'
  v.title=txt(s,t,U.string(s.title,'title','Made for touch'),w*.06,h*.06,w*.68,h*.085,(s.font_size or 16)*1.35,p.ink,700)
  v.counter=txt(s,t,#schedule>0 and ('%02d / %02d'):format(math.max(1,current),#schedule)or '—',w*.77,h*.07,w*.17,h*.07,(s.font_size or 16)*.8,p.muted,600,'right')
  v.status=txt(s,t,(a and kindLabels[a.kind]..'  ·  'or '')..status,w*.07,h*.82,w*.86,h*.09,(s.font_size or 16)*.9,p.muted,500,'center')
  local tw,th=board.width*.3,board.height*.5
  local tx,ty,scale,rotation=board.x+(board.width-tw)/2,board.y+(board.height-th)/2,1,0
  if a then
   if a.kind=='pinch'then
    local separation=a.distance+(a.to_distance-a.distance)*q
    scale=math.min(separation/a.distance,.96*math.min(board.width/tw,board.height/th))
   elseif a.kind=='rotate'then rotation=a.angle*q
   else tx=tx+(a.to[1]-a.from[1])*board.width*(q-.5)*.45;ty=ty+(a.to[2]-a.from[2])*board.height*(q-.5)*.45 end
  end
  v.target={x=tx,y=ty,width=tw,height=th,scale=scale,rotation=rotation,anchor_x=tw/2,anchor_y=th/2}
  for i=1,2 do
   local nx,ny=.5,.5;if a then nx,ny=touch(a,i,q)end
   local x,y=board.x+nx*board.width,board.y+ny*board.height
   local active=down and i<=visible
   v.contacts[i]={x=x-radius,y=y-radius,width=radius*2,height=radius*2,fill=p.accent,stroke=p.ink,stroke_width=2,opacity=active and 1 or 0}
   local release=U.clamp((phase-.88)/.12);local r=radius*(1.65+release*.8)
   v.rings[i]={x=x-r,y=y-r,width=r*2,height=r*2,fill='#00000000',stroke=p.accent,stroke_width=1.6,
    opacity=i<=visible and current>0 and phase>=.08 and phase<1 and (down and .45 or (1-release)*.45)or 0}
   local points={}
   if a then for step=0,32 do local px,py=touch(a,i,step/32);points[#points+1]={board.x+px*board.width,board.y+py*board.height}end end
   local data=#points>0 and U.path(points)or 'M 0 0 L 1 0'
   v.trails[i]={data=data,stroke=p.accent,stroke_width=2.5,trim_end=q,opacity=showTrails and i<=visible and q>0 and .8 or 0}
   v.guides[i]={data=data,stroke=p.muted,stroke_width=1,opacity=showTrails and i<=visible and .2 or 0}
  end
  v.progress={width=(w*.86)*elapsed/duration,fill=p.accent}
  return v
 end,function(n,w,h)
  local p={background=card(n,w,h,t)}
  for _,k in ipairs{'title','counter','status'}do p[k]=U.label(n,t)end
  p.board=H.rect(n,w*.08,h*.21,w*.84,h*.57,t.background,16,{stroke=t.border,stroke_width=1})
  p.grid=n:group{}
  for i=1,7 do H.line(p.grid,w*.08+w*.84*i/8,h*.21,w*.08+w*.84*i/8,h*.78,t.border,1)end
  for i=1,4 do H.line(p.grid,w*.08,h*.21+h*.57*i/5,w*.92,h*.21+h*.57*i/5,t.border,1)end
  p.target=n:group{};p.target_card=H.rect(p.target,0,0,w*.84*.3,h*.57*.5,t.accent,14,{stroke=t.accent,stroke_width=2,opacity=.18})
  p.target_art=outline(p.target,('M %g %g L %g %g L %g %g L %g %g L %g %g'):format(w*.84*.045,h*.57*.35,w*.84*.11,h*.57*.18,w*.84*.17,h*.57*.29,w*.84*.21,h*.57*.23,w*.84*.26,h*.57*.35),t.accent,2)
  p.guides={};p.trails={};p.rings={};p.contacts={}
  for i=1,2 do p.guides[i]=outline(n,nil,t.muted,1);p.guides[i]:set{stroke_dash_array='3 6'};p.trails[i]=outline(n,nil,t.accent,2.5)end
  for i=1,2 do p.rings[i]=circle(n,0,0,1,'#00000000');p.contacts[i]=circle(n,0,0,1,t.accent)end
  p.track=H.rect(n,w*.07,h*.94,w*.86,3,t.surface_alt,1.5);p.progress=H.rect(n,w*.07,h*.94,1,3,t.accent,1.5)
  return p
 end,function(p,bind)
  bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end)
  bind(p.board,function(v)return{fill=v.palette.alt,stroke=v.palette.border}end)
  bind(p.grid,function(v)return{opacity=v.grid_opacity}end)
  bind(p.target,function(v)return v.target end)
  bind(p.target_card,function(v)return{fill=v.palette.accent,stroke=v.palette.accent}end)
  bind(p.target_art,function(v)return{stroke=v.palette.accent}end)
  connectLabels(p,bind,{'title','counter','status'})
  for i=1,2 do for _,key in ipairs{'contacts','rings','trails','guides'}do bind(p[key][i],function(v)return v[key][i]end)end end
  bind(p.progress,function(v)return v.progress end);bind(p.track,function(v)return{fill=v.palette.alt}end)
 end,{'kind','gestures','from','to','center','distance','to_distance','angle','start_angle'})
end)

-- Physical key geometry is defined in key units; fitting and native key shapes
-- share the same records so labels, presses, and exposed bounds cannot drift.
local keyboardSizes={tkl={880,390,480,220},full={1080,390,600,220},iso_tkl={880,390,480,220},
 iso={1080,390,600,220},compact={720,320,360,190},split={920,430,540,260}}
local keyNames={ControlLeft='Control',ControlRight='RightControl',ShiftLeft='Shift',ShiftRight='RightShift',
 AltLeft='Alt',AltRight='RightAlt',MetaLeft='Meta',MetaRight='RightMeta',ContextMenu='Menu',
 ArrowLeft='Left',ArrowRight='Right',ArrowUp='Up',ArrowDown='Down',Backquote='backtick',Minus='minus',Equal='equals',
 BracketLeft='left_bracket',BracketRight='right_bracket',Backslash='backslash',Semicolon='semicolon',Quote='apostrophe',
 Comma='comma',Period='period',Slash='slash',NumpadAdd='NumpadPlus',NumpadSubtract='NumpadMinus'}
local function keyName(id)return keyNames[id] or id:match('^Key([A-Z])$') or id:match('^Digit(%d)$') or id end
local function publicKeys(values)
 local out={};for id,value in pairs(values)do out[keyName(id)]=value end
 -- Plus and equals share a key. Keep a single entry during enumeration.
 return setmetatable(out,{__index=function(_,id)if id=='plus'then return out.equals end end})
end
local function keyboardDefinition(kind)
 local out={keys={},known={}}
 local function key(id,label,x,y,w,h,shape,rotation)
  assert(not out.known[id],'duplicate keyboard key')
  local a={id=id,label=label,x=x,y=y,w=w or 1,h=h or 1,shape=shape or 'rounded_rectangle',rotation=rotation or 0}
  out.keys[#out.keys+1]=a;out.known[id]=a
 end
 local function row(y,items)
  local x=0;for _,a in ipairs(items)do key(a[1],a[2],x,y,a[3]);x=x+(a[3]or 1)end
 end
 local function letters(items,text)
  for c in text:gmatch('.')do items[#items+1]={'Key'..c,c}end;return items
 end
 if kind=='split'then
  local left={{{'Escape','Esc'},{'Digit1','1'},{'Digit2','2'},{'Digit3','3'},{'Digit4','4'},{'Digit5','5'}},
   letters({{'Tab','Tab'}},'QWERT'),letters({{'CapsLock','Caps'}},'ASDFG'),letters({{'ShiftLeft','Shift'}},'ZXCVB')}
  local right={{{'Digit6','6'},{'Digit7','7'},{'Digit8','8'},{'Digit9','9'},{'Digit0','0'},{'Backspace','Back'}},
   letters({},'YUIOP'),letters({},'HJKL'),letters({},'NM')}
  right[2][6]={'Backslash','\\'}
  right[3][5]={'Semicolon',';'};right[3][6]={'Quote',"'"}
  for _,a in ipairs{{'Comma',','},{'Period','.'},{'Slash','/'},{'ShiftRight','Shift'}}do right[4][#right[4]+1]=a end
  local stagger={.28,.12,0,.06,.17,.32}
  local function halfKey(side,id,label,x,y,w,tilt)
   local angle=side=='left' and -9 or 9;local pivot=side=='left' and 2.5 or 12.5
   local cx,cy=x+(w or 1)/2,y+.5;local rad=angle*math.pi/180
   local dx,dy=cx-pivot,cy-2.6
   cx=pivot+dx*math.cos(rad)-dy*math.sin(rad);cy=2.6+dx*math.sin(rad)+dy*math.cos(rad)
   key(id,label,cx-(w or 1)/2,cy-.5,w,1,nil,angle+(tilt or 0))
  end
  for y,items in ipairs(left)do for col,a in ipairs(items)do halfKey('left',a[1],a[2],col-1,y-1+stagger[col])end end
  for y,items in ipairs(right)do for col,a in ipairs(items)do halfKey('right',a[1],a[2],9+col-1,y-1+stagger[7-col])end end
  for col,a in ipairs{{'ControlLeft','Ctrl'},{'MetaLeft','Meta'},{'AltLeft','Alt'}}do halfKey('left',a[1],a[2],col-1,4.4)end
  for col,a in ipairs{{'AltRight','Alt'},{'MetaRight','Meta'},{'ControlRight','Ctrl'}}do halfKey('right',a[1],a[2],11+col,4.4)end
  for _,a in ipairs{{'Backquote','`',3.2,4.6,1,10},{'Minus','−',4.35,4.85,1,18},{'Equal','=',5.5,5.2,1,26},
   {'Space','',3.7,6.0,2.2,16}}do halfKey('left',table.unpack(a))end
  for _,a in ipairs{{'BracketLeft','[',10.8,4.6,1,-10},{'BracketRight',']',9.65,4.85,1,-18},
   {'ContextMenu','Menu',8.5,5.2,1,-26},{'Enter','Enter',9.1,6.0,2.2,-16}}do halfKey('right',table.unpack(a))end
 else
  local iso=kind=='iso' or kind=='iso_tkl';local compact=kind=='compact';local dy=compact and -1.25 or 0
  if not compact then
   key('Escape','Esc',0,0)
   -- The function row ends at the same 15-unit edge as Backspace.
   for i=1,12 do key('F'..i,'F'..i,2+(i-1)+(i>4 and .5 or 0)+(i>8 and .5 or 0),0)end
   for i,a in ipairs{{'PrintScreen','PrtSc'},{'ScrollLock','ScrLk'},{'Pause','Pause'}}do key(a[1],a[2],14.5+i,0)end
  end
  local numbers={{compact and 'Escape' or 'Backquote',compact and 'Esc' or '`'}}
  for i=1,10 do numbers[#numbers+1]={'Digit'..i%10,tostring(i%10)}end
  for _,a in ipairs{{'Minus','−'},{'Equal','='},{'Backspace','Back',2}}do numbers[#numbers+1]=a end
  row(1.25+dy,numbers)
  local qwerty=letters({{'Tab','Tab',1.5}},'QWERTYUIOP')
  qwerty[#qwerty+1]={'BracketLeft','['};qwerty[#qwerty+1]={'BracketRight',']'}
  if not iso then qwerty[#qwerty+1]={'Backslash','\\',1.5}end
  row(2.25+dy,qwerty)
  local home=letters({{'CapsLock','Caps',1.75}},'ASDFGHJKL')
  home[#home+1]={'Semicolon',';'};home[#home+1]={'Quote',"'"}
  home[#home+1]=iso and {'Backslash','\\'}or {'Enter','Enter',2.25};row(3.25+dy,home)
  if iso then key('Enter','Enter',13.5,2.25,1.5,2,'iso_enter')end
  local bottom={{'ShiftLeft','Shift',2.25}}
  letters(bottom,'ZXCVBNM')
  for _,a in ipairs{{'Comma',','},{'Period','.'},{'Slash','/'},{'ShiftRight','Shift',2.75}}do bottom[#bottom+1]=a end
  row(4.25+dy,bottom)
  row(5.25+dy,{{'ControlLeft','Ctrl',1.25},{'MetaLeft','Meta',1.25},{'AltLeft','Alt',1.25},{'Space','',6.25},
   {'AltRight','Alt',1.25},{'MetaRight','Meta',1.25},{'ContextMenu','Menu',1.25},{'ControlRight','Ctrl',1.25}})
  if not compact then
   for i,a in ipairs{{'Insert','Ins'},{'Home','Home'},{'PageUp','PgUp'},{'Delete','Del'},{'End','End'},{'PageDown','PgDn'}}do
    key(a[1],a[2],15.5+(i-1)%3,i<=3 and 1.25 or 2.25)
   end
   key('ArrowUp','↑',16.5,4.25);key('ArrowLeft','←',15.5,5.25);key('ArrowDown','↓',16.5,5.25);key('ArrowRight','→',17.5,5.25)
  end
  if kind=='full' or kind=='iso'then
   for i,a in ipairs{{'NumLock','Num'},{'NumpadDivide','/'},{'NumpadMultiply','×'},{'NumpadSubtract','−'}}do key(a[1],a[2],18+i,1.25)end
   for index,value in ipairs{7,8,9,4,5,6,1,2,3}do key('Numpad'..value,tostring(value),19+(index-1)%3,2.25+math.floor((index-1)/3))end
   key('NumpadAdd','+',22,2.25,1,2);key('NumpadEnter','Enter',22,4.25,1,2)
   key('Numpad0','0',19,5.25,2);key('NumpadDecimal','.',21,5.25)
  end
 end
 local minx,miny,maxx,maxy=math.huge,math.huge,-math.huge,-math.huge
 for _,a in ipairs(out.keys)do
  local angle=a.rotation*math.pi/180;local cs,sn=math.cos(angle),math.sin(angle)
  for _,point in ipairs{{0,0},{a.w,0},{a.w,a.h},{0,a.h}}do
   local dx,dy=point[1]-a.w/2,point[2]-a.h/2
   local x,y=a.x+a.w/2+dx*cs-dy*sn,a.y+a.h/2+dx*sn+dy*cs
   minx,miny,maxx,maxy=math.min(minx,x),math.min(miny,y),math.max(maxx,x),math.max(maxy,y)
  end
 end
 out.x,out.y,out.width,out.height=minx,miny,maxx-minx,maxy-miny;return out
end
local keyboardDefinitions={};for kind in pairs(keyboardSizes)do
 local def=keyboardDefinition(kind);def.codes={}
 for _,key in ipairs(def.keys)do def.codes[keyName(key.id)]=key.id end
 def.codes.plus=def.codes.equals
 keyboardDefinitions[kind]=def
end
local function keyboardGeometry(def,w,h)
 local unit=math.min((w-32)/def.width,h*.68/def.height);local gap=math.min(3,unit*.085)
 local bx,by=(w-def.width*unit)/2,h*.21+(h*.68-def.height*unit)/2
 local out={}
 for _,a in ipairs(def.keys)do
  local kw,kh=a.w*unit-gap,a.h*unit-gap
  local points=a.shape=='iso_enter' and {{0,0},{kw,0},{kw,kh},{unit*.25,kh},{unit*.25,unit-gap},{0,unit-gap}}
   or {{0,0},{kw,0},{kw,kh},{0,kh}}
  local x,y=bx+(a.x-def.x)*unit+gap/2,by+(a.y-def.y)*unit+gap/2
  local b={x=x,y=y,width=kw,height=kh,rotation=a.rotation,shape=a.shape,points=points}
  local minx,miny,maxx,maxy=math.huge,math.huge,-math.huge,-math.huge
  local angle=a.rotation*math.pi/180;local cs,sn=math.cos(angle),math.sin(angle)
  b.corners={}
  for i,p in ipairs(points)do
   local dx,dy=p[1]-kw/2,p[2]-kh/2;local px,py=x+kw/2+dx*cs-dy*sn,y+kh/2+dx*sn+dy*cs
   b.corners[i]={px,py};minx,miny,maxx,maxy=math.min(minx,px),math.min(miny,py),math.max(maxx,px),math.max(maxy,py)
  end
  b.bounds={x=minx,y=miny,width=maxx-minx,height=maxy-miny};out[a.id]=b
 end
 return out,unit
end
local modifierOrder={ControlLeft=1,ControlRight=1,MetaLeft=2,MetaRight=2,AltLeft=3,AltRight=3,ShiftLeft=4,ShiftRight=4}
local function keyMap(value,k,codes,color)
 if value==nil then value={}end;assert(type(value)=='table',k..' must be a key-ID map');local out={}
 for key,v in pairs(value)do
  local id=codes[key];assert(id,k..' contains key outside this layout: '..tostring(key))
  assert(out[id]==nil,k..' repeats the same key through aliases: '..tostring(key))
  out[id]=color and U.color(v)or U.string(v,k..' label')
 end
 return out
end
local function presses(s,duration,codes)
 local default={{at=duration*.12,duration=duration*.26,'Control'},
  {at=duration*.2,duration=duration*.11,'C'},{at=duration*.49,duration=duration*.3,'Control'},
  {at=duration*.56,duration=duration*.16,'V'}}
 local out,last={},-1
 local input=s.presses;if input==nil then input=default end
 for i,a in ipairs(U.array(input,'presses',0,128))do
  assert(type(a)=='table','presses must contain records')
  local keyCount=0
  for k in pairs(a)do
   if type(k)=='number'then
    assert(k%1==0 and k>=1 and k<=16,'press key indices must be integers from 1 to 16');keyCount=keyCount+1
   else assert(k=='at' or k=='duration','unsupported press option: '..tostring(k))end
  end
  assert(keyCount>=1,'a press needs at least one key')
  local at=U.number(a.at,'press at',nil,0,86400);local d=U.number(a.duration,'press duration',.3,.001,86400)
  assert(at>=last,'presses must be ordered by at');last=at;assert(at+d<=duration+1e-9,'press extends beyond duration')
  local seen={};local keys={}
  for j=1,keyCount do
   assert(a[j]~=nil,'press keys must be a dense array')
   local key=U.string(a[j],'pressed key');local id=codes[key]
   assert(id and not seen[id],'pressed keys need distinct valid names from this layout');seen[id]=true;keys[j]=id
  end
  out[i]={at=at,duration=d,keys=keys}
 end
 return out
end
H.named('keyboard_visualizer',function(parent,o,t)
 return M._component_in_context(parent,function()
 local kind=U.string(H.R.resolve(o).layout,'layout','tkl');local size=keyboardSizes[kind];assert(size,'unsupported keyboard layout')
 local def=keyboardDefinitions[kind];local geometry,unit
 local extra={layout=true,presses=true,labels=true,key_colors=true,idle_color=true,active_color=true,active_text_color=true,show_status=true}
 local c=U.build(parent,o,t,size[1],size[2],size[3],size[4],function(s,ctx,w,h)
  options(s,extra);local p=palette(s,t);local elapsed,duration=U.elapsed(s,ctx);local events=presses(s,duration,def.codes)
  local names=keyMap(s.labels,'labels',def.codes);local colors=keyMap(s.key_colors,'key_colors',def.codes,true)
  local idle=U.color(s.idle_color,p.alt);local active=U.color(s.active_color,p.accent);local activeText=U.color(s.active_text_color,t.background)
  local show=U.boolean(s.show_status,'show_status',true)
  local activeKeys={}
  -- Local zero-time events wait for the component start; explicit progress
  -- intentionally selects the authored pose independently of that boundary.
  local time,at=ctx.time or 0,s.at or .5
  local tolerance=8*2^-52*math.max(math.abs(time),math.abs(ctx.global_time or time),math.abs(at))
  local started=s.progress~=nil or time-at>=-tolerance
  for _,a in ipairs(events)do
   local eventTolerance=math.max(tolerance,8*2^-52*math.max(elapsed,a.at,a.duration))
   if started and elapsed>=a.at-eventTolerance and elapsed<a.at+a.duration-eventTolerance then
    for _,id in ipairs(a.keys)do activeKeys[id]=true end
   end
  end
  if not geometry then geometry,unit=keyboardGeometry(def,w,h)end
  local v={palette=p,keys={}};local chord={}
  for order,a in ipairs(def.keys)do
   local down=activeKeys[a.id];local b=geometry[a.id];local label=names[a.id]or a.label
   local inset=a.shape=='iso_enter' and unit*.25 or 0
   v.keys[a.id]={root={x=b.x,y=b.y+(down and math.min(2,unit*.06)or 0),rotation=b.rotation,anchor_x=b.width/2,anchor_y=b.height/2},
    background={fill=down and active or colors[a.id]or idle,stroke=down and active or p.border},
    label=txt(s,t,label,inset+2,0,b.width-inset-4,b.height,math.min(s.font_size or 16,unit*(#label>3 and .27 or .36)),down and activeText or p.ink,s.font_weight or (down and 700 or 500),'center')}
   if down then chord[#chord+1]={label=label~='' and label or a.id=='Space' and 'Space' or a.id,priority=modifierOrder[a.id]or 10,order=order}end
  end
  v.title=txt(s,t,U.string(s.title,'title','Every shortcut, visible'),w*.04,h*.055,w*.7,h*.09,(s.font_size or 16)*1.3,p.ink,s.font_weight or 700)
  v.badge=txt(s,t,tostring(#def.keys)..' KEYS',w*.76,h*.06,w*.2,h*.07,(s.font_size or 16)*.68,p.muted,s.font_weight or 600,'right')
  table.sort(chord,function(a,b)return a.priority==b.priority and a.order<b.order or a.priority<b.priority end)
  local chordLabels={};for i,a in ipairs(chord)do chordLabels[i]=a.label end
  local status=#chord>0 and table.concat(chordLabels,'  +  ')or elapsed==0 and 'Ready to type' or 'Keys released'
  v.status=txt(s,t,status,w*.05,h*.925,w*.9,h*.055,(s.font_size or 16)*.8,#chord>0 and p.accent or p.muted,s.font_weight or 600,'center');v.status.opacity=show and 1 or 0
  return v
 end,function(n,w,h)
  local p={background=card(n,w,h,t),keys={}}
  for _,a in ipairs(def.keys)do
   local b=geometry[a.id];local r=n:group{x=b.x,y=b.y,width=b.width,height=b.height}
   local shadow,background
   if b.shape=='iso_enter'then
    shadow=r:path{data=U.path(b.points,true),y=2,fill=t.shadow}
    background=r:path{data=U.path(b.points,true),fill=t.surface_alt,stroke=t.border,stroke_width=.8,stroke_join='round'}
   else
    local radius=math.min(5,unit*.13)
    shadow=H.rect(r,0,2,b.width,b.height,t.shadow,radius)
    background=H.rect(r,0,0,b.width,b.height,t.surface_alt,radius,{stroke=t.border,stroke_width=.8})
   end
   p.keys[a.id]={root=r,shadow=shadow,background=background,label=U.label(r,t)}
  end
  for _,k in ipairs{'title','badge','status'}do p[k]=U.label(n,t)end
  return p
 end,function(p,bind)
  bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end)
  connectLabels(p,bind,{'title','badge','status'})
  for _,a in ipairs(def.keys)do local id=a.id;local k=p.keys[id]
   bind(k.root,function(v)return v.keys[id].root end);bind(k.background,function(v)return v.keys[id].background end)
   bind(k.label,function(v)return v.keys[id].label end)
  end
 end,{'layout','presses'})
 c.parts.keys=publicKeys(c.parts.keys)
 c.layout.kind=kind;c.layout.keys=publicKeys(geometry);c.layout.key_order={}
 for i,a in ipairs(def.keys)do c.layout.key_order[i]=keyName(a.id)end
 return c
 end)
end)

local function clockText(value)
 local seconds=math.floor(value+1e-8)
 return seconds>=3600 and ('%d:%02d:%02d'):format(math.floor(seconds/3600),math.floor(seconds/60)%60,seconds%60)
  or ('%d:%02d'):format(math.floor(seconds/60),seconds%60)
end
local function analysisData(value)
 if type(value)=='string'then value=M.data.load(U.string(value,'analysis'))end
 assert(type(value)=='table','analysis must be a table or local JSON path')
 local frames=U.array(value.frames,'analysis frames',1,65536);local out,last={},-1
 for i,a in ipairs(frames)do
  assert(type(a)=='table','analysis frames must be records')
  local time=U.number(a.time,'analysis time',nil,0,86400);assert(time>last,'analysis times must strictly increase');last=time
  out[i]={time=time,rms=U.number(a.rms,'analysis rms',0,0,1),peak=U.number(a.peak,'analysis peak',a.rms or 0,0,1)}
 end
 local duration=U.number(value.duration,'analysis duration',last,.001,86400);assert(last<=duration,'analysis time exceeds source duration')
 return{frames=out,duration=duration}
end
local function sampleAnalysis(a,time,channel)
 local frames=a.frames
 -- Native analysis timestamps mark interval starts; hold the final envelope
 -- value through the recording's duration, including single-frame recordings.
 if time<frames[1].time or time>a.duration then return 0 end
 local low,high=1,#frames
 while low<high do local mid=math.floor((low+high+1)/2);if frames[mid].time<=time then low=mid else high=mid-1 end end
 local first,second=frames[low],frames[math.min(#frames,low+1)]
 local q=second.time>first.time and (time-first.time)/(second.time-first.time)or 0
 return first[channel]+(second[channel]-first[channel])*q
end
local voiceSizes={card={640,280,320,180},compact={520,180,300,150},
 vertical={300,440,220,320},minimal={560,150,300,120}}
local function voiceGeometry(kind,w,h)
 local g={}
 local function box(x,y,bw,bh)return{x=x,y=y,width=bw,height=bh}end
 local function relative(x,y,bw,bh)return box(w*x,h*y,w*bw,h*bh)end
 local function avatar(x,y,d)g.avatar=box(x,y,d,d);g.initials=box(x,y,d,d)end
 if kind=='card'then
  g.title=relative(.07,.07,.55,.065);g.speaker=relative(.19,.185,.59,.095)
  avatar(w*.065,h*.18,math.min(h*.135,w*.1))
  g.total=relative(.79,.19,.13,.075);g.elapsed=relative(.19,.66,.25,.075)
  g.transcript=relative(.19,.78,.73,.15);g.lines=2
  g.waveform=relative(.19,.36,.73,.28)
  local d=math.min(h*.19,w*.105);g.button=box(w*.065,h*.5-d/2,d,d)
 elseif kind=='compact'then
  g.title=relative(.05,.06,.66,.10)
  local d=math.min(h*.19,w*.07);avatar(w*.05,h*.215,d)
  g.speaker=box(w*.05+d+w*.025,h*.22,w*.68-d-w*.025,h*.14)
  g.total=relative(.78,.23,.17,.13);g.elapsed=relative(.17,.72,.25,.10)
  g.transcript=relative(.17,.85,.78,.10);g.lines=1
  g.waveform=relative(.17,.46,.78,.22)
  d=math.min(h*.27,w*.09);g.button=box(w*.05,h*.57-d/2,d,d)
 elseif kind=='vertical'then
  g.title=relative(.08,.055,.84,.05);g.speaker=relative(.08,.33,.84,.06)
  local d=math.min(h*.18,w*.24);avatar((w-d)/2,h*.13,d)
  g.total=relative(.61,.61,.30,.05);g.elapsed=relative(.09,.61,.30,.05)
  g.transcript=relative(.08,.84,.84,.115);g.lines=3
  g.waveform=relative(.09,.43,.82,.16)
  d=math.min(h*.12,w*.20);g.button=box((w-d)/2,h*.69,d,d)
 else
  g.title=relative(.16,.04,.59,.12);g.speaker=relative(.16,.19,.56,.12)
  avatar(w*.04,h*.07,math.min(h*.19,w*.08))
  g.total=relative(.75,.20,.20,.12);g.elapsed=relative(.16,.69,.30,.12)
  g.transcript=relative(.16,.85,.79,.10);g.lines=1
  g.waveform=relative(.16,.40,.79,.25)
  local d=math.min(h*.30,w*.1);g.button=box(w*.04,h*.525-d/2,d,d)
 end
 return g
end
-- Editable initials are centered by their visible ink, not by font leading.
local avatarInk,avatarInkCount={},0
local function centerAvatarInk(label,region)
 local key=label.font_family..'\0'..label.font_size..'\0'..label.font_weight..'\0'..label.text
 local ink=avatarInk[key]
 if not ink then
  if avatarInkCount>=256 then avatarInk={};avatarInkCount=0 end
  local shape=M.text.shapes(label.text,{font_size=label.font_size,font_family=label.font_family,font_weight=label.font_weight})
  ink={y=shape.ink_bounds.y+shape.ascent-shape.line_ascent,height=shape.ink_bounds.height,line_height=shape.height}
  avatarInk[key]=ink;avatarInkCount=avatarInkCount+1
 end
 label.y=region.y+(region.height-ink.height)/2-ink.y
 label.height=ink.line_height;label.line_height=ink.line_height;label.vertical_align='top'
end
H.named('voice_note',function(parent,o,t)
 return M._component_in_context(parent,function()
 local kind=U.string(H.R.resolve(o).layout,'layout','card');local size=voiceSizes[kind];assert(size,'unsupported voice-note layout')
 local analysis,geometry
 local extra={layout=true,samples=true,analysis=true,channel=true,count=true,total_seconds=true,speaker=true,initials=true,transcript=true,
  show_transcript=true,played_color=true,unplayed_color=true,show_playhead=true}
 local c=U.build(parent,o,t,size[1],size[2],size[3],size[4],function(s,ctx,w,h,initial)
  options(s,extra);local p=palette(s,t);local q=U.progress(s,ctx);local count=U.integer(s.count,'count',72,8,256)
  assert(not(s.samples~=nil and s.analysis~=nil),'choose samples or analysis')
  if s.analysis~=nil and not analysis then analysis=analysisData(initial.analysis)end
  local channel=U.string(s.channel,'channel','rms');assert(channel=='rms' or channel=='peak','channel must be rms or peak')
  local total=U.number(s.total_seconds,'total_seconds',analysis and analysis.duration or 24,0,86400)
  local played=U.color(s.played_color,p.accent);local unplayed=U.color(s.unplayed_color,p.border)
  local speaker=U.string(s.speaker,'speaker','Alex Morgan');local transcript=U.string(s.transcript,'transcript','A small idea, ready to become something great.')
  local initials=U.string(s.initials,'initials',speaker:sub(1,(utf8.offset(speaker,2)or #speaker+1)-1))
  local showTranscript=U.boolean(s.show_transcript,'show_transcript',kind~='compact' and kind~='minimal')
  local showPlayhead=U.boolean(s.show_playhead,'show_playhead',true)
  local samples=s.samples
  if samples~=nil then
   U.array(samples,'samples',0,65536);for _,value in ipairs(samples)do U.number(value,'sample',nil,-1,1)end
  end
  if not geometry then geometry=voiceGeometry(kind,w,h)end
  local g=geometry;local v={palette=p,bars={}}
  local x,waveY,waveW,waveH=g.waveform.x,g.waveform.y,g.waveform.width,g.waveform.height
  local stride=waveW/count;local barW=math.min(stride*.8,math.max(.5,stride*.54))
  for i=1,count do
   local amplitude
   if analysis then amplitude=sampleAnalysis(analysis,analysis.duration*(i-.5)/count,channel)
   elseif samples then
    amplitude=0
    if #samples>0 then
     local start=math.floor((i-1)*#samples/count)+1;local finish=math.max(start,math.floor(i*#samples/count))
     for j=start,math.min(#samples,finish)do amplitude=math.max(amplitude,math.abs(samples[j]))end
    end
   else
    local phase=(i-.5)/count
    amplitude=(.18+.64*math.abs(math.sin(phase*math.pi*5.1)))*(.35+.65*math.abs(math.sin(phase*math.pi*19.4)))
   end
   local bh=math.max(2,waveH*amplitude)
   v.bars[i]={x=x+(i-.5)*stride-barW/2,y=waveY+(waveH-bh)/2,width=barW,height=bh,radius=barW/2,fill=(i-.5)/count<=q and played or unplayed}
  end
  local fs=s.font_size or 16
  local function text(key,value,px,color,weight,align,lines)
   local b=g[key];v[key]=txt(s,t,value,b.x,b.y,b.width,b.height,px,color,weight,align,lines)
  end
  text('title',U.string(s.title,'title','VOICE NOTE'),fs*.65,p.muted,700,kind=='vertical' and 'center' or 'left')
  text('speaker',speaker,fs*(kind=='minimal' and .9 or 1.15),p.ink,700,kind=='vertical' and 'center' or 'left')
  text('initials',initials,fs*.9,p.accent,700,'center')
  centerAvatarInk(v.initials,g.avatar)
  text('total',clockText(total),fs*.8,p.muted,500,'right')
  text('elapsed',clockText(q*total),fs*.8,p.accent,600)
  text('transcript',transcript,fs*.85,p.muted,400,kind=='vertical' and 'center' or 'left',g.lines)
  v.transcript.opacity=showTranscript and 1 or 0
  v.playhead={x=x+waveW*q,y=waveY-4,width=1.5,height=waveH+8,fill=played,opacity=showPlayhead and 1 or 0}
  v.play_opacity=q>0 and q<1 and 0 or 1;v.pause_opacity=q>0 and q<1 and 1 or 0
  return v
 end,function(n,w,h,initial)
  local g=geometry;local p={bars={}}
  p.background=card(n,w,h,t)
  p.avatar=circle(n,g.avatar.x,g.avatar.y,g.avatar.width,t.surface_alt)
  p.button=circle(n,g.button.x,g.button.y,g.button.width,t.accent)
  local d,x,y=g.button.width,g.button.x,g.button.y
  p.play=n:path{data=U.path({{x+d*.41,y+d*.28},{x+d*.41,y+d*.72},{x+d*.74,y+d*.5}},true),fill=t.background}
  p.pause=outline(n,('M %g %g L %g %g M %g %g L %g %g'):format(x+d*.4,y+d*.32,x+d*.4,y+d*.68,x+d*.62,y+d*.32,x+d*.62,y+d*.68),t.background,d*.07)
  for i=1,U.integer(initial.count,'count',72,8,256)do p.bars[i]=H.rect(n,0,0,1,1,t.accent,1)end
  p.playhead=H.rect(n,0,0,1,1,t.accent,1)
  for _,k in ipairs{'title','speaker','initials','elapsed','total','transcript'}do p[k]=U.label(n,t)end
  return p
 end,function(p,bind)
  bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end)
  bind(p.avatar,function(v)return{fill=v.palette.alt}end);bind(p.button,function(v)return{fill=v.palette.accent}end)
  bind(p.play,function(v)return{opacity=v.play_opacity}end);bind(p.pause,function(v)return{opacity=v.pause_opacity}end)
  bind(p.playhead,function(v)return v.playhead end)
  connectLabels(p,bind,{'title','speaker','initials','elapsed','total','transcript'})
  for i,node in ipairs(p.bars)do bind(node,function(v)return v.bars[i]end)end
 end,{'layout','count','analysis'})
 c.layout.kind=kind;c.layout.regions=geometry;c.layout.waveform=geometry.waveform
 c.layout.avatar=geometry.avatar;c.layout.button=geometry.button;return c
 end)
end)
end
