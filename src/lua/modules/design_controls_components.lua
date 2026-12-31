
return function(M,H)
local R,finite,root,component,rect,label,line=H.R,H.finite,H.root,H.component,H.rect,H.label,H.line
local pi=math.pi
local function num(v,k,d,lo,hi)v=finite(v,k,d);assert((not lo or v>=lo) and (not hi or v<=hi),k..' is out of range');return v end
local function int(v,k,d,lo,hi)v=num(v,k,d,lo,hi);assert(v%1==0,k..' must be an integer');return v end
local function str(v,k,d)if v==nil then return d end;assert(type(v)=='string',k..' must be a string');return v end
local function color(v,d)return M.text._math_color(str(v,'color',d))end
local function dims(s,dw,dh)return num(s.width,'width',dw,96,8192),num(s.height,'height',dh,80,8192)end
local function fixed(s,init,extra)
 for _,k in ipairs{'width','height','font_family','font_size'}do assert(s[k]==init[k],k..' is fixed')end
 for _,k in ipairs(extra or {})do assert(s[k]==init[k],k..' is fixed')end
end
local function polygon(points)
 local out={};for i,p in ipairs(points)do out[i]=(i==1 and 'M %.8g %.8g' or 'L %.8g %.8g'):format(p[1],p[2])end
 return table.concat(out,' ')..' Z'
