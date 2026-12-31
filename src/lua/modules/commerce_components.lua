
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local currencies={USD='$',EUR='€',GBP='£',CAD='CA$',AUD='A$',CHF='CHF ',RSD='RSD '}
local function currency(s)
 local v=U.string(s.currency,'currency','USD');assert(currencies[v],'currency must be USD, EUR, GBP, CAD, AUD, CHF or RSD');return v
end
local function cents(v,k,d)return U.integer(v,k,d,0,999999999)end
local function money(v,c)return currencies[c]..('%d.%02d'):format(math.floor(v/100),v%100)end
local function base(s,t)
 return {font=U.integer(s.font_size,'font_size',18,8,128),family=U.string(s.font_family,'font_family',t.font_family),
  weight=U.integer(s.font_weight,'font_weight',500,1,1000),ink=U.color(s.color,t.foreground),muted=U.color(s.muted_color,t.muted),
  surface=U.color(s.surface_color,t.surface),alt=U.color(s.surface_alt_color,t.surface_alt),accent=U.color(s.accent,t.accent),
  border=U.color(s.border_color,t.border),progress=U.number(s.progress,'progress',1,0,1),title=U.string(s.title,'title')}
end
local function text(v,value,x,y,w,h,t,scale,color,align,weight,lines,exact)
 local a=U.text(value,x,y,w,h,t,{font_size=math.max(1,math.min(512,math.floor(v.font*(scale or 1)+.5))),font_family=v.family,
  font_weight=weight or v.weight,color=color or v.ink,align=align,lines=lines or 1,truncate=not exact})
 a.wrap=lines and lines>1 and 'word' or 'none';return a
end
local function labels(parent,t,names)
 local out={};for _,name in ipairs(names)do out[name]=U.label(parent,t)end;return out
end
local function bindLabels(p,bind,names)
 for _,name in ipairs(names)do bind(p[name],function(v)return v[name]end)end
end
local function previous(s,price)
 if s.old_price_cents==nil or s.old_price_cents==false then return nil end
 local old=cents(s.old_price_cents,'old_price_cents');assert(old>=price,'old_price_cents must not be below price_cents');return old
end
local function strike(attrs)
 local width=M.text.measure_text(attrs.text,{width=100000,font_size=attrs.font_size,font_family=attrs.font_family,font_weight=attrs.font_weight,wrap='none'}).width
 return U.path({{attrs.x,attrs.y+attrs.height/2},{attrs.x+width,attrs.y+attrs.height/2}},false)
end
local function circle(cx,cy,r)
 local k=.5522847498307936*r
 return M.path():move_to(cx+r,cy):cubic_to(cx+r,cy+k,cx+k,cy+r,cx,cy+r):cubic_to(cx-k,cy+r,cx-r,cy+k,cx-r,cy)
  :cubic_to(cx-r,cy-k,cx-k,cy-r,cx,cy-r):cubic_to(cx+k,cy-r,cx+r,cy-k,cx+r,cy):close()
end

H.named('price_tag',function(parent,o,t)
 return U.build(parent,o,t,600,320,240,180,function(s,ctx,w,h)
  local v=base(s,t);v.ink=U.color(s.color,t.background);v.paper=U.color(s.paper_color,t.accent)
  local cur=currency(s);local price=cents(s.price_cents,'price_cents',1299);local old=previous(s,price)
  local tw=math.min(w*.8,h*1.15);local th=tw*.5
  v.tilt=U.number(s.tilt,'tilt',-6,-18,18)
  v.title=text(v,U.string(s.title,'title','A LITTLE EVERYDAY LUXURY'),tw*.23,th*.12,tw*.70,th*.21,t,.85,nil,nil,650,2)
  v.price=text(v,money(price,cur),tw*.23,th*.37,tw*.70,th*.29,t,2.6,nil,nil,800,1,true)
  v.old_price=text(v,old and money(old,cur) or '',tw*.23,th*.72,tw*.70,th*.14,t,.85,nil,nil,500,1,true)
  v.strike=strike(v.old_price)
  v.old_visible=old~=nil;return v
 end,function(n,w,h)
  local tw=math.min(w*.8,h*1.15);local th=tw*.5
  local tag=n:group{x=(w-tw)/2,y=(h-th)/2,width=tw,height=th,anchor_x=tw/2,anchor_y=th/2}
  local outline=M._path_from_svg(U.path({{0,th*.25},{tw*.16,0},{tw,0},{tw,th},{tw*.16,th},{0,th*.75}},true))
  local shape=outline:subtracted(circle(tw*.105,th*.5,th*.065))
  local p={tag=tag,face=tag:path{data=shape,fill=t.accent},shape=shape}
  p.old_strike=H.line(tag,tw*.23,th*.79,tw*.55,th*.79,t.background,1)
  local lab=labels(tag,t,{'title','price','old_price'});for k,v in pairs(lab)do p[k]=v end
  return p
 end,function(p,bind)
  bind(p.tag,function(v)return{rotation=v.tilt,opacity=v.progress,scale=.88+.12*v.progress}end)
  bind(p.face,function(v)return{fill=v.paper}end);bind(p.old_strike,function(v)return{data=v.strike,stroke=v.ink,opacity=v.old_visible and 1 or 0}end)
  bindLabels(p,bind,{'title','price','old_price'})
 end)
end)

