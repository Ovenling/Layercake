
return function(M,H)
local A=require('layercake.animated_props_helpers')(M,H)
local tau=2*math.pi
local clear='#00000000'
local pale='#fffff4fa'
local placement={x=true,y=true,width=true,height=true,opacity=true,name=true,start=true}

local function check(s,allowed,name)
  for key in pairs(s) do
    assert(placement[key] or allowed[key],'unsupported '..name..' option: '..tostring(key))
  end
end

local function elapsed(s,ctx)
  local start=A.number(s.start,'start',0,0,86400)
  return math.max(0,(ctx.time or 0)-start)
end

local function period(s,default)
  return A.number(s.period,'period',default,.1,60)
end

local function mix(a,b,amount)
  local out={}
  for i=2,8,2 do
    local from,to=tonumber(a:sub(i,i+1),16),tonumber(b:sub(i,i+1),16)
    out[#out+1]=math.floor(from+(to-from)*amount+.5)
  end
  return ('#%02x%02x%02x%02x'):format(table.unpack(out))
end

local function alpha(color,fraction)
  return ('#%02x%s'):format(math.floor(tonumber(color:sub(2,3),16)*fraction+.5),color:sub(4))
end

local function gradient(kind,...)
  local stops={...}
  local parts={}
  for i=1,#stops,2 do
    parts[#parts+1]=('%s %g%%'):format(stops[i+1],stops[i])
  end
  return kind..'-gradient('..table.concat(parts,', ')..')'
end

local function linear(x,y,xx,yy,...)
  return {gradient=gradient('linear',...),gradient_start_x=x,gradient_start_y=y,
    gradient_end_x=xx,gradient_end_y=yy}
end

local function polygon(points,closed)
  local path=M.path():move_to(points[1][1],points[1][2])
  for i=2,#points do path:line_to(points[i][1],points[i][2]) end
  if closed~=false then path:close() end
  return path
end

local function outline(parent,data,width)
  return parent:path{data=data,fill=clear,stroke_width=width,stroke_cap='round',stroke_join='round'}
end

local function disc(parent,r,x,y)
  return parent:ellipse{x=(x or 0)-r,y=(y or 0)-r,width=2*r,height=2*r}
end

local function bindArray(nodes,bind,key)
  for i,node in ipairs(nodes) do bind(node,function(v) return v[key][i] end) end
end

local heartOptions={color=true,second_color=true,highlight_color=true,spacing=true,period=true,
  strength=true,stagger=true,highlight=true}
local function heartShape()
  return M.path():move_to(0,-.48)
    :cubic_to(-.34,-.97,-.92,-.81,-1,-.39)
    :cubic_to(-1.09,.04,-.60,.48,0,.92)
    :cubic_to(.60,.48,1.09,.04,1,-.39)
    :cubic_to(.92,-.81,.34,-.97,0,-.48):close()
end

H.named('heart_lamps',function(parent,o,t)
  return A.build(parent,o,t,820,360,64,48,function(s,ctx,w,h)
    check(s,heartOptions,'heart_lamps')
    local spacing=A.number(s.spacing,'spacing',2.85,2.1,4.2)
    local strength=A.number(s.strength,'strength',.88,0,1)
    local stagger=A.number(s.stagger,'stagger',.22,0,1)
    local bright=A.color(s.highlight_color,pale)
    local show=A.boolean(s.highlight,'highlight',true)
    local phase=elapsed(s,ctx)/period(s,1.85)
    local colors={A.color(s.color,'#ff278d'),A.color(s.second_color,'#ff455f')}
    local scale=math.min(w/(spacing+2.62),h*.43)
    local out={lamps={}}
    for i,color in ipairs(colors) do
      local pulse=(.5+.5*math.cos(tau*(phase-(i-1)*stagger)))^2*strength
      local halo=gradient('radial',0,alpha(color,.42),42,alpha(color,.16),100,alpha(color,0))
      out.lamps[i]={
        root={x=w*.5+(i-1.5)*spacing*scale,y=h*.48,scale=scale},
        halo={gradient=halo,opacity=.34+.55*pulse},
        housing={fill=A.shade(color,.11),stroke=mix(A.shade(color,.30),'#ff251d39',.45)},
        lens=linear(-.35,-.68,.44,.84,0,A.shade(color,.36),39,A.shade(color,.13),100,A.shade(color,.24)),
        spill={stroke=color,opacity=.15+.27*pulse},
        tube={stroke=color,opacity=.77+.23*pulse},
        core={stroke=mix(color,bright,.64),opacity=.51+.49*pulse},
        highlight={stroke=bright,opacity=show and .19+.81*pulse or 0},
      }
    end
    return out
  end,function(n)
    local heart=heartShape()
    local highlight=M.path():move_to(-.83,-.25):cubic_to(-.98,-.64,-.52,-.85,-.24,-.60)
    local p={lamps={}}
    for i=1,2 do
      local lamp={root=n:group{}}
      p.lamps[i]=lamp
      lamp.halo=disc(lamp.root,1.3,0,.04)
      lamp.housing=lamp.root:path{data=heart,y=.055,stroke_width=.145,stroke_join='round'}
      lamp.lens=lamp.root:path{data=heart,fill=clear}
      lamp.spill=outline(lamp.root,heart,.19)
      lamp.tube=outline(lamp.root,heart,.079)
      lamp.core=outline(lamp.root,heart,.024)
      lamp.highlight=outline(lamp.root,highlight,.022)
    end
    return p
  end,function(p,bind)
    for i,lamp in ipairs(p.lamps) do
      A.bind(lamp,bind,{'root','halo','housing','lens','spill','tube','core','highlight'},function(v) return v.lamps[i] end)
    end
  end)
end)

local wheelOptions={spokes=true,rpm=true,glint_speed=true,color=true,glint_color=true,second_color=true}
local rimArcs={{-114,-80},{-81,-42},{-43,-5}}
local function arc(radius,from,to)
  return M._path_from_svg(A.arc(0,0,radius,math.rad(from),math.rad(to)))
end

H.named('wheel_glint',function(parent,o,t)
  return A.build(parent,o,t,470,460,48,48,function(s,ctx,w,h)
    check(s,wheelOptions,'wheel_glint')
    local count=A.integer(s.spokes,'spokes',6,4,12)
    local rpm=A.number(s.rpm,'rpm',16,-240,240)
    local glintSpeed=A.number(s.glint_speed,'glint_speed',-49,-1080,1080)
    local time=elapsed(s,ctx)
    local alloy=A.color(s.color,'#9ea8c9')
    local hot=A.color(s.glint_color,'#ff3ecb')
    local warm=A.color(s.second_color,'#ffc379')
    local deep=A.shade(alloy,.20)
    local shade=A.shade(alloy,.45)
    local bright=mix(alloy,pale,.70)
    local out={
      body={x=w*.5,y=h*.5,scale=math.min(w,h)*.45},
      rotor={rotation=(time*rpm*6)%360},glint={rotation=(time*glintSpeed)%360},
      tire=linear(.40,0,1.32,1.86,0,'#ff302939',28,'#ff171621',59,'#ff090914',100,'#ff282334'),
      tread={stroke='#ff3c3549'},seam={stroke=A.shade(alloy,.34)},
      rim=linear(.55,.03,1.02,1.65,0,bright,24,alloy,45,deep,65,shade,89,bright,100,deep),
      lip={stroke=mix(alloy,pale,.35)},
      barrel=linear(.24,.09,1.16,1.46,0,'#ff100e1b',41,'#ff312942',100,'#ff151124'),
      inner_lip={stroke=shade},
      hub=linear(.14,0,.27,.36,0,bright,33,alloy,56,deep,82,shade,100,bright),
      cap=linear(.11,0,.16,.24,0,shade,48,deep,79,alloy,100,shade),
      bolt={fill=bright,stroke=deep},valve={fill=bright,stroke=shade},
      spokes={},spoke_edges={},arc_segments={
        {stroke=mix(hot,'#ff6e72ff',.65)}, {stroke=hot}, {stroke=warm},
      },
      arc_glow={stroke=hot,opacity=.26+.12*math.sin(time*3.3)^2},
      arc_core={stroke=mix(warm,pale,.64),opacity=.85},
    }
    for i=1,count do
      out.spokes[i]=linear(.37,-.14,.48,.15,0,shade,17,bright,40,alloy,68,shade,100,deep)
      out.spoke_edges[i]={stroke=mix(alloy,pale,.33)}
    end
    return out
  end,function(n,w,h,s)
    local p={body=n:group{},spokes={},spoke_edges={},arc_segments={}}
    p.tire=disc(p.body,1)
    local tread=M.path()
    for i=0,35 do
      local a=i*tau/36
      tread:move_to(.925*math.cos(a),.925*math.sin(a))
        :line_to(.974*math.cos(a+.033),.974*math.sin(a+.033))
    end
    p.tread=outline(p.body,tread,.013)
    p.seam=p.body:ellipse{x=-.913,y=-.913,width=1.826,height=1.826,fill=clear,stroke_width=.014}
    p.rim=disc(p.body,.85)
    p.lip=p.body:ellipse{x=-.816,y=-.816,width=1.632,height=1.632,fill=clear,stroke_width=.012}
    p.barrel=disc(p.body,.751)
    p.inner_lip=p.body:ellipse{x=-.738,y=-.738,width=1.476,height=1.476,fill=clear,stroke_width=.019}
    p.rotor=p.body:group{}
    local shape=M.path():move_to(.12,-.056):line_to(.32,-.086)
      :cubic_to(.50,-.111,.63,-.152,.724,-.131):line_to(.757,-.047)
      :line_to(.696,.070):line_to(.38,.029):line_to(.13,.115):close()
    local edge=polygon({{.275,-.058},{.50,-.099},{.712,-.108}},false)
    local count=A.integer(s.spokes,'spokes',6,4,12)
    for i=1,count do
      local rotation=(i-1)*360/count
      p.spokes[i]=p.rotor:path{data=shape,rotation=rotation,fill=clear}
      p.spoke_edges[i]=outline(p.rotor,edge,.011)
      p.spoke_edges[i]:set{rotation=rotation}
    end
    p.hub=disc(p.rotor,.245)
    p.cap=disc(p.rotor,.128)
    p.bolts={}
    for i=1,5 do
      local a=i*tau/5
      p.bolts[i]=p.rotor:ellipse{x=.185*math.cos(a)-.021,y=.185*math.sin(a)-.021,
        width=.042,height=.042,stroke_width=.011}
    end
    p.valve=p.rotor:ellipse{x=.756,y=-.016,width=.054,height=.027,stroke_width=.012}
    p.glint=p.body:group{}
    p.arc_glow=outline(p.glint,arc(.827,-116,-4),.122)
    for i,range in ipairs(rimArcs) do p.arc_segments[i]=outline(p.glint,arc(.829,range[1],range[2]),.039) end
    p.arc_core=outline(p.glint,arc(.833,-61,-38),.021)
    return p
  end,function(p,bind)
    A.bind(p,bind,{'body','tire','tread','seam','rim','lip','barrel','inner_lip','rotor','hub','cap',
      'valve','glint','arc_glow','arc_core'})
    for _,key in ipairs{'spokes','spoke_edges','arc_segments'} do bindArray(p[key],bind,key) end
    for _,bolt in ipairs(p.bolts) do bind(bolt,function(v) return v.bolt end) end
  end,{'spokes'})
end)

local charmOptions={amplitude=true,period=true,damping=true,length=true,phase=true,color=true,
  highlight_color=true,wire_color=true}
local function charmFacets()
  local a,b,c,d,e,f,g={-.38,0},{.38,0},{.86,.34},{.60,.82},{0,1.32},{-.66,.80},{-.85,.33}
  local l,m,n,o,p={-.34,.32},{.32,.25},{.44,.53},{.04,.84},{-.39,.60}
  return polygon({a,b,c,d,e,f,g}),{
    polygon({a,b,m,l}),polygon({b,c,n,m}),polygon({c,d,e,o,n}),polygon({e,f,p,o}),
    polygon({f,g,a,l,p}),polygon({l,m,n,o,p}),
  }
end

H.named('swing_charm',function(parent,o,t)
  return A.build(parent,o,t,560,400,48,64,function(s,ctx,w,h)
    check(s,charmOptions,'swing_charm')
    local amplitude=A.number(s.amplitude,'amplitude',23,0,45)
    local damping=A.number(s.damping,'damping',.18,0,12)
    local phase=math.rad(A.number(s.phase,'phase',-47,-360,360))
    local time=elapsed(s,ctx)
    local wave=math.sin(tau*time/period(s,2.35)+phase)
    local rotation=amplitude*math.exp(-time*damping)*wave
    local unit=math.min(h,w*.79)
    local scale=unit*.198
    local length=A.number(s.length,'length',.48,.18,.61)*unit
    local gem=A.color(s.color,'#e3379e')
    local shine=A.color(s.highlight_color,'#ffb8e6')
    local wire=A.color(s.wire_color,'#d8c4e7')
    local lit=math.sin(math.rad(rotation+13))
    local out={
      mount={x=w*.5,y=h*.105,scale=scale},
      pivot={x=w*.5,y=h*.105,rotation=rotation},
      clasp={stroke=wire},wire={x=-scale*.025,width=scale*.05,height=length,
        radius=scale*.026,fill=A.shade(wire,.64)},
      wire_edge={x=-scale*.009,width=scale*.015,height=length,fill=wire},
      charm={y=length,scale=scale},
      bail={stroke=wire,fill='#ff211529'},
      housing={fill=A.shade(wire,.43),stroke=mix(wire,pale,.35)},
      gem={fill=A.shade(gem,.55),stroke=mix(gem,shine,.63)},
      rim={stroke=mix(gem,shine,.78),opacity=.65+.25*lit},
      facets={
        {fill=mix(gem,shine,.68+.13*lit)},
        {fill=mix(gem,shine,.44+.20*lit)},
        {fill=A.shade(gem,.55+.22*lit)},
        {fill=mix(gem,shine,.22-.22*lit)},
        {fill=A.shade(gem,.80-.25*lit)},
        linear(-.24,.32,.24,.72,0,mix(gem,shine,.72-.16*lit),45,gem,100,A.shade(gem,.47+.17*lit)),
      },
      gleam={fill=shine,opacity=.15+.78*math.max(0,lit)^2},
    }
    return out
  end,function(n)
    local p={mount=n:group{},facets={}}
    p.mount:rectangle{x=-.36,y=-.15,width=.72,height=.16,radius=.06,fill='#ff33283e'}
    p.clasp=p.mount:ellipse{x=-.086,y=-.08,width=.172,height=.172,fill='#ff1f1729',stroke_width=.043}
    p.pivot=n:group{}
    p.wire=p.pivot:rectangle{}
    p.wire_edge=p.pivot:rectangle{}
    p.charm=p.pivot:group{}
    p.bail=p.charm:ellipse{x=-.105,y=-.153,width=.21,height=.23,stroke_width=.038}
    p.housing=p.charm:rectangle{x=-.26,y=-.032,width=.52,height=.15,radius=.05,stroke_width=.017}
    local shape,facets=charmFacets()
    p.gem=p.charm:path{data=shape,stroke_width=.025,stroke_join='round'}
    for i,facet in ipairs(facets) do p.facets[i]=p.charm:path{data=facet,fill=clear} end
    p.rim=outline(p.charm,polygon({{-.78,.33},{-.35,.025},{.35,.025},{.75,.30}},false),.023)
    p.gleam=p.charm:path{data=polygon({{.35,.17},{.385,.244},{.475,.271},{.391,.303},{.354,.384},
      {.322,.306},{.231,.276},{.316,.244}})}
    return p
  end,function(p,bind)
    A.bind(p,bind,{'mount','clasp','pivot','wire','wire_edge','charm','bail','housing','gem','rim','gleam'})
    bindArray(p.facets,bind,'facets')
  end)
end)

local mirrorOptions={lights=true,seed=true,speed=true,sway=true,period=true,frame_color=true,
  accent_color=true,light_color=true,background_color=true}
local function mirrorSize(w,h)
  return math.min(w*.83,h*2.30),math.min(h*.50,w*.38)
end

local function mirrorShape(w,h)
  return M.path():move_to(-.442*w,-.433*h)
    :quad_to(-.503*w,-.398*h,-.492*w,-.220*h)
    :line_to(-.451*w,.263*h):quad_to(-.438*w,.409*h,-.381*w,.428*h)
    :line_to(.379*w,.510*h):quad_to(.432*w,.516*h,.449*w,.338*h)
    :line_to(.495*w,-.262*h):quad_to(.511*w,-.487*h,.450*w,-.494*h)
    :quad_to(.025*w,-.525*h,-.442*w,-.433*h):close()
end

local function mirrorLightLayer(count,seed,time,bw,bh,primary,secondary,metal,near)
  local rate=near and .283 or .127
  local salt=near and 711 or 137
  local lights={}
  for i=1,count do
    local index=salt+i*11
    local x=((i-1+A.random(seed,index)*.75)/count-time*rate)%1
    local y=A.random(seed,index+2)
    local size=A.random(seed,index+4)
    local sx=bw*(near and .060+.058*size or .022+.032*size)
    local sy=bh*(near and .10+.118*size or .055+.088*size)
    local color=i%4==0 and metal or i%3==0 and primary or secondary
    lights[i]={x=(x-.5)*bw*1.4-sx,y=(y-.55)*bh*.62-sy,scale_x=sx,scale_y=sy,
      gradient=gradient('radial',0,alpha(color,near and .81 or .56),24,alpha(color,near and .49 or .32),
        64,alpha(color,.15),100,alpha(color,0))}
  end
  return lights
end

H.named('rearview_mirror',function(parent,o,t)
  return A.build(parent,o,t,900,350,80,64,function(s,ctx,w,h)
    check(s,mirrorOptions,'rearview_mirror')
    local lights=A.integer(s.lights,'lights',18,4,32)
    local far=math.ceil(lights*.60)
    local seed=A.integer(s.seed,'seed',19,0,2147483646)
    local speed=A.number(s.speed,'speed',1,-4,4)
    local sway=A.number(s.sway,'sway',4.5,0,12)
    local time=elapsed(s,ctx)
    local frame=A.color(s.frame_color,'#ffd286')
    local accent=A.color(s.accent_color,'#ff48b8')
    local light=A.color(s.light_color,'#78bfff')
    local background=A.color(s.background_color,'#1d1538')
    local bw,bh=mirrorSize(w,h)
    local reflection=time*speed
    return {
      mirror={x=w*.5,y=h*.52,rotation=sway*math.sin(tau*time/period(s,3.5)+.12)},
      mount={fill=A.shade(background,.46),stroke=A.shade(frame,.47)},
      bloom={stroke=accent,opacity=.27},
      shell={stroke=A.shade(background,.44),fill=A.shade(background,.42)},
      frame=linear(-.43*bw,-.48*bh,.26*bw,.56*bh,0,A.shade(frame,.38),14,frame,30,mix(frame,pale,.72),
        49,A.shade(frame,.38),67,accent,89,mix(accent,frame,.69),100,A.shade(accent,.36)),
      background=linear(.29*bw,.03*bh,.70*bw,.98*bh,0,A.shade(background,.69),35,background,
        53,mix(background,accent,.22),68,A.shade(background,.60),100,A.shade(background,.36)),
      horizon={stroke=mix(light,accent,.33),opacity=.19},
      far_lights=mirrorLightLayer(far,seed,reflection,bw,bh,accent,light,frame,false),
      near_lights=mirrorLightLayer(lights-far,seed,reflection,bw,bh,light,accent,frame,true),
      coating=linear(-bw*.33,-bh*.55,bw*.28,bh*.57,0,alpha(light,.18),39,alpha(light,0),
        62,alpha(light,0),100,alpha(accent,.17)),
      edge={stroke=mix(frame,pale,.74),opacity=.88},
      lower_edge={stroke=accent,opacity=.65},
    }
  end,function(n,w,h,s)
    local bw,bh=mirrorSize(w,h)
    local p={far_lights={},near_lights={}}
    p.mount=n:rectangle{x=w*.5-bh*.070,y=h*.17,width=bh*.14,height=h*.19,
      radius=bh*.027,stroke_width=bh*.013}
    p.mirror=n:group{}
    local outer=mirrorShape(bw,bh)
    local lens=mirrorShape(.963*bw,.864*bh)
    p.bloom=outline(p.mirror,outer,bh*.091)
    p.shell=p.mirror:path{data=outer,y=bh*.026,stroke_width=bh*.055,stroke_join='round'}
    p.frame=p.mirror:path{data=outer,fill=clear}
    p.lens=p.mirror:mask{shape='Path',data=lens}
    p.background=p.lens:rectangle{x=-bw*.56,y=-bh*.55,width=bw*1.12,height=bh*1.1}
    p.horizon=outline(p.lens,polygon({{-.51*bw,.035*bh},{.52*bw,-.09*bh}},false),bh*.013)
    local count=A.integer(s.lights,'lights',18,4,32)
    local far=math.ceil(count*.60)
    for i=1,far do p.far_lights[i]=disc(p.lens,1,1,1) end
    for i=1,count-far do p.near_lights[i]=disc(p.lens,1,1,1) end
    p.coating=p.mirror:path{data=lens,fill=clear}
    local upper=M.path():move_to(-.447*bw,-.389*bh)
      :quad_to(-.12*bw,-.488*bh,.237*bw,-.469*bh)
    local lower=M.path():move_to(.081*bw,.458*bh)
      :line_to(.372*bw,.491*bh):quad_to(.418*bw,.490*bh,.436*bw,.334*bh)
    p.edge=outline(p.mirror,upper,bh*.012)
    p.lower_edge=outline(p.mirror,lower,bh*.013)
    return p
  end,function(p,bind)
    A.bind(p,bind,{'mount','mirror','bloom','shell','frame','background','horizon','coating','edge','lower_edge'})
    bindArray(p.far_lights,bind,'far_lights')
    bindArray(p.near_lights,bind,'near_lights')
  end,{'lights'})
end)

local dashOptions={segments=true,rate=true,tilt=true,color=true,second_color=true,housing_color=true}
local function bankSize(w,h)
  return math.min(w*.88,h*2.62),math.min(h*.43,w*.34)
end

local function bankPath(w,h,points,closed)
  local result={}
  for i,p in ipairs(points) do
    result[i]={(p[1]-.5+(p[2]-.5)*.15)*w,(p[2]-.5)*h}
  end
  return polygon(result,closed)
end

local function bankPlate(w,h,l,t,r,b,c)
  return bankPath(w,h,{{l+c,t},{r-c,t},{r,t+.07},{r,b-.07},
    {r-c,b},{l+c,b},{l,b-.07},{l,t+.07}})
end

local dashMarks={
  {{-.22,.09},{0,-.09},{.22,.09}},
  {{-.24,0},{.24,0}},
  {{-.17,-.08},{.17,-.08},{.17,.08},{-.17,.08},{-.17,-.08}},
  {{-.21,.075},{-.02,-.075},{.22,.075}},
  {{-.19,0},{0,-.102},{.19,0},{0,.102},{-.19,0}},
  {{-.23,-.095},{-.10,.09},{.05,-.095},{.19,.09}},
}

H.named('dash_indicators',function(parent,o,t)
  return A.build(parent,o,t,850,300,96,64,function(s,ctx,w,h)
    check(s,dashOptions,'dash_indicators')
    local segments=A.integer(s.segments,'segments',7,3,12)
    local rate=A.number(s.rate,'rate',4.25,0,36)
    local tilt=A.number(s.tilt,'tilt',-10,-18,18)
    local primary=A.color(s.color,'#f657c0')
    local secondary=A.color(s.second_color,'#ffab68')
    local housing=A.color(s.housing_color,'#35253f')
    local bw,bh=bankSize(w,h)
    local step=(elapsed(s,ctx)*rate)%(segments+1.4)
    local out={
      bank={x=w*.5,y=h*.51,rotation=tilt},segments={},
      shell={fill=A.shade(housing,.38),stroke=A.shade(housing,.59)},
      panel=linear(-bw*.17,-bh*.46,bw*.22,bh*.48,0,A.shade(housing,1.72),34,housing,
        64,A.shade(housing,.52),100,A.shade(housing,.81)),
      edge={stroke=mix(A.shade(housing,1.58),secondary,.34),opacity=.84},
      trim={stroke=mix(housing,primary,.58),opacity=.57},
    }
    for i=1,segments do
      local age=step-(i-1)
      local pulse=A.smooth(1-math.abs(age)/(age<0 and .45 or 1.30))
      local color=i%3==1 and secondary or primary
      local bright=mix(color,pale,.53)
      local x=((i-.5)/segments*.84-.42)*bw
      local base=A.shade(housing,.48)
      out.segments[i]={
        seat={fill=base,stroke=A.shade(housing,.93)},
        key=linear(x,-bh*.32,x,bh*.26,0,mix(A.shade(housing,1.58),color,pulse*.47),
          41,mix(A.shade(housing,.73),color,pulse*.28),100,mix(base,color,pulse*.13)),
        spill={stroke=color,opacity=.12+.52*pulse},
        lamp={stroke=mix(A.shade(color,.49),bright,pulse),opacity=.30+.70*pulse},
        mark={stroke=bright,opacity=.30+.68*pulse},
      }
    end
    return out
  end,function(n,w,h,s)
    local bw,bh=bankSize(w,h)
    local p={bank=n:group{},segments={}}
    p.shell=p.bank:path{data=bankPlate(bw,bh,.012,.062,.988,.950,.025),
      y=bh*.048,stroke_width=bh*.037,stroke_join='round'}
    p.panel=p.bank:path{data=bankPlate(bw,bh,.014,.055,.985,.924,.025),fill=clear}
    p.edge=outline(p.bank,bankPath(bw,bh,{{.018,.145},{.044,.058},{.956,.058},{.980,.130}},false),bh*.018)
    p.trim=outline(p.bank,bankPath(bw,bh,{{.025,.860},{.045,.924},{.963,.924}},false),bh*.016)
    local count=A.integer(s.segments,'segments',7,3,12)
    local pitch=.855/count
    for i=1,count do
      local center=.5+(i-(count+1)*.5)*pitch
      local half=pitch*.462
      local r={}
      p.segments[i]=r
      r.seat=p.bank:path{data=bankPlate(bw,bh,center-half,.150,center+half,.785,pitch*.11),
        stroke_width=bh*.016,stroke_join='round'}
      r.key=p.bank:path{data=bankPlate(bw,bh,center-half*.88,.180,center+half*.88,.720,pitch*.09),fill=clear}
      local lamp=bankPath(bw,bh,{{center-half*.55,.271},{center+half*.55,.271}},false)
      r.spill=outline(p.bank,lamp,bh*.10)
      r.lamp=outline(p.bank,lamp,bh*.039)
      local points={}
      for j,point in ipairs(dashMarks[(i-1)%#dashMarks+1]) do
        points[j]={center+pitch*point[1],.516+point[2]}
      end
      r.mark=outline(p.bank,bankPath(bw,bh,points,false),bh*.022)
    end
    return p
  end,function(p,bind)
    A.bind(p,bind,{'bank','shell','panel','edge','trim'})
    for i,segment in ipairs(p.segments) do
      A.bind(segment,bind,{'seat','key','spill','lamp','mark'},function(v) return v.segments[i] end)
    end
  end,{'segments'})
end)

local insigniaOptions={text=true,font_family=true,font_size=true,font_weight=true,color=true,accent_color=true,
  highlight_color=true,depth=true,bevel=true,angle=true,period=true}
local depthLayers=12
H.named('chrome_insignia',function(parent,o,t)
  local cachedText,cachedShape
  return A.build(parent,o,t,860,315,64,48,function(s,ctx,w,h)
    check(s,insigniaOptions,'chrome_insignia')
    local text=A.string(s.text,'text','OVERTAKE')
    assert(#text<=1024 and text:find('%S') and not text:find('[%z\r\n]') and
      not text:find('\u{2028}',1,true) and not text:find('\u{2029}',1,true),
      'chrome_insignia text must be one nonempty line of at most 1024 bytes')
    local depth=A.number(s.depth,'depth',.135,0,.22)
    local bevel=A.number(s.bevel,'bevel',.052,0,.10)
    local angle=math.rad(A.number(s.angle,'angle',-19,-60,60))
    local phase=(elapsed(s,ctx)/period(s,2.9)+.17)%1
    local color=A.color(s.color,'#a9b0cb')
    local accent=A.color(s.accent_color,'#e26cae')
    local highlight=A.color(s.highlight_color,'#fff4e7')
    -- Fonts are fixed by the toolkit; only the string can invalidate this shape.
    if text~=cachedText then
      local shape=M.text.shapes(text,{font_family=s.font_family or t.font_family,
        font_weight=s.font_weight or 900,font_size=s.font_size or 128})
      local b=shape.ink_bounds
      assert(#shape.glyphs<=160 and b.width>0 and b.height>0,
        'chrome_insignia text needs visible glyphs and at most 160 graphemes')
      cachedText,cachedShape=text,shape
    end
    local b=cachedShape.ink_bounds
    local scale=math.min(w*.84/(b.width+b.height*(depth*.74+bevel*1.3)),
      h*.68/(b.height*(1+depth+bevel*1.3)),s.font_size and 1 or math.huge)
    local cx,cy=b.x+b.width/2,b.y+b.height/2
    local ix,iy=b.height*scale*depth*.74,b.height*scale*depth
    local x,y=w*.5-cx*scale-ix*.5,h*.48-cy*scale-iy*.5
    local shade=mix(A.shade(color,.24),A.shade(accent,.49),.44)
    local metal=mix(color,highlight,.70)
    local plum=mix(A.shade(color,.54),accent,.45)
    local out={side={}}
    for i=1,depthLayers do
      local offset=(depthLayers+1-i)/depthLayers
      local fill=mix(shade,plum,(1-offset)^2*.66)
      out.side[i]={data=cachedShape.path,x=x+ix*offset,y=y+iy*offset,scale=scale,
        stroke=fill,stroke_width=b.height*depth*.15,fill=fill,opacity=depth>0 and 1 or 0}
    end
    local bevelShift=b.height*scale*bevel*.13
    out.bevel={data=cachedShape.path,x=x-bevelShift,y=y-bevelShift,scale=scale,
      stroke=metal,stroke_width=b.height*bevel,fill=metal,opacity=bevel>0 and 1 or 0}
    out.face=linear(b.x+b.width*.22,b.y,b.x+b.width*.30,b.y+b.height,
      0,metal,20,mix(color,highlight,.50),43,A.shade(color,.58),50,shade,54,A.shade(color,.29),
      66,plum,78,mix(color,highlight,.83),84,mix(metal,accent,.25),100,A.shade(color,.41))
    out.face.data,out.face.x,out.face.y,out.face.scale=cachedShape.path,x,y,scale
    local nx,ny=math.cos(angle),math.sin(angle)
    local extent=(nx*b.width+math.abs(ny)*b.height)*.5
    local spread=extent*.56
    local position=(2*phase-1)*(extent+spread*.5)
    out.reflection=linear(cx+nx*(position-spread*.5),cy+ny*(position-spread*.5),
      cx+nx*(position+spread*.5),cy+ny*(position+spread*.5),
      0,alpha(highlight,0),27,alpha(accent,.20),44,alpha(highlight,.39),54,alpha(highlight,.83),
      62,alpha(highlight,.31),100,alpha(highlight,0))
    out.reflection.data,out.reflection.x,out.reflection.y,out.reflection.scale=cachedShape.path,x,y,scale
    return out
  end,function(n)
    local p={side={}}
    for i=1,depthLayers do p.side[i]=n:path{stroke_join='round'} end
    p.bevel=n:path{stroke_join='round'}
    p.face=n:path{fill=clear}
    p.reflection=n:path{fill=clear}
    return p
  end,function(p,bind)
    bindArray(p.side,bind,'side')
    A.bind(p,bind,{'bevel','face','reflection'})
  end)
end)

end
