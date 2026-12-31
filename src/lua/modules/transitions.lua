
return function(M)
  local T={}
  local simple={fade_in=true,crossfade=true,fade_through_black=true,
    slide_in=true,push=true,wipe=true,split_reveal=true,zoom_through=true,
    blur_dissolve=true,cut_on_flash=true,slide_away=true,
    diagonal_wipe=true,iris_reveal=true,radial_wipe=true,squeeze=true,
    blinds=true,luna_wipe=true,corner_push=true,
    blur_crossfade=true,film_burn=true,
    fade=true,disc=true,stripes=true,zoom=true,honeycomb=true,
    vortex=true,pixel=true,diamond=true,golden=true,melt=true,
    ink=true,ripple=true,aperture=true,voronoi=true,contour=true,dots=true,
    noise=true,luma=true,wind=true,grid_flip=true,page_curl=true,glitch=true,
    shatter=true,sand=true,ribbons=true,weave=true,
    zipper=true,brush=true,cube=true,
    tear=true,curtain=true,frost=true,waterline=true,crt=true,shuffle=true,film_strip=true,jigsaw=true,
    pinwheel=true,accordion=true,raindrop=true,smoke=true,cross_zoom=true,scanline=true,hex_flip=true,roller=true,
    burn_away=true,lightning=true,radar=true,shred=true,chevron=true,liquid=true,halftone=true,petals=true,shutter_dive=true,frame_pullback=true,whip_pan=true,lens_focus=true,chrome_sweep=true,prism_panels=true,satin_curtain=true,
    mirror_shards=true,triangle_tunnel=true,blink_cut=true,
    ribbon_thread=true,slash_split=true,paper_bloom=true,fluted_wipe=true,panel_cascade=true,
    cross_push=true,step_wipe=true,tail_light_wipe=true,tunnel_rush=true,magenta_flame=true}
  local names={"fade_in","crossfade","fade_through_black","slide_in",
    "push","wipe","split_reveal","zoom_through","blur_dissolve",
    "cut_on_flash","slide_away","diagonal_wipe",
    "iris_reveal","radial_wipe","squeeze","blinds","luna_wipe",
    "corner_push","blur_crossfade","film_burn",
    "fade","disc","stripes","zoom","honeycomb","vortex","pixel",
    "diamond","golden","melt",
    "ink","ripple","aperture","voronoi","contour","dots",
    "noise","luma","wind","grid_flip","page_curl","glitch",
    "shatter","sand","ribbons","weave",
    "zipper","brush","cube",
    "tear","curtain","frost","waterline","crt","shuffle","film_strip","jigsaw",
    "pinwheel","accordion","raindrop","smoke","cross_zoom","scanline","hex_flip","roller",
    "burn_away","lightning","radar","shred","chevron","liquid","halftone","petals","shutter_dive","frame_pullback","whip_pan","lens_focus","chrome_sweep","prism_panels","satin_curtain",
    "mirror_shards","triangle_tunnel","blink_cut","ribbon_thread","slash_split",
    "paper_bloom","fluted_wipe","panel_cascade","cross_push","step_wipe",
    "tail_light_wipe","tunnel_rush","magenta_flame"}
  local reveal={fade=true,disc=true,stripes=true,zoom=true,honeycomb=true,
    vortex=true,pixel=true,diamond=true,golden=true,melt=true}
  local paired={ink=true,ripple=true,aperture=true,voronoi=true,contour=true,dots=true,
    noise=true,luma=true,wind=true,grid_flip=true,page_curl=true,glitch=true,
    shatter=true,sand=true,ribbons=true,weave=true,
    zipper=true,brush=true,cube=true,
    tear=true,curtain=true,frost=true,waterline=true,crt=true,shuffle=true,film_strip=true,jigsaw=true,
    pinwheel=true,accordion=true,raindrop=true,smoke=true,cross_zoom=true,scanline=true,hex_flip=true,roller=true,
    burn_away=true,lightning=true,radar=true,shred=true,chevron=true,liquid=true,halftone=true,petals=true,shutter_dive=true,frame_pullback=true,whip_pan=true,lens_focus=true,chrome_sweep=true,prism_panels=true,satin_curtain=true,
    mirror_shards=true,triangle_tunnel=true,blink_cut=true,
    ribbon_thread=true,slash_split=true,paper_bloom=true,fluted_wipe=true,panel_cascade=true,
    cross_push=true,step_wipe=true,tail_light_wipe=true,tunnel_rush=true,magenta_flame=true}
  local durations={shutter_dive=.8,frame_pullback=.8,whip_pan=.8,lens_focus=.8,
    chrome_sweep=.8,prism_panels=.8,satin_curtain=.8,mirror_shards=.8,
    triangle_tunnel=.8,blink_cut=.55,ribbon_thread=.8,slash_split=.8,
    paper_bloom=.8,fluted_wipe=.8,panel_cascade=.9,cross_push=.8,step_wipe=.9,
    tail_light_wipe=.85,tunnel_rush=1.0,magenta_flame=1.0}
  local centeredCuts={blink_cut=true,slash_split=true,fluted_wipe=true,cross_push=true,step_wipe=true,
    tail_light_wipe=true,tunnel_rush=true,magenta_flame=true}
  local materialColors={satin_curtain="#e73578",paper_bloom="#ffe7cb",
    tail_light_wipe="#ff559e",tunnel_rush="#ff72d0",magenta_flame="#f52b85"}
  local function clamp(x) return math.max(0,math.min(1,x)) end
  function T._ease(p,easing)
    p=clamp(p)
    if easing==nil then return p*p*(3-2*p) end
    local curve=type(easing)=="function" and easing or M.animation.easing[easing]
    assert(type(curve)=="function","unknown transition easing")
    local value=curve(p)
    assert(type(value)=="number" and value==value and
      value>-math.huge and value<math.huge,
      "transition easing must be finite")
    return clamp(value)
  end
  function T._edit_progress(elapsed,duration,entry)
    local kind=entry.transition_style
    if centeredCuts[kind] then
      -- These kernels coordinate the exchange at their midpoint. Ease each
      -- phase separately so the midpoint follows the authored cut.
      local cut=entry.cut_at
      if elapsed<=0 then return 0 end
      if elapsed>=duration then return 1 end
      if elapsed==cut then return .5 end
      if elapsed<cut then return .5*T._ease(elapsed/cut,entry.easing) end
      return .5+.5*T._ease((elapsed-cut)/(duration-cut),entry.easing)
    end
    return T._ease(elapsed/duration,entry.easing)
  end
  local function directionVector(direction,w,h)
    if direction=="left" then return -w,0 end
    if direction=="right" or direction==nil then return w,0 end
    if direction=="up" then return 0,-h end
    if direction=="down" then return 0,h end
    error("transition direction must be left, right, up, or down")
  end
  local function cornerSigns(corner)
    if corner=="top_left" or corner==nil then return -1,-1 end
    if corner=="top_right" then return 1,-1 end
    if corner=="bottom_left" then return -1,1 end
    if corner=="bottom_right" then return 1,1 end
    error("transition corner must be top_left, top_right, bottom_left, or bottom_right")
  end
  local function overlay(stage,o)
    local kind=o.transition_style
    if kind~="fade_through_black" and kind~="cut_on_flash" then return end
    local w,h=stage._edit_width or o.width or 1920,
      stage._edit_height or o.height or 1080
    local fill=o.color or (kind=="cut_on_flash" and "#ffffff" or "#000000")
    local cover=stage:rectangle{x=0,y=0,width=w,height=h,fill=fill}
    stage:on_frame(function(ctx)
      local p=clamp(ctx.time/o.duration)
      local peak=o.cut_at/o.duration
      local amount
      if kind=="cut_on_flash" then
        amount=clamp(1-math.abs(p-peak)/.12)
      else
        local close=p<=peak and p/peak or (1-p)/(1-peak)
        amount=T._ease(close,o.easing)
      end
      cover:set{opacity=amount}
    end)
  end
  function T._apply_simple(kind,from,to,p,w,h,direction,options)
    options=options or {}
    if paired[kind] then
      if p<=0 then to.stage:set{opacity=0}
      elseif p>=1 then from.stage:set{opacity=0}
      else
        -- Capture each complete scene once. The composition pass samples both
        -- textures, including the outgoing luminance and warped coordinates.
        from.stage:set{effects={{type="color"}}}
        to.stage:set{blend_mode="scene-transition",effects={{
          type="scene-transition-pair",style=kind,progress=p,
          direction=direction or "right",corner=options.corner or "bottom_right",
          ["edge-smoothness"]=options.edge_smoothness or .3,
          ["center-x"]=options.center_x or .5,["center-y"]=options.center_y or .5,
          ["cell-size"]=options.cell_size or .12,angle=options.angle or 0,
          seed=options.seed or 1,frequency=options.frequency or 8,
          intensity=options.intensity or 1,reverse=options.reverse or false,
          columns=options.columns or 8,rows=options.rows or 6,
          ["blade-count"]=options.blade_count or 6,["curl-radius"]=options.curl_radius or .12,
          stagger=options.stagger or .35,perspective=options.perspective or .6,
          roughness=options.roughness or .5,glow=options.glow or 1,
          ["border-width"]=options.border_width or .06,["tab-size"]=options.tab_size or .18,
          color=materialColors[kind] and options.color or nil,
        }}}
      end
    elseif reveal[kind] or (kind=="wipe" and options.edge_smoothness~=nil) then
      -- Isolate the scene stack from setup backgrounds and overlays. Add
      -- complementary premultiplied scene samples, so even transparent
      -- scenes interpolate continuously without darkening or double-fading.
      if p<=0 then to.stage:set{opacity=0}
      elseif p>=1 then from.stage:set{opacity=0}
      else
        local effect={type="scene-transition",style=kind,
          progress=p,direction=direction or "right",
          ["edge-smoothness"]=options.edge_smoothness or .3,
          ["center-x"]=options.center_x or .5,["center-y"]=options.center_y or .5,
          ["stripe-count"]=options.stripe_count or 10,
          angle=options.angle or 0,["cell-size"]=options.cell_size or .08}
        from.stage:set{effects={effect}}
        local incoming={}
        for key,value in pairs(effect) do incoming[key]=value end
        incoming.invert=true
        to.stage:set{blend_mode="add",effects={incoming}}
      end
    elseif kind=="fade_in" then
      to.stage:set{opacity=p}
    elseif kind=="crossfade" then
      from.stage:set{opacity=1-p};to.stage:set{opacity=p}
    elseif kind=="slide_in" or kind=="push" then
      local dx,dy=directionVector(direction,w,h)
      to.stage:set{x=dx*(1-p),y=dy*(1-p)}
      if kind=="push" then from.stage:set{x=-dx*p,y=-dy*p} end
    elseif kind=="slide_away" then
      local dx,dy=directionVector(direction,w,h)
      from.stage:set{x=dx*p,y=dy*p}
      if dx~=0 then
        local x=dx>0 and 0 or w*(1-p)
        to.viewport:set{x=x,width=w*p}
        to.stage:set{x=-x}
      else
        local y=dy>0 and 0 or h*(1-p)
        to.viewport:set{y=y,height=h*p}
        to.stage:set{y=-y}
      end
    elseif kind=="wipe" then
      local dx,dy=directionVector(direction,w,h)
      if dx~=0 then
        local x=dx<0 and w*(1-p) or 0
        to.viewport:set{x=x,width=w*p}
        to.stage:set{x=-x}
      else
        local y=dy<0 and h*(1-p) or 0
        to.viewport:set{y=y,height=h*p}
        to.stage:set{y=-y}
      end
    elseif kind=="split_reveal" then
      local x=w*(1-p)/2
      to.viewport:set{x=x,width=w*p}
      to.stage:set{x=-x}
    elseif kind=="diagonal_wipe" then
      if p<=0 then to.stage:set{opacity=0}
      elseif p<1 then
        to.stage:set{effects={{type="clip-diagonal",progress=p,
          corner=options.corner or "top_left"}}}
      end
    elseif kind=="iris_reveal" then
      if p<=0 then to.stage:set{opacity=0}
      elseif p<1 then
        to.stage:set{effects={{type="clip-iris",progress=p}}}
      end
    elseif kind=="radial_wipe" then
      if p<=0 then to.stage:set{opacity=0}
      elseif p<1 then
        to.stage:set{effects={{type="clip-radial",progress=p}}}
      end
    elseif kind=="squeeze" then
      to.stage:set{scale_x=math.max(.001,p),
        scale_y=1+.12*(1-p),anchor_x=w/2,anchor_y=h/2,
        opacity=p<=0 and 0 or 1}
    elseif kind=="blinds" then
      if p<=0 then to.stage:set{opacity=0}
      elseif p<1 then
        to.stage:set{effects={{type="clip-blinds",progress=p,
          count=options.blind_count or 8,
          axis=options.axis or "vertical"}}}
      end
    elseif kind=="luna_wipe" then
      if p<=0 then to.stage:set{opacity=0}
      elseif p<1 then
        to.stage:set{effects={{type="clip-gradient",progress=p,
          softness=options.softness or .18,
          direction=direction or "right"}}}
      end
    elseif kind=="corner_push" then
      local sx,sy=cornerSigns(options.corner)
      to.stage:set{x=sx*w*(1-p),y=sy*h*(1-p)}
      from.stage:set{x=-sx*w*.03*p,y=-sy*h*.03*p,
        scale=1+.08*p,anchor_x=w/2,anchor_y=h/2}
    elseif kind=="zoom_through" then
      from.stage:set{scale=1+1.4*p,anchor_x=w/2,anchor_y=h/2,
        opacity=1-p}
      to.stage:set{scale=.7+.3*p,anchor_x=w/2,anchor_y=h/2,
        opacity=p}
    elseif kind=="blur_dissolve" then
      from.stage:set{opacity=1-p,effects={M.fx.blur{radius=24*p}}}
      to.stage:set{opacity=p,effects={M.fx.blur{radius=24*(1-p)}}}
    elseif kind=="blur_crossfade" then
      local radius=options.blur_radius or 14
      from.stage:set{opacity=1-p,effects={M.fx.blur{radius=radius*p}}}
      to.stage:set{opacity=p,effects={M.fx.blur{radius=radius*(1-p)}}}
    elseif kind=="film_burn" then
      if p>=1-1e-9 then from.stage:set{opacity=0}
      elseif p<=1e-9 then from.stage:set{z_index=1}
      else
        local origin=direction=="left" and "right" or
          direction=="up" and "bottom" or
          direction=="down" and "top" or "left"
        from.stage:set{z_index=1,effects={M.fx.film_burn{
          progress=p,time=p*options.duration,seed=options.seed or 1,
          width=options.burn_width or 34,distortion=options.distortion or 24,
          color=options.color or "#ff943e",
          core_color=options.core_color or "#fff3bc",
          origin=origin,canvas=true}}}
      end
    end
  end
  function T.make(kind,options)
    assert(simple[kind],"unknown transition: "..tostring(kind))
    options=options or {}
    assert(type(options)=="table","transition options must be a table")
    local duration=options.duration or durations[kind] or .5
    local cut=options.cut_at or duration/2
    assert(type(duration)=="number" and duration>0 and duration<math.huge,
      "transition duration must be positive and finite")
    assert(type(cut)=="number" and cut>0 and cut<duration,
      "transition cut_at must be inside duration")
    if options.direction then directionVector(options.direction,1,1) end
    if options.corner then cornerSigns(options.corner) end
    for _,key in ipairs{"edge_smoothness","center_x","center_y"} do
      local value=options[key]
      assert(value==nil or (type(value)=="number" and value>=0 and value<=1),
        "transition "..key.." must be between 0 and 1")
    end
    if options.stripe_count~=nil then
      local value=options.stripe_count
      assert(type(value)=="number" and value%1==0 and value>=1 and value<=64,
        "transition stripe_count must be an integer from 1 to 64")
    end
    if options.angle~=nil then
      local value=options.angle
      assert(type(value)=="number" and value==value and math.abs(value)<math.huge,
        "transition angle must be finite")
    end
    if options.cell_size~=nil then
      local value=options.cell_size
      assert(type(value)=="number" and value>0 and value<=1,
        "transition cell_size must be greater than 0 and at most 1")
    end
    for key,range in pairs {frequency={1,80},intensity={0,2},curl_radius={.01,.5},
        columns={1,64},rows={1,64},blade_count={3,12},
        stagger={0,.8},perspective={0,1},roughness={0,1},glow={0,2},
        border_width={0,.2},tab_size={0,.3}} do
      local value=options[key]
      assert(value==nil or (type(value)=="number" and value>=range[1] and value<=range[2]),
        "transition "..key.." is outside its supported range")
      if value~=nil and (key=="columns" or key=="rows" or key=="blade_count") then
        assert(value%1==0,"transition "..key.." must be an integer")
      end
    end
    if kind=="mirror_shards" and options.columns~=nil then
      assert(options.columns>=3 and options.columns<=24,"mirror_shards needs 3 to 24 columns")
    end
    assert(options.reverse==nil or type(options.reverse)=="boolean","transition reverse must be boolean")
    if paired[kind] then
      assert(options.cell_size==nil or options.cell_size>=.01,"transition cell_size must be at least .01")
      assert(options.seed==nil or (type(options.seed)=="number" and options.seed>=0 and options.seed<=65535),
        "transition seed must be between 0 and 65535")
    end
    if options.blind_count then
      assert(type(options.blind_count)=="number" and
        options.blind_count%1==0 and options.blind_count>=2 and
        options.blind_count<=32,"blind_count must be an integer from 2 to 32")
    end
    if options.axis then
      assert(options.axis=="vertical" or options.axis=="horizontal",
        "transition axis must be vertical or horizontal")
    end
    if options.softness then
      assert(type(options.softness)=="number" and
        options.softness>0 and options.softness<=1,
        "transition softness must be between 0 and 1")
    end
    if options.blur_radius then
      assert(type(options.blur_radius)=="number" and
        options.blur_radius>=0 and options.blur_radius<=64,
        "transition blur_radius must be between 0 and 64")
    end
    if options.burn_width then
      assert(type(options.burn_width)=="number" and
        options.burn_width>=2 and options.burn_width<=200,
        "burn_width must be between 2 and 200")
    end
    if options.distortion then
      assert(type(options.distortion)=="number" and
        options.distortion>=0 and options.distortion<=150,
        "distortion must be between 0 and 150")
    end
    if options.seed then
      assert(type(options.seed)=="number" and options.seed%1==0 and
        math.abs(options.seed)<math.huge,"seed must be a finite integer")
    end
    if options.core_color then
      assert(type(options.core_color)=="string","core_color must be a string")
    end
    if options.easing then T._ease(.5,options.easing) end
    local color=options.color
    if materialColors[kind] then
      if color==nil then color=materialColors[kind] end
      assert(type(color)=="string",kind.." color must be a color string")
      color=M.text._math_color(color)
    end
    local entry={kind="stinger",name=options.name or kind:gsub("_"," "),
      duration=duration,cut_at=cut,direction=options.direction or
        ((kind=="waterline" or kind=="film_strip" or kind=="roller") and "up" or nil) or
        ((kind=="scanline" or kind=="shred" or kind=="satin_curtain" or kind=="panel_cascade") and "down" or nil) or
        ((kind=="cross_push" or kind=="step_wipe") and "right" or nil),
      corner=options.corner,blind_count=options.blind_count,
      axis=options.axis,softness=options.softness,
      blur_radius=options.blur_radius,easing=options.easing,
      color=color,core_color=options.core_color,
      burn_width=options.burn_width,distortion=options.distortion,
      seed=options.seed,transition_style=kind,
      isolated_transition=paired[kind] or reveal[kind] or (kind=="wipe" and options.edge_smoothness~=nil),
      edge_smoothness=options.edge_smoothness,
      center_x=options.center_x,center_y=options.center_y,
      stripe_count=options.stripe_count,
      angle=options.angle and options.angle%360,cell_size=options.cell_size,
      frequency=options.frequency,intensity=options.intensity,reverse=options.reverse,
      columns=options.columns,rows=options.rows,blade_count=options.blade_count,
      curl_radius=options.curl_radius,stagger=options.stagger,
      perspective=options.perspective,roughness=options.roughness,glow=options.glow,
      border_width=options.border_width,tab_size=options.tab_size}
    entry.build=function(stage) overlay(stage,entry) end
    return entry
  end
  for _,kind in ipairs(names) do
    T[kind]=function(options) return T.make(kind,options) end
  end
  T.names=names
  M.transitions=T
end