-- ISO/IEC 15420 EAN-13 number sets. The first digit chooses the left-half parity;
-- these are standard data tables, independently represented here as bit strings.
local eanL={'0001101','0011001','0010011','0111101','0100011','0110001','0101111','0111011','0110111','0001011'}
local eanG={'0100111','0110011','0011011','0100001','0011101','0111001','0000101','0010001','0001001','0010111'}
local eanR={'1110010','1100110','1101100','1000010','1011100','1001110','1010000','1000100','1001000','1110100'}
local parity={'LLLLLL','LLGLGG','LLGGLG','LLGGGL','LGLLGG','LGGLLG','LGGGLL','LGLGLG','LGLGGL','LGGLGL'}
local function encode(code)
 code=U.string(code,'code','4006381333931')
 assert((#code==12 or #code==13) and code:match('^%d+$'),'code must contain exactly 12 or 13 ASCII digits')
 local sum=0;for i=1,12 do sum=sum+tonumber(code:sub(i,i))*(i%2==0 and 3 or 1)end
 local check=(10-sum%10)%10
 if #code==12 then code=code..check else assert(tonumber(code:sub(13,13))==check,'invalid EAN-13 check digit')end
 local p=parity[tonumber(code:sub(1,1))+1];local bits={'101'}
 for i=2,7 do local digits=p:sub(i-1,i-1)=='L' and eanL or eanG;bits[#bits+1]=digits[tonumber(code:sub(i,i))+1]end
 bits[#bits+1]='01010';for i=8,13 do bits[#bits+1]=eanR[tonumber(code:sub(i,i))+1]end
 bits[#bits+1]='101';return code,table.concat(bits)
end
local function barcodeGeometry(w,h)
 local m=math.min(w*.90/113,h*.78/85);return m,113*m,(w-113*m)/2,h*.17
end
H.named('barcode',function(parent,o,t)
 local c=U.build(parent,o,t,600,340,226,150,function(s,ctx,w,h)
  local v=base(s,t);v.ink=U.color(s.color,'#111111');v.paper=U.color(s.paper_color,'#ffffff')
  v.code,v.bits=encode(s.code);local m,sw=barcodeGeometry(w,h);v.symbol_width=sw;v.digits={}
  v.title=text(v,U.string(s.title,'title','EAN-13 / PRODUCT IDENTIFIER'),w*.06,h*.045,w*.88,h*.08,t,.7,v.ink,'center',600)
  for i=1,13 do local x=i==1 and 1*m or i<=7 and (14+(i-2)*7)*m or (61+(i-8)*7)*m
   v.digits[i]=U.text(v.code:sub(i,i),x,70.5*m,7*m,11*m,t,{font_size=math.max(1,math.floor(9*m)),font_family=v.family,
    font_weight=v.weight,color=v.ink,align='center',truncate=false})
  end
  return v
 end,function(n,w,h)
  local m,sw,x,y=barcodeGeometry(w,h)
  local p={surface=H.rect(n,w*.02,h*.02,w*.96,h*.96,'#ffffff',10),title=U.label(n,t),bars={},digits={}}
  p.reveal=n:clip{x=x,y=y,width=sw,height=82*m}
  for i=1,95 do local guard=i<=3 or (i>=46 and i<=50) or i>=93
   p.bars[i]=H.rect(p.reveal,(11+i-1)*m,0,m,(69.242424+(guard and 5 or 0))*m,'#111111',0)
  end
  for i=1,13 do p.digits[i]=U.label(p.reveal,t)end
  return p
 end,function(p,bind)
  bind(p.surface,function(v)return{fill=v.paper}end);bind(p.title,function(v)return v.title end)
  bind(p.reveal,function(v)return{width=v.symbol_width*v.progress}end)
  for i=1,95 do bind(p.bars[i],function(v)return{fill=v.ink,opacity=tonumber(v.bits:sub(i,i))}end)end
  for i=1,13 do bind(p.digits[i],function(v)return v.digits[i]end)end
 end)
 local _,sw=barcodeGeometry(c.layout.width,c.layout.height);c.layout.symbol_width=sw;return c
end)

local function star(cx,cy,r)
 local points={};for i=0,9 do local angle=-math.pi/2+i*math.pi/5;local radius=i%2==0 and r or r*.42
  points[#points+1]={cx+math.cos(angle)*radius,cy+math.sin(angle)*radius}
 end;return U.path(points,true)
end
H.named('review_summary',function(parent,o,t)
 return U.build(parent,o,t,600,340,280,220,function(s,ctx,w,h)
  local v=base(s,t);local counts=U.array(s.counts==nil and {3,5,12,34,96} or s.counts,'counts',5,5);v.rows={};local total,weighted=0,0
  for i,a in ipairs(counts)do local value=U.integer(a,'review count',nil,0,1000000000);total=total+value;weighted=weighted+i*value end
  v.average=total==0 and 0 or weighted/total
  v.title=text(v,U.string(s.title,'title','What people are saying'),w*.06,h*.07,w*.88,h*.12,t,1.4,nil,nil,700)
  v.score=text(v,total==0 and '—' or ('%.1f'):format(v.average),w*.06,h*.27,w*.30,h*.25,t,4,nil,'center',800,1,true)
  v.total=text(v,total==0 and 'No reviews yet' or ('%d review%s'):format(total,total==1 and '' or 's'),w*.06,h*.68,w*.30,h*.09,t,.9,v.muted,'center',500,1,true)
  for rating=1,5 do local y=h*.26+(5-rating)*h*.115
   v.rows[rating]={share=total==0 and 0 or counts[rating]/total,
    label=text(v,tostring(rating),w*.43,y,w*.04,h*.07,t,.85,v.muted,'center',600,1,true),
    count=text(v,tostring(counts[rating]),w*.89,y,w*.06,h*.07,t,.75,v.muted,'right',500,1,true)}
  end
  return v
 end,function(n,w,h)
  local p={surface=H.rect(n,w*.02,h*.03,w*.96,h*.94,t.surface,18),rows={},stars={}}
  p.title=U.label(n,t);p.score=U.label(n,t);p.total=U.label(n,t)
  local size=math.min(w*.043,h*.075);local x=w*.21-size*2.8
  for i=1,5 do local sx=x+(i-1)*size*1.15;local data=star(size/2,size/2,size*.48)
   local g=n:group{x=sx,y=h*.56,width=size,height=size}
   p.stars[i]={empty=g:path{data=data,fill=t.border},clip=g:clip{width=size,height=size}}
   p.stars[i].fill=p.stars[i].clip:path{data=data,fill=t.accent}
  end
  for rating=1,5 do local y=h*.26+(5-rating)*h*.115
   p.rows[rating]={label=U.label(n,t),track=H.rect(n,w*.48,y+h*.014,w*.40,h*.045,t.border,h*.0225),
    bar=H.rect(n,w*.48,y+h*.014,w*.40,h*.045,t.accent,h*.0225),count=U.label(n,t)}
  end
  return p
 end,function(p,bind,w,h)
  bind(p.surface,function(v)return{fill=v.surface}end);bindLabels(p,bind,{'title','score','total'})
  local size=math.min(w*.043,h*.075)
  for i,a in ipairs(p.stars)do
   bind(a.empty,function(v)return{fill=v.border}end);bind(a.fill,function(v)return{fill=v.accent}end)
   bind(a.clip,function(v)return{width=size*U.clamp(v.average-i+1)*v.progress}end)
  end
  for rating,a in pairs(p.rows)do
   bind(a.label,function(v)return v.rows[rating].label end);bind(a.count,function(v)return v.rows[rating].count end)
   bind(a.track,function(v)return{fill=v.border}end);bind(a.bar,function(v)return{fill=v.accent,width=w*.40*v.rows[rating].share*v.progress}end)
  end
 end)
end)
end
