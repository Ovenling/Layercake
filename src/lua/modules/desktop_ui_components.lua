
return function(M,H,UI)
local U,ease,mix,icon=UI.U,UI.ease,UI.mix,UI.icon
local pi,sin=math.pi,math.sin
local function border(c,w)return {stroke=c,stroke_width=w or 1.5}end
local apps={
  {label='Files',icon='folder',color='#2786EC',running=true},
  {label='Inbox',icon='mail',color='#6657DF',badge=6},
  {label='Messages',icon='message-circle',color='#10866C',running=true,badge=2},
  {label='Browser',icon='compass',color='#1862C9',running=true},
  {label='Notes',icon='notebook-pen',color='#BC671A'},
  {label='Music',icon='music-2',color='#E43761'},
  {label='Photos',icon='aperture',color='#814DD0'},
  {label='Settings',icon='settings',color='#526780'},
}
local function dockView(s,v,t,initial)
  local items=U.array(s.apps==nil and apps or s.apps,'apps',2,10)
  local n=#items
  local p=v.p
  local target=U.integer(s.launch,'launch',math.ceil(n*.75),1,n)
  local route=1+(n-1)*ease(p,0,.43)+(target-n)*ease(p,.44,.64)
  local hover=U.number(s.hover,'hover',route,1,n)
  local magnify=U.number(s.magnification,'magnification',.7,0,1)
  local animate=s.hover==nil or s.launch~=nil
  local tap=animate and hover==target and (ease(p,.63,.685)-ease(p,.685,.725)) or 0
  local leap=U.clamp((p-.69)/.27)
  local jump=animate and math.abs(sin(leap*2*pi))*(1-leap)^1.45 or 0
  local active=math.floor(hover+.5)
  local size=math.min(76,745/(n+1.3))
  local x=0
  v.icons={}
  for i,item in ipairs(items) do
    assert(type(item)=='table','apps must contain records')
    local name=U.string(item.label,'apps.label')
    assert(name:find('%S'),'apps.label is required')
    local symbol=U.string(item.icon,'apps.icon')
    if s==initial then M._lucide_path(symbol) end
    local distance=i-hover
    local lift=magnify*math.exp(-distance*distance)
    local scale=size/72*(1+.68*lift-.095*(i==target and tap or 0))
    local r=36*scale
    local y=249-r-18*lift-(i==target and 59*jump or 0)
    v.icons[i]={name=name,symbol=symbol,color=U.color(item.color,t.info),
      badge=U.integer(item.badge,'apps.badge',0,0,999),running=U.boolean(item.running,'apps.running',false),
      x=x+r,y=y,scale=scale}
    x=x+2*r+15
  end
  -- Accumulate the actual magnified sizes before centering. The lens can
  -- move smoothly between two icons without letting them collide.
  v.width=x+29
  for _,item in ipairs(v.icons) do item.x=item.x+(940-v.width)*.5+22 end
  local lo=math.floor(hover)
  local a,b=v.icons[lo],v.icons[math.min(n,lo+1)]
  v.px=mix(a.x,b.x,hover-lo)
  v.py=223+12*sin(pi*p*3)+36*ease(p,.85,1)
  v.active=v.icons[active]
  v.tooltip=animate and 1-ease(p,.64,.69) or 1
  v.press=tap
  v.launch=target
  v.run=animate and ease(p,.69,.78) or 0
end
local function dockArt(g,t,first)
  local function track(v)return {x=(940-v.width)*.5,width=v.width}end
  g:rect('shade',0,165,10,124,t.shadow,33,{opacity=.48},track)
  g:rect('tray',0,157,10,124,t.surface,33,border(t.border),track)
  for i,item in ipairs(first.icons) do
    local k=tostring(i)
    local tile=g:group('app_'..k,nil,function(v)
      local a=v.icons[i]
      return {x=a.x,y=a.y,scale=a.scale}
    end)
    tile:rect('drop_'..k,-36,-31,72,72,t.shadow,19,{opacity=.45})
    tile:rect('tile_'..k,-36,-36,72,72,item.color,19,border('#45FFFFFF'))
    tile:path('shine_'..k,'M-35 -16 Q-35 -35 -16 -35 H16 Q35 -35 35 -16 V-10 Q-5 7 -35 5Z','#20FFFFFF')
    icon(tile,'symbol_'..k,item.symbol,0,0,40,'#FFFFFF')
    g:circle('running_'..k,0,264,3.5,t.accent,nil,function(v)
      local a=v.icons[i]
      return {x=a.x-3.5,fill=v.accent,opacity=a.running and 1 or (v.launch==i and v.run or 0)}
    end)
    if item.badge>0 then
      local w=item.badge>=100 and 38 or (item.badge>=10 and 30 or 24)
      tile:rect('badge_'..k,29-w*.5,-41,w,24,'#DF354D',12,border(t.surface,2))
      tile:text('count_'..k,tostring(item.badge),29-w*.5,-41,w,24,14,'#FFFFFF')
    end
  end
  local tip=g:group('tooltip',nil,function(v)
    local a=v.active
    return {x=U.clamp(a.x,92,848),y=a.y-36*a.scale-67,opacity=v.tooltip}
  end)
  tip:rect('bubble',-85,0,170,45,t.surface_alt,15,border(t.border))
  tip:path('notch','M-10 44 H10 L0 53Z',t.surface_alt)
  tip:text('name','',-76,0,152,45,20,t.foreground,nil,function(v)return {text=v.active.name}end)
  UI.pointer(g,'pointer',function(v)return {x=v.px,y=v.py,press=v.press,opacity=1}end)
end
H.named('app_dock',UI.builder(940,332,
  {apps=true,hover=true,launch=true,magnification=true},dockView,dockArt,{'apps'}))
end