end
local function ring(cx,cy,r,inner,start,sweep)
 local points={};local steps=math.max(2,math.ceil(math.abs(sweep)*24))
 for i=0,steps do local a=start+sweep*i/steps;points[#points+1]={cx+r*math.cos(a),cy+r*math.sin(a)}end
 if inner>0 then for i=steps,0,-1 do local a=start+sweep*i/steps;points[#points+1]={cx+inner*math.cos(a),cy+inner*math.sin(a)}end
 else points[#points+1]={cx,cy}end
 return polygon(points)
end
local function text(n,value,x,y,w,h,t,px,ink,init)
 return label(n,value,x,y,w,h,t,px,ink,{text_align='center',font_family=init.font_family or t.font_family,font_weight=600})
end
local function build(parent,o,w,h,view,create,connect)
 local init=R.resolve(o)
 if init.font_family~=nil then assert(type(init.font_family)=='string' and init.font_family~='','font_family must be a nonempty string')end
 int(init.font_size,'font_size',16,8,64);view(init,{time=0})
 local n=root(parent,o,w,h);local clip=n:clip{width=w,height=h};local p=create(clip);p.content=clip
 local c,bind=component(n,p,o,view);connect(p,bind);return c
end
local function hsv(h,s,v)
 local a=h/60%6;local c=v*s;local x=c*(1-math.abs(a%2-1));local m=v-c
 local r,g,b=0,0,0
 if a<1 then r,g=c,x elseif a<2 then r,g=x,c elseif a<3 then g,b=c,x elseif a<4 then g,b=x,c elseif a<5 then r,b=x,c else r,b=c,x end
 return ('#ff%02x%02x%02x'):format(math.floor((r+m)*255+.5),math.floor((g+m)*255+.5),math.floor((b+m)*255+.5))
end

H.named('gradient_legend',function(parent,o,t)
 local init=R.resolve(o);local w,h=dims(init,560,140);assert(w>=180 and h>=110,'legend needs at least180x110 pixels')
 local count=int(init.ticks,'ticks',5,2,16);local pad=28;local rampY,rampH=math.max(48,h*.5-7),24
 local tickWidth=math.min(56,(w-2*pad)/(count-1)*.9);assert(tickWidth>=26,'legend ticks need more width')
 local defaults={{at=0,color='#324d9b'},{at=.5,color='#f1eee7'},{at=1,color='#c34b65'}}
 local function view(s)
  fixed(s,init,{'ticks'});local lo,hi=finite(s.min,'min',0),finite(s.max,'max',100);local span=finite(hi-lo,'domain span');assert(span>0,'max must exceed min')
  local value=num(s.value,'value',lo,lo,hi);local stops=s.stops or defaults;assert(type(stops)=='table' and #stops>=2 and #stops<=16,'gradient requires2to16 stops')
  local countKeys=0;for k in pairs(stops)do assert(type(k)=='number' and k%1==0 and k>=1 and k<=#stops,'stops must be a dense array');countKeys=countKeys+1 end;assert(countKeys==#stops,'stops must be dense')
  local definition={};local previous=-1
  for i,stop in ipairs(stops)do assert(type(stop)=='table','stop must be a record');local at=num(stop.at,'stop at',nil,0,1);assert(at>previous,'stops must be strictly ordered');previous=at
   definition[i]=color(stop.color,t.accent)..(' %.9g%%'):format(at*100)
  end
  assert(stops[1].at==0 and stops[#stops].at==1,'gradient stops must span0to1')
  local decimals=int(s.decimals,'decimals',0,0,4);local labels={}
  for i=1,count do
   local value=M.text.format_number(lo+(i-1)*span/(count-1),{decimals=decimals})
   local fitted=M.text.fit_text(value,{width=tickWidth,height=22,font_family=init.font_family or t.font_family,font_weight=600,min_font_size=8,max_font_size=10,wrap='none',max_lines=1})
   assert(fitted.text==value,'legend tick labels need more width or fewer decimals');labels[i]={text=value,font=fitted.font_size}
  end
  local display=M.text.format_number(value,{decimals=decimals})..str(s.unit,'unit','')
  local readout=M.text.fit_text(display,{width=120,height=22,font_family=init.font_family or t.font_family,
   font_weight=600,min_font_size=8,max_font_size=14,wrap='none',max_lines=1})
  assert(readout.text==display,'gradient marker needs a shorter unit or fewer decimals')
  return{x=pad+(w-2*pad)*(value-lo)/span,gradient='linear-gradient(90deg, '..table.concat(definition,', ')..')',
   labels=labels,value=display,value_font=readout.font_size,title=str(s.label,'label',''),ink=color(s.color,t.foreground)}
 end
 return build(parent,o,w,h,view,function(n)
  local p={ticks={},labels={}};p.title=text(n,'',pad,0,w-2*pad,26,t,14,t.muted,init)
  p.ramp=rect(n,pad,rampY,w-2*pad,rampH,t.accent,0)
  for i=1,count do local x=pad+(i-1)*(w-2*pad)/(count-1)
   p.ticks[i]=line(n,x,rampY+rampH+3,x,rampY+rampH+8,t.muted,1)
   p.labels[i]=text(n,'',x-tickWidth/2,rampY+rampH+10,tickWidth,22,t,10,t.muted,init)
  end
  p.marker=n:group{x=pad,y=rampY};p.pointer=p.marker:path{data='M -6 -10 L 6 -10 L 0 -3 Z',fill=t.foreground}
  p.value=text(p.marker,'',-60,-26,120,22,t,14,t.foreground,init)
  return p
 end,function(p,bind)
  bind(p.ramp,function(v)return{gradient=v.gradient}end);bind(p.marker,function(v)return{x=v.x}end)
  bind(p.value,function(v)return{text=v.value,font_size=v.value_font,color=v.ink,x=math.max(-v.x,math.min(w-v.x-120,-60))}end);bind(p.pointer,function(v)return{fill=v.ink}end);bind(p.title,function(v)return{text=v.title}end)
  for i,a in ipairs(p.labels)do bind(a,function(v)return{text=v.labels[i].text,font_size=v.labels[i].font}end)end
 end)
end)

H.named('color_wheel',function(parent,o,t)
 local init=R.resolve(o);local w,h=dims(init,320,360);assert(w>=180 and h>=220,'color wheel needs at least180x220 pixels')
 local cx,cy=w/2,(h-40)/2;local r=math.min(w,h-40)/2-12
 local function view(s)
  fixed(s,init);local hue=num(s.hue,'hue',200,0,360)%360;local sat=num(s.saturation,'saturation',.7,0,1);local value=num(s.value,'value',1,0,1)
  local c=hsv(hue,sat,value)
  return{x=cx+r*sat*math.cos(hue*pi/180),y=cy+r*sat*math.sin(hue*pi/180),fill=c,dark=1-value,
   text=('%03d° / %d%%'):format(math.floor(hue+.5)%360,math.floor(sat*100+.5))}
 end
 return build(parent,o,w,h,view,function(n)
  local p={sectors={}}
  for i=1,180 do local a=(i-1)*2*pi/180
   p.sectors[i]=n:path{data=ring(cx,cy,r,0,a-.002,2*pi/180+.004),fill=hsv((i-.5)*2,1,1)}
  end
  p.saturation=n:ellipse{x=cx-r,y=cy-r,width=2*r,height=2*r,gradient='radial-gradient(#ffffffff 0%, #00ffffff 100%)'}
  p.value=n:ellipse{x=cx-r,y=cy-r,width=2*r,height=2*r,fill='#ff000000'}
  p.selector=n:group{};p.selector_outer=p.selector:ellipse{x=-8,y=-8,width=16,height=16,fill='#00000000',stroke='#ff101c2a',stroke_width=4}
  p.selector_inner=p.selector:ellipse{x=-8,y=-8,width=16,height=16,fill='#00000000',stroke='#ffffffff',stroke_width=2}
  p.swatch=rect(n,cx-77,h-31,24,24,t.accent,4);p.label=text(n,'',cx-44,h-32,124,26,t,14,t.foreground,init)
  return p
 end,function(p,bind)
  bind(p.selector,function(v)return{x=v.x,y=v.y}end);bind(p.value,function(v)return{opacity=v.dark}end)
  bind(p.swatch,function(v)return{fill=v.fill}end);bind(p.label,function(v)return{text=v.text}end)
 end)
end)
end
