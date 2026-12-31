
return function(M,H)
local R=H.R
local named,finite,rect,label,root,component=H.named,H.finite,H.rect,H.label,H.root,H.component
local integer,format,clamp=H.integer,H.format,H.clamp
local function positive(v,name,default) v=finite(v,name,default);assert(v>0,name..' must be positive');return v end
local function nonnegative(v,name,default) v=finite(v,name,default);assert(v>=0,name..' must be non-negative');return v end
local function list(v,name,limit)
  assert(type(v)=='table',name..' must be a dense array');assert(#v<=(limit or 256),name..' exceeds capacity')
  for k in pairs(v) do assert(type(k)=='number' and k%1==0 and k>=1 and k<=#v,name..' must be a dense array') end
  return v
end
local function records(v,name,limit)
  local out,seen={},{}
  for i,a in ipairs(list(v or {},name,limit)) do
    if type(a)=='string' then a={id=a,label=a} end
    assert(type(a)=='table',name..' entries must be records')
    local id=a.id or tostring(i)
    assert((type(id)=='string' or type(id)=='number') and not seen[id],name..' IDs must be unique strings or numbers')
    seen[id]=true;local b={};for k,value in pairs(a) do b[k]=value end
    b.id=id;b.label=tostring(a.label or id);out[i]=b
  end;return out
end
local function keys(items) local out={};for i,a in ipairs(items) do out[i]=a.id end;return out end
local function index(items,ids,name)
  local found=H.indexById(items,ids,name);local out={};for id,a in pairs(found) do out[id]=a.item end;return out
end
local function colors(s,t) local p=H.palette(s,t);list(p,'colors',32);assert(#p>0,'colors cannot be empty');return p end
local function path(points,closed)
  local out={};for i,p in ipairs(points) do out[i]=(i==1 and 'M %g %g' or 'L %g %g'):format(p[1],p[2]) end
  return #out>0 and table.concat(out,' ')..(closed and ' Z' or '') or ''
end
local function clock(s,ctx) return finite(s.time,'time',ctx.time or 0)-finite(s.time_offset,'time_offset',0) end
local function reveal(time,at,duration,animate)
  if at==nil then return 1 end;at=nonnegative(at,'at')
  if animate==false then return 1 end
  return duration==0 and (time>=at and 1 or 0) or clamp((time-at)/duration)
end
local function fitter(t)
  local cache,count={},0
  return function(value,w,h,px,s,lines)
    value=tostring(value or '');assert(w>0 and h>0,'text bounds must be positive')
    local family=s.font_family or t.font_family;local weight=integer(s.font_weight,'font_weight',500,1000)
    local key=table.concat({value,w,h,px,family,weight,lines},'\0')
    if not cache[key] then
      if count>=512 then cache={};count=0 end
      cache[key]=M.text.fit_text(value,{width=w,height=h,min_font_size=math.min(10,px),max_font_size=px,
        font_family=family,font_weight=weight,max_lines=lines,wrap='word'});count=count+1
    end;return cache[key]
  end
end
local function box(s,w,h,left)
  local l=nonnegative(s.padding_left,'padding_left',left or 54)
  local r=nonnegative(s.padding_right,'padding_right',20)
  local a=nonnegative(s.padding_top,'padding_top',24);local b=nonnegative(s.padding_bottom,'padding_bottom',40)
  assert(w>l+r and h>a+b,'plot bounds must leave room for data');return {x=l,y=a,w=w-l-r,h=h-a-b}
end
local function axes(n,t,count)
  local p={grid={},ticks={},baseline=n:path{stroke=t.border,stroke_width=1}}
  for i=1,count do p.grid[i]=n:path{stroke=t.border,stroke_width=1};p.ticks[i]=label(n,'',0,0,1,24,t,11,t.muted,{text_align='right'}) end
  return p
end
local function bindAxes(bind,p)
  for i,node in ipairs(p.grid) do bind(node,function(v) local a=v.ticks[i];return {data=a.data,opacity=v.grid and .3 or 0,stroke=v.axis_color} end) end
  for i,node in ipairs(p.ticks) do bind(node,function(v) local a=v.ticks[i];return {x=a.x,y=a.y,width=a.w,text=a.text,text_align=a.align,color=v.tick_color,font_family=v.family} end) end
  bind(p.baseline,function(v) return {data=v.baseline,stroke=v.axis_color} end)
end

-- Native elliptical arcs preserve circles even for a single full-ring item.
local function annulus(cx,cy,inner,outer,a,b)
  if b<=a or outer<=inner then return '' end
  local function pt(r,u) return cx+r*math.cos(u),cy+r*math.sin(u) end
  local x,y=pt(outer,a);local out={('M %g %g'):format(x,y)}
  local steps=math.ceil((b-a)/math.pi)
  for i=1,steps do x,y=pt(outer,a+(b-a)*i/steps);out[#out+1]=('A %g %g 0 0 1 %g %g'):format(outer,outer,x,y) end
  if inner>0 then
    x,y=pt(inner,b);out[#out+1]=('L %g %g'):format(x,y)
    for i=1,steps do x,y=pt(inner,b-(b-a)*i/steps);out[#out+1]=('A %g %g 0 0 0 %g %g'):format(inner,inner,x,y) end
  else out[#out+1]=('L %g %g'):format(cx,cy) end
  return table.concat(out,' ')..' Z'
end

named('sunburst_chart',function(parent,o,t)
  local w,h=positive(o.width,'sunburst width',420),positive(o.height,'sunburst height',420)
  local ids,parents,branches,declared,depths={}, {}, {}, {}, {};local maxDepth=0
  local function tree(items,parent,depth,declare,seen)
    assert(depth<=8,'sunburst supports at most 9 rings');local out=records(items,'sunburst items',256);local total=0
    for _,a in ipairs(out) do
      assert(not seen[a.id],'sunburst IDs must be globally unique');seen[a.id]=true
      if declare then
        ids[#ids+1]=a.id;assert(#ids<=256,'sunburst supports at most 256 nodes')
        parents[a.id]=parent or false;branches[a.id]=a.children~=nil;depths[a.id]=depth;declared[#declared+1]=a;maxDepth=math.max(maxDepth,depth)
      else assert(parents[a.id]~=nil and parents[a.id]==(parent or false) and branches[a.id]==(a.children~=nil),'sunburst hierarchy is fixed') end
      if a.children then local children,sum=tree(a.children,a.id,depth+1,declare,seen);a.children=children
        a.value=nonnegative(a.value,'sunburst parent value',sum);assert(a.value>=sum,'sunburst parent value cannot be smaller than its children')
      else a.value=nonnegative(a.value,'sunburst value',0) end
      total=total+a.value;finite(total,'sunburst total')
    end;return out,total
  end
  tree(R.resolve(o.items or {}),nil,0,true,{})
  local n=root(parent,o,w,h);local clip=n:clip{width=w,height=h}
  local parts={content=clip,items={},by_id={}}
  for i,a in ipairs(declared) do local p={shape=clip:path{stroke_width=0},label=label(clip,'',0,0,1,1,t,12,t.background,{text_align='center'})}
    parts.items[i]=p;parts.by_id[a.id]=p end
  parts.center_title=label(clip,'',0,0,1,24,t,13,t.muted,{text_align='center'})
  parts.center_value=label(clip,'',0,0,1,32,t,26,t.foreground,{text_align='center'})
  local fit=fitter(t)
  local c,bind=component(n,parts,o,function(s)
    local items,total=tree(s.items or {},nil,0,false,{})
    local radius=positive(s.radius,'sunburst radius',math.min(w,h)/2-16)
    local inner=nonnegative(s.inner_radius,'sunburst inner_radius',radius*.28);assert(inner<radius,'sunburst inner_radius must be smaller than radius')
    local cx,cy=finite(s.center_x,'sunburst center_x',w/2),finite(s.center_y,'sunburst center_y',h/2)
    assert(cx-radius>=0 and cy-radius>=0 and cx+radius<=w and cy+radius<=h,'sunburst circle must fit its bounds')
    local ring=(radius-inner)/(maxDepth+1);local gap=nonnegative(s.ring_gap,'sunburst ring_gap',2);assert(gap<ring,'sunburst ring_gap exceeds ring width')
    local angleGap=nonnegative(s.angle_gap,'sunburst angle_gap',1)*math.pi/180
    local px=integer(s.font_size,'sunburst font_size',12,256)
    local labelAngle=nonnegative(s.min_label_angle,'min_label_angle',15)*math.pi/180
    local labelWidth=positive(s.max_label_width,'max_label_width',104)
    local palette=colors(s,t);local out={items={},family=s.font_family or t.font_family,weight=integer(s.font_weight,'font_weight',500,1000)}
    if s.selected_id~=nil then assert(parents[s.selected_id]~=nil,'unknown sunburst selection') end
    local selected,totalLabel,totalValue=s.selected_id,s.center_label or 'Total',total
    local function inBranch(id)
      if selected==nil then return true end
      while id do if id==selected then return true end;id=parents[id] end
      return false
    end
    local function layout(nodes,start,sweep,amount,inherited)
      local cursor=start
      for i,a in ipairs(nodes) do
        local span=amount>0 and sweep*a.value/amount or 0;local d=depths[a.id]
        local r1,r2=inner+d*ring+gap/2,inner+(d+1)*ring-gap/2
        local ag=math.min(angleGap,span*.25);local mid=cursor+span/2;local rm=(r1+r2)/2
        local color=a.color or inherited or palette[(i-1)%#palette+1]
        local opacity=inBranch(a.id) and 1 or finite(s.dim_opacity,'dim_opacity',.3);assert(opacity>=0 and opacity<=1,'dim_opacity must be 0 to 1')
        local lw=math.min(labelWidth,span*rm*.72);local lh=math.min(s.show_values and 36 or 22,ring-gap-4)
        local visible=s.show_labels~=false and span>=labelAngle and lw>=20 and lh>=12 and a.value>0
        local value=a.label..(s.show_values and '\n'..format(a.value,s) or '')
        local fitted=visible and fit(value,lw,lh,px,s,s.show_values and 2 or 1) or {text='',font_size=px}
        out.items[a.id]={data=a.value>0 and annulus(cx,cy,r1,r2,cursor+ag/2,cursor+span-ag/2) or '',color=color,opacity=a.value>0 and opacity or 0,
          stroke=selected==a.id and (s.selection_color or t.warning) or color,stroke_width=selected==a.id and 2 or 0,
          text=fitted.text,font=fitted.font_size,x=cx+math.cos(mid)*rm-lw/2,y=cy+math.sin(mid)*rm-lh/2,w=math.max(1,lw),h=math.max(1,lh),
          label_color=s.label_color or (opacity<1 and t.foreground or t.background),label_opacity=visible and 1 or 0}
        if a.id==selected then totalLabel,totalValue=a.label,a.value end
        if a.children then layout(a.children,cursor,span,a.value,color) end;cursor=cursor+span
      end
    end
    layout(items,finite(s.start_angle,'start_angle',-90)*math.pi/180,2*math.pi,total,nil)
    local centerWidth=math.max(1,inner*1.65);local title=fit(totalLabel,centerWidth,22,13,s,1);local value=fit(format(totalValue,s),centerWidth,34,integer(s.value_font_size,'value_font_size',26,256),s,1)
    out.center={title=title.text,value=value.text,title_font=title.font_size,value_font=value.font_size,x=cx-centerWidth/2,w=centerWidth,y=cy-27,opacity=(s.show_center==false or inner<24) and 0 or 1}
    return out
  end)
  for _,id in ipairs(ids) do local p=parts.by_id[id]
    bind(p.shape,function(v) local a=v.items[id];return {data=a and a.data or '',fill=a and a.color or t.accent,opacity=a and a.opacity or 0,stroke=a and a.stroke or t.accent,stroke_width=a and a.stroke_width or 0} end)
    bind(p.label,function(v) local a=v.items[id];return {text=a and a.text or '',x=a and a.x or 0,y=a and a.y or 0,width=a and a.w or 1,height=a and a.h or 1,font_size=a and a.font or 12,
      font_family=v.family,font_weight=v.weight,color=a and a.label_color or t.background,opacity=a and a.label_opacity or 0} end)
  end
  bind(parts.center_title,function(v) local a=v.center;return {text=a.title,x=a.x,y=a.y,width=a.w,height=22,font_size=a.title_font,font_family=v.family,opacity=a.opacity} end)
  bind(parts.center_value,function(v) local a=v.center;return {text=a.value,x=a.x,y=a.y+24,width=a.w,height=34,font_size=a.value_font,font_family=v.family,opacity=a.opacity} end)
  return c
end)

named('candlestick_chart',function(parent,o,t)
  local w,h=positive(o.width,'candlestick width',640),positive(o.height,'candlestick height',360)
  local function candles(s) assert(not(s.items and s.candles),'use items or candles, not both');return records(s.items or s.candles or {},'candles',256) end
  local initial=candles(R.resolve(o));local ids=keys(initial)
  local indicators=records(R.resolve(o.indicators or {}),'indicators',16);local indicatorIds=keys(indicators)
  local tickCount=integer(o.tick_count,'tick_count',5,9);assert(tickCount>=2,'tick_count must be 2 to 9')
  local n=root(parent,o,w,h);local parts={items={},by_id={},indicators={},indicators_by_id={},axes=axes(n,t,tickCount),x_ticks={}}
  parts.content=n:clip{width=w,height=h};parts.volume_content=n:clip{width=w,height=h}
  parts.readout=label(n,'',0,0,w,22,t,12,t.foreground)
  for i=1,tickCount do parts.x_ticks[i]=label(n,'',0,0,64,24,t,11,t.muted,{text_align='center'}) end
  for i,a in ipairs(initial) do local p={wick=parts.content:path{stroke_width=1.5},body=rect(parts.content,0,0,0,0,t.success,0,{stroke_width=1}),volume=rect(parts.volume_content,0,0,0,0,t.success,0)}
    parts.items[i]=p;parts.by_id[a.id]=p end
  for i,a in ipairs(indicators) do local p={line=parts.content:path{stroke_width=2,stroke_join='round',stroke_cap='round'},label=label(n,'',0,0,128,20,t,11,t.foreground)}
    parts.indicators[i]=p;parts.indicators_by_id[a.id]=p end
  local fit=fitter(t)
  local c,bind=component(n,parts,o,function(s)
    assert(s.tick_count==nil or s.tick_count==tickCount,'candlestick tick_count is fixed')
    local current=candles(s);local by=index(current,ids,'candles')
    local overlays=records(s.indicators or {},'indicators',16);index(overlays,indicatorIds,'indicators')
    local b=box(s,w,h);local count=integer(s.visible_count,'visible_count',math.max(1,math.min(60,#ids)),256)
    local scroll=nonnegative(s.scroll_offset,'scroll_offset',0)
    local mode=s.x_mode or 'ordinal';assert(mode=='ordinal' or mode=='time','x_mode must be ordinal or time')
    local volumeHeight=s.show_volume and positive(s.volume_height,'volume_height',math.min(60,b.h*.22)) or 0
    local volumeGap=volumeHeight>0 and nonnegative(s.volume_gap,'volume_gap',12) or 0
    local priceHeight=b.h-volumeHeight-volumeGap;assert(priceHeight>=20,'volume leaves no room for prices')
    local slot=b.w/count;local bodyWidth=positive(s.body_width,'body_width',math.min(18,slot*.65));assert(bodyWidth<=slot,'candle body_width exceeds its slot')
    local first,last=s.time_min,s.time_max
    local previous
    for _,a in ipairs(current) do
      for _,k in ipairs{'open','high','low','close'} do a[k]=finite(a[k],'candle '..k) end
      assert(a.low<=math.min(a.open,a.close) and a.high>=math.max(a.open,a.close),'candle low/high must enclose open and close')
      a.volume=nonnegative(a.volume,'candle volume',0)
      if mode=='time' then a.time=finite(a.time,'candle time');assert(previous==nil or a.time>previous,'candle times must strictly increase');previous=a.time end
    end
    if mode=='time' then
      first=finite(first,'time_min',#current>0 and current[1].time or 0);last=finite(last,'time_max',#current>0 and current[#current].time or 1)
      if s.time_min==nil and s.time_max==nil and last==first then first,last=first-.5,last+.5 end
      assert(last>first and last-first<math.huge,'time_max must exceed time_min by a finite range')
      if s.body_width==nil and #current>1 then local gap=math.huge;for i=2,#current do gap=math.min(gap,current[i].time-current[i-1].time) end
        bodyWidth=math.min(bodyWidth,b.w*gap/(last-first)*.65)
      end
    end
    local xs,visible={},{ }
    local low,high,maxVolume=math.huge,-math.huge,0
    for i,a in ipairs(current) do
      local x=mode=='ordinal' and (i-.5-scroll)*slot or bodyWidth/2+(a.time-first)/(last-first)*(b.w-bodyWidth)
      xs[a.id]=x;visible[a.id]=x+bodyWidth/2>=0 and x-bodyWidth/2<=b.w
      if visible[a.id] then low,high=math.min(low,a.low),math.max(high,a.high);maxVolume=math.max(maxVolume,a.volume) end
    end
    local values={};local palette=colors(s,t)
    for _,a in ipairs(overlays) do
      local kind=a.kind or (a.values and 'line' or 'sma');assert(kind=='line' or kind=='sma' or kind=='ema','indicator kind must be line, sma, or ema')
      local v={}
      if kind=='line' then
        local data=list(a.values or {},'indicator values',256)
        local mapped=type(data[1])=='table'
        if mapped then local seen={};for _,p in ipairs(data) do assert(type(p)=='table' and not seen[p.id] and H.indexById({{id=p.id}},ids,'indicator point'),'indicator point IDs must be unique')
            seen[p.id]=true;v[p.id]=p.value~=nil and finite(p.value,'indicator value') or false end
        else assert(#data==#current,'indicator values must match the current candles');for i,value in ipairs(data) do v[current[i].id]=value~=false and finite(value,'indicator value') or false end end
      else
        assert(a.values==nil,'computed indicators do not accept values')
        local period=integer(a.period,'indicator period',5,256)
        local source=a.source or 'close';assert(source=='open' or source=='high' or source=='low' or source=='close','invalid indicator source')
        local sum,ema=0,nil;local alpha=2/(period+1)
        for i,item in ipairs(current) do
          if kind=='sma' then sum=sum+item[source];if i>period then sum=sum-current[i-period][source] end;v[item.id]=i>=period and finite(sum/period,'moving average') or false
          else ema=ema==nil and item[source] or ema+(item[source]-ema)*alpha;v[item.id]=finite(ema,'moving average') end
        end
      end
      values[a.id]=v
      for id,value in pairs(v) do if value~=false and visible[id] then low,high=math.min(low,value),math.max(high,value) end end
    end
    if low==math.huge then low,high=0,1 elseif low==high then local d=math.max(1,math.abs(low)*.02);low,high=low-d,high+d
    else local d=(high-low)*nonnegative(s.range_padding,'range_padding',.05);low,high=low-d,high+d end
    low,high=finite(s.min,'candlestick min',low),finite(s.max,'candlestick max',high)
    assert(high>low and high-low<math.huge,'candlestick max must exceed min by a finite range')
    local vm=positive(s.volume_max,'volume_max',maxVolume>0 and maxVolume or 1)
    local function pos(v) return priceHeight*(1-(v-low)/(high-low)) end
    local out={items={},indicators={},ticks={},x_ticks={},box=b,price_h=priceHeight,volume_h=volumeHeight,volume_y=b.y+priceHeight+volumeGap,
      family=s.font_family or t.font_family,grid=s.grid~=false,axis_color=s.axis_color or t.border,tick_color=s.tick_color or t.muted}
    if s.selected_id~=nil then H.indexById({{id=s.selected_id}},ids,'candle selection') end
    for _,a in ipairs(current) do
      local x=xs[a.id];local y1,y2=pos(a.open),pos(a.close);local bh=math.max(positive(s.min_body_height,'min_body_height',1),math.abs(y2-y1))
      local color=a.color or (a.close>=a.open and (s.up_color or t.success) or (s.down_color or t.error))
      out.items[a.id]={wick=path{{x,pos(a.high)},{x,pos(a.low)}},x=x-bodyWidth/2,y=(y1+y2-bh)/2,w=bodyWidth,h=bh,
        color=color,fill=s.hollow and a.close>=a.open and '#00000000' or color,stroke=s.selected_id==a.id and (s.selection_color or t.warning) or color,
        sw=s.selected_id==a.id and 2.5 or 1,vh=volumeHeight*clamp(a.volume/vm),opacity=visible[a.id] and 1 or 0}
    end
    for i,a in ipairs(overlays) do local data={};local open=false
      for _,item in ipairs(current) do local value=values[a.id][item.id]
        if value~=nil and value~=false then data[#data+1]=(open and 'L %g %g' or 'M %g %g'):format(xs[item.id],pos(value));open=true else open=false end
      end
      out.indicators[a.id]={data=table.concat(data,' '),color=a.color or palette[(i-1)%#palette+1],width=positive(a.line_width,'indicator line_width',2),label=a.label,
        x=b.x+b.w-138,y=b.y+6+(i-1)*20,opacity=s.show_legend and 1 or 0}
    end
    for i=1,tickCount do local q=(i-1)/(tickCount-1);out.ticks[i]={text=format(low+q*(high-low),s.axis_format or {decimals=2,grouping=false}),
      x=0,y=b.y+priceHeight*(1-q)-12,w=math.max(1,b.x-8),align='right',data=path{{b.x,b.y+priceHeight*(1-q)},{b.x+b.w,b.y+priceHeight*(1-q)}}}
      local j=mode=='ordinal' and math.floor(scroll+.5+q*math.max(0,count-1)+1) or #current>0 and math.floor(1+q*(#current-1)+.5) or 0
      local item=current[j];local title=item and (item.label~=tostring(item.id) and item.label or item.time~=nil and tostring(item.time) or tostring(j)) or ''
      if mode=='time' then local value=first+q*(last-first)
        if s.time_format~=nil then assert(type(s.time_format)=='function','time_format must be a function');title=tostring(s.time_format(value))
        else title=format(value,s.time_axis_format or {decimals=0,grouping=false}) end
      end
      local tw=math.max(1,b.w/tickCount-8);local fitted=fit(title,tw,24,11,s,1)
      local tx=mode=='time' and bodyWidth/2+q*(b.w-bodyWidth) or item and xs[item.id] or q*(b.w-slot)+slot/2
      out.x_ticks[i]={text=fitted.text,font=fitted.font_size,x=b.x+tx-tw/2,w=tw,y=b.y+b.h+8}
    end
    out.baseline=path{{b.x,b.y+priceHeight},{b.x+b.w,b.y+priceHeight}}
    local selected;if s.selected_id~=nil then selected=by[s.selected_id] else selected=current[#current] end
    local value=selected and ('%s   O %s   H %s   L %s   C %s'):format(selected.label,format(selected.open,s.value_format or {decimals=2}),format(selected.high,s.value_format or {decimals=2}),format(selected.low,s.value_format or {decimals=2}),format(selected.close,s.value_format or {decimals=2})) or ''
    local fitted=fit(value,b.w,22,12,s,1);out.readout={text=fitted.text,font=fitted.font_size,x=b.x,w=b.w,opacity=s.show_readout and 1 or 0};return out
  end)
  bind(parts.content,function(v) return {x=v.box.x,y=v.box.y,width=v.box.w,height=v.price_h} end)
  bind(parts.volume_content,function(v) return {x=v.box.x,y=v.volume_y,width=v.box.w,height=v.volume_h,opacity=v.volume_h>0 and 1 or 0} end);bindAxes(bind,parts.axes)
  bind(parts.readout,function(v) local a=v.readout;return {text=a.text,x=a.x,y=0,width=a.w,font_size=a.font,font_family=v.family,opacity=a.opacity} end)
  for i,node in ipairs(parts.x_ticks) do bind(node,function(v) local a=v.x_ticks[i];return {text=a.text,x=a.x,y=a.y,width=a.w,font_size=a.font,font_family=v.family,color=v.tick_color} end) end
  for _,id in ipairs(ids) do local p=parts.by_id[id]
    bind(p.wick,function(v) local a=v.items[id];return {data=a and a.wick or '',stroke=a and a.color or t.success,opacity=a and a.opacity or 0} end)
    bind(p.body,function(v) local a=v.items[id];return {x=a and a.x or 0,y=a and a.y or 0,width=a and a.w or 0,height=a and a.h or 0,fill=a and a.fill or t.success,stroke=a and a.stroke or t.success,stroke_width=a and a.sw or 1,opacity=a and a.opacity or 0} end)
    bind(p.volume,function(v) local a=v.items[id];return {x=a and a.x or 0,y=a and v.volume_h-a.vh or 0,width=a and a.w or 0,height=a and a.vh or 0,fill=a and a.color or t.success,opacity=a and a.opacity*.55 or 0} end)
  end
  for _,id in ipairs(indicatorIds) do local p=parts.indicators_by_id[id]
    bind(p.line,function(v) local a=v.indicators[id];return {data=a and a.data or '',stroke=a and a.color or t.accent,stroke_width=a and a.width or 2} end)
    bind(p.label,function(v) local a=v.indicators[id];return {text=a and a.label or '',x=a and a.x or 0,y=a and a.y or 0,color=a and a.color or t.accent,font_family=v.family,opacity=a and a.opacity or 0} end)
  end
  return c
end)

local function head(points,size)
  if #points<2 then return '' end
  local b=points[#points];local a
  for i=#points-1,1,-1 do if points[i][1]~=b[1] or points[i][2]~=b[2] then a=points[i];break end end
  if not a then return '' end
  local dx,dy=b[1]-a[1],b[2]-a[2];local length=math.sqrt(dx*dx+dy*dy);dx,dy=dx/length,dy/length
  return path{{b[1]-dx*size-dy*size*.5,b[2]-dy*size+dx*size*.5},b,{b[1]-dx*size+dy*size*.5,b[2]-dy*size-dx*size*.5}},true
end
local function routed(from,to,a)
  local points={from}
  if a.via then for _,p in ipairs(list(a.via,'connection via',32)) do assert(type(p)=='table','connection via must contain points');points[#points+1]={finite(p.x or p[1],'via x'),finite(p.y or p[2],'via y')} end
  elseif a.route~='straight' then local x=(from[1]+to[1])/2;points[#points+1]={x,from[2]};points[#points+1]={x,to[2]} end
  points[#points+1]=to
  local longest,lx,ly=0,(from[1]+to[1])/2,(from[2]+to[2])/2
  for i=2,#points do local p,q=points[i-1],points[i];local length=math.sqrt((p[1]-q[1])^2+(p[2]-q[2])^2)
    if length>longest then longest,lx,ly=length,(p[1]+q[1])/2,(p[2]+q[2])/2 end end
  return points,lx,ly,longest
end
local function roundRect(w,h,r)
  r=math.min(r,w/2,h/2)
  return ('M %g 0 L %g 0 Q %g 0 %g %g L %g %g Q %g %g %g %g L %g %g Q 0 %g 0 %g L 0 %g Q 0 0 %g 0 Z'):
    format(r,w-r,w,w,r,w,h-r,w,h,w-r,h,r,h,h,h-r,r,r)
end

named('swimlane_diagram',function(parent,o,t)
  local w,h=positive(o.width,'swimlane width',800),positive(o.height,'swimlane height',360)
  local orientation=o.orientation or 'horizontal';assert(orientation=='horizontal' or orientation=='vertical','swimlane orientation must be horizontal or vertical')
  local vertical=orientation=='vertical'
  local initial=R.resolve(o);local lanes=records(initial.lanes or {'Person','Service'},'swimlanes',16);assert(#lanes>0,'swimlane diagram requires a lane')
  local nodes=records(initial.nodes or {},'swimlane nodes',128);local edges=records(initial.edges or {},'swimlane edges',256)
  local laneIds,nodeIds,edgeIds=keys(lanes),keys(nodes),keys(edges)
  local n=root(parent,o,w,h);local parts={lanes={},lanes_by_id={},nodes={},by_id={},edges={},edges_by_id={}}
  for i,a in ipairs(lanes) do local p={background=rect(n,0,0,1,1,t.surface,0,{stroke=t.border,stroke_width=1}),header=rect(n,0,0,1,1,t.surface_alt,0),label=label(n,'',0,0,1,1,t,14,t.foreground,{text_align='center'})}
    parts.lanes[i]=p;parts.lanes_by_id[a.id]=p end
  parts.content=n:clip{width=w,height=h}
  for i,a in ipairs(edges) do local p={line=parts.content:path{stroke_width=2,stroke_cap='round',stroke_join='round'},arrow=parts.content:path{stroke_width=0},
      label=label(parts.content,'',0,0,1,24,t,12,t.foreground,{text_align='center'})}
    parts.edges[i]=p;parts.edges_by_id[a.id]=p end
  for i,a in ipairs(nodes) do local p={shape=parts.content:path{stroke_width=1.5},label=label(parts.content,'',0,0,1,1,t,14,t.foreground,{text_align='center'})}
    parts.nodes[i]=p;parts.by_id[a.id]=p end
  local fit=fitter(t)
  local c,bind=component(n,parts,o,function(s,ctx)
    assert((s.orientation or 'horizontal')==orientation,'swimlane orientation is fixed')
    local currentLanes=records(s.lanes or initial.lanes or {'Person','Service'},'swimlanes',16);index(currentLanes,laneIds,'swimlanes');assert(#currentLanes==#laneIds,'swimlane count is fixed')
    local current=records(s.nodes or {},'swimlane nodes',128);index(current,nodeIds,'swimlane nodes')
    local connections=records(s.edges or {},'swimlane edges',256);index(connections,edgeIds,'swimlane edges')
    local header=positive(s.lane_header_size,'lane_header_size',vertical and 54 or 128)
    local flow,cross=(vertical and h or w)-header,vertical and w or h;assert(flow>32,'swimlane header leaves no content')
    local laneHeight=cross/#currentLanes;local laneIndex={};for i,a in ipairs(currentLanes) do laneIndex[a.id]=i end
    local columns,counters=1,{}
    for _,a in ipairs(current) do assert(laneIndex[a.lane],'node must reference an existing lane')
      counters[a.lane]=(counters[a.lane] or 0)+1;a.column=integer(a.column,'node column',counters[a.lane],64);columns=math.max(columns,a.column) end
    columns=integer(s.columns,'swimlane columns',columns,64);for _,a in ipairs(current) do assert(a.column<=columns,'node column exceeds diagram columns') end
    local slot=flow/columns
    local nw=positive(s.node_width,'node_width',vertical and math.min(140,laneHeight-20) or math.min(140,slot-20))
    local nh=positive(s.node_height,'node_height',vertical and math.min(56,slot-20) or math.min(56,laneHeight-20))
    assert((vertical and nh or nw)<=slot-12 and (vertical and nw or nh)<=laneHeight-12,'swimlane nodes do not fit their slots')
    local time=clock(s,ctx);local duration=nonnegative(s.draw_duration,'draw_duration',.35)
    local out={lanes={},nodes={},edges={},body={x=vertical and 0 or header,y=vertical and header or 0,w=vertical and cross or flow,h=vertical and flow or cross},family=s.font_family or t.font_family,weight=integer(s.font_weight,'font_weight',500,1000),label_background=H.label_background(s,4)}
    if s.active_id~=nil then H.indexById({{id=s.active_id}},nodeIds,'active node') end
    if s.active_lane~=nil then H.indexById({{id=s.active_lane}},laneIds,'active lane') end
    for i,a in ipairs(currentLanes) do
      local lx,ly,lw,lh=vertical and (i-1)*laneHeight or 0,vertical and 0 or (i-1)*laneHeight,vertical and laneHeight or w,vertical and h or laneHeight
      local hw,hh=vertical and laneHeight or header,vertical and header or laneHeight
      local title=fit(a.label,hw-12,hh-8,integer(s.lane_font_size,'lane_font_size',14,256),s,2)
      out.lanes[a.id]={x=lx,y=ly,w=lw,h=lh,hw=hw,hh=hh,text=title.text,font=title.font_size,
        fill=a.color or ((i%2==1) and (s.lane_fill or t.surface) or (s.alternate_lane_fill or t.surface_alt)),header=a.header_fill or (s.active_lane==a.id and t.accent or t.surface_alt),color=s.active_lane==a.id and t.background or t.foreground}
    end
    for _,a in ipairs(current) do
      local flowCenter=(a.column-.5)*slot;local crossCenter=(laneIndex[a.lane]-.5)*laneHeight
      local x=finite(a.x,'node x',(vertical and crossCenter or flowCenter)-nw/2)
      local y=finite(a.y,'node y',(vertical and flowCenter or crossCenter)-nh/2)
      local kind=a.kind or 'process';assert(kind=='process' or kind=='decision' or kind=='start' or kind=='end','invalid swimlane node kind')
      local data=kind=='decision' and path({{nw/2,0},{nw,nh/2},{nw/2,nh},{0,nh/2}},true) or roundRect(nw,nh,(kind=='start' or kind=='end') and math.min(nw,nh)/2 or nonnegative(s.radius,'node radius',8))
      local inset=kind=='decision' and .55 or .85;local tw,th=nw*inset,nh*inset
      local value=a.label..(a.detail and '\n'..tostring(a.detail) or '')
      local title=fit(value,tw,th,integer(s.font_size,'swimlane font_size',14,256),s,a.detail and 3 or 2)
      local progress=clamp(finite(a.progress,'node progress',1))*reveal(time,a.at,nonnegative(a.duration,'node duration',duration),s.animate)
      out.nodes[a.id]={x=x,y=y,w=nw,h=nh,data=data,text=title.text,font=title.font_size,tw=tw,th=th,color=a.color or t.foreground,
        fill=a.fill or t.surface_alt,stroke=s.active_id==a.id and (s.selection_color or t.warning) or a.stroke or t.border,sw=s.active_id==a.id and 2.5 or 1.5,opacity=progress}
    end
    for _,a in ipairs(connections) do
      H.indexById({{id=a.from},{id=a.to}},nodeIds,'edge endpoint')
      local from,to=out.nodes[a.from],out.nodes[a.to]
      local kind=a.kind or 'arrow';assert(kind=='arrow' or kind=='line','edge kind must be arrow or line')
      assert(a.route==nil or a.route=='orthogonal' or a.route=='straight','edge route must be orthogonal or straight')
      if from and to then
        local f,z
        if a.from==a.to then f={from.x+from.w,from.y+from.h/2};z={from.x+from.w/2,from.y}
        elseif vertical then
          if from.y==to.y then local sign=to.x>from.x and 1 or -1;f={from.x+from.w/2+sign*from.w/2,from.y+from.h/2};z={to.x+to.w/2-sign*to.w/2,to.y+to.h/2}
          else local sign=to.y>from.y and 1 or -1;f={from.x+from.w/2,from.y+from.h/2+sign*from.h/2};z={to.x+to.w/2,to.y+to.h/2-sign*to.h/2} end
        else
          if from.x==to.x then local sign=to.y>from.y and 1 or -1;f={from.x+from.w/2,from.y+from.h/2+sign*from.h/2};z={to.x+to.w/2,to.y+to.h/2-sign*to.h/2}
          else local sign=to.x>from.x and 1 or -1;f={from.x+from.w/2+sign*from.w/2,from.y+from.h/2};z={to.x+to.w/2-sign*to.w/2,to.y+to.h/2} end
        end
        local spec=a
        if a.from==a.to and not a.via then spec={via={{f[1]+20,f[2]},{f[1]+20,z[2]-20},{z[1],z[2]-20}}}
        elseif vertical and a.route~='straight' and not a.via then spec={via={{f[1],(f[2]+z[2])/2},{z[1],(f[2]+z[2])/2}}} end
        local points,lx,ly,length=routed(f,z,spec);local tw=math.max(20,math.min(140,length-8))
        local title=fit(a.label~=tostring(a.id) and a.label or '',tw-8,24,integer(s.edge_font_size,'edge_font_size',12,256),s,1)
        local edgeDuration=nonnegative(a.duration,'edge duration',duration);local progress=clamp(finite(a.progress,'edge progress',1))*reveal(time,a.at,edgeDuration,s.animate)
        local fade=reveal(time,a.at and a.at+edgeDuration or nil,nonnegative(s.label_fade_duration,'label_fade_duration',.12),s.animate)
        out.edges[a.id]={data=path(points),head=kind=='arrow' and head(points,positive(s.arrow_size,'arrow_size',7)) or '',progress=progress,
          opacity=from.opacity*to.opacity,color=a.color or t.accent,sw=positive(a.line_width or s.line_width,'edge line_width',2),
          text=title.text,font=title.font_size,x=lx-tw/2,y=ly-12,w=tw,label_opacity=progress>=1 and fade*from.opacity*to.opacity or 0}
      end
    end
    local boxes={}
    for _,a in pairs(out.edges) do
      if a.text~='' and a.opacity>0 then
        local m=M.text.measure_text(a.text,{width=100000,font_size=a.font,font_family=out.family,font_weight=500,wrap='none'})
        boxes[#boxes+1]={x=a.x+(a.w-m.width)/2-4,y=a.y,width=m.width+8,height=24}
      end
    end
    for _,a in pairs(out.edges) do a.data=M.geometry._path_rect_gaps(a.data,boxes,a.progress) end
    return out
  end)
  bind(parts.content,function(v) local a=v.body;return {x=a.x,y=a.y,width=a.w,height=a.h} end)
  for _,id in ipairs(laneIds) do local p=parts.lanes_by_id[id]
    bind(p.background,function(v) local a=v.lanes[id];return {x=a.x,y=a.y,width=a.w,height=a.h,fill=a.fill} end)
    bind(p.header,function(v) local a=v.lanes[id];return {x=a.x,y=a.y,width=a.hw,height=a.hh,fill=a.header} end)
    bind(p.label,function(v) local a=v.lanes[id];return {x=a.x+6,y=a.y+4,width=a.hw-12,height=a.hh-8,text=a.text,font_size=a.font,font_family=v.family,color=a.color} end)
  end
  for _,id in ipairs(nodeIds) do local p=parts.by_id[id]
    bind(p.shape,function(v) local a=v.nodes[id];return {x=a and a.x or 0,y=a and a.y or 0,data=a and a.data or '',fill=a and a.fill or t.surface_alt,stroke=a and a.stroke or t.border,stroke_width=a and a.sw or 1.5,opacity=a and a.opacity or 0} end)
    bind(p.label,function(v) local a=v.nodes[id];return {x=a and a.x+(a.w-a.tw)/2 or 0,y=a and a.y+(a.h-a.th)/2 or 0,width=a and a.tw or 1,height=a and a.th or 1,text=a and a.text or '',font_size=a and a.font or 14,font_family=v.family,font_weight=v.weight,color=a and a.color or t.foreground,opacity=a and a.opacity or 0} end)
  end
  for _,id in ipairs(edgeIds) do local p=parts.edges_by_id[id]
    bind(p.line,function(v) local a=v.edges[id];return {data=a and a.data or '',stroke=a and a.color or t.accent,stroke_width=a and a.sw or 2,trim_end=1,opacity=a and a.progress>0 and a.opacity or 0} end)
    bind(p.arrow,function(v) local a=v.edges[id];return {data=a and a.head or '',fill=a and a.color or t.accent,opacity=a and a.progress>=1 and a.opacity or 0} end)
    bind(p.label,function(v) local a=v.edges[id];local b=v.label_background;return {x=a and a.x+4 or 0,y=a and a.y or 0,width=a and a.w-8 or 1,text=a and a.text or '',font_size=a and a.font or 12,font_family=v.family,opacity=a and a.label_opacity or 0,
      background_color=b.background_color,background_radius=b.background_radius,background_padding_x=b.background_padding_x,background_padding_y=b.background_padding_y} end)
  end
  return c
end)


end
