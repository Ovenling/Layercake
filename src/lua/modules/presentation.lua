
return function(M,Node,R,hooks,base)
local E={}
local contentFadeDuration=.16
local media=setmetatable({}, {__mode='k'})
local annotations=setmetatable({}, {__mode='k'})
function E.annotation(node) return annotations[node] end
local Annotation={}
Annotation.__index=function(self,key) return Annotation[key] or Node[key] end
-- The outline stays outside this group. All authored child builders inherit
-- the reveal gate without replacing their own opacity bindings or animations.
function Annotation:_add_child(kind,attributes,attach,initialize)
  local state=annotations[self]
  if not state.content then
    local child
    attach(self,'Group',{width=self.props.width,height=self.props.height,
      opacity=R.with_context(hooks.context(self),function()
        return M.state.derived(function() return R.resolve(hooks.authored(self,'annotation-content-visible')) end)
      end)},function(content)
        child=attach(content,kind,attributes,initialize)
        state.content=content
      end)
    return child
  end
  return attach(state.content,kind,attributes,initialize)
end
local function finite(v,key,minimum,maximum)
  assert(type(v)=='number' and v==v and math.abs(v)<math.huge,key..' must be a finite number')
  assert((not minimum or v>=minimum) and (not maximum or v<=maximum),key..' is out of range')
  return v
end
local function choice(v,list,key)
  for _,item in ipairs(list) do if v==item then return end end
  error('invalid '..key)
end
local function dense(v,key)
  assert(type(v)=='table' and #v>0,key..' must be a non-empty array')
  local count=0;for index in pairs(v) do
    assert(type(index)=='number' and index%1==0 and index>=1 and index<=#v,key..' must be a dense array')
    count=count+1
  end
  assert(count==#v,key..' must be a dense array')
end
local layoutOptions={x='number',y='number',width={.001},height={.001},padding={0},gap={0},gap_x={0},gap_y={0},
  columns='integer',direction={'row','column'},align={'start','center','end','stretch'},
  align_x={'start','center','end','stretch'},align_y={'start','center','end','stretch'},
  justify={'start','center','end','space_between','space_around','space_evenly'},order='order'}
local function plus(a,b) local out=R.copy(a);for k,v in pairs(b) do out[k]=v end;return out end
E.specs={
  layout={grid=layoutOptions,reorder=layoutOptions,reflow=plus(layoutOptions,{kind={'stack','grid','align','distribute'}}),
    expand={width={.001},height={.001},anchor={'top_left','center'}},
    move={x='number',y='number',width={.001},height={.001}}},
  media={pan_zoom={x='number',y='number',scale={.001}},scroll={x={0},y={0}},
    frame={x={0},y={0},width={.001},height={.001},fit={'cover','contain'}},
    parallax={x='number',y='number',depths='depths'},sequence={sources='sources',fps={.001,240},loop='boolean'}},
  annotation={draw={},erase={}},
}
E.names={layout={'grid','reorder','reflow','expand','move'},media={'pan_zoom','scroll','frame','parallax','sequence'},
  annotation={'draw','erase'}}
function E.validate(family,name,p,defer)
  local spec=E.specs[family][name];assert(spec,'unknown '..family..' style: '..tostring(name))
  assert(type(p)=='table','style options must be a table')
  for key,v in pairs(p) do
    local rule=spec[key];assert(rule,'unknown '..name..' style parameter: '..tostring(key))
    if defer and R.is(v) then
      assert(rule=='number' or (type(rule)=='table' and type(rule[1])=='number'),key..' must be a fixed style choice')
    elseif rule=='number' then finite(v,key)
    elseif rule=='integer' then finite(v,key,1,100000);assert(v%1==0,key..' must be an integer')
    elseif rule=='boolean' then assert(type(v)=='boolean',key..' must be boolean')
    elseif rule=='order' or rule=='sources' or rule=='depths' then
      dense(v,key)
      for _,item in ipairs(v) do
        if rule=='depths' then finite(item,key,0,1)
        else assert(type(item)=='string' and item:find('%S'),key..' entries must be non-empty strings') end
      end
    elseif type(rule[1])=='string' then choice(v,rule,key)
    else finite(v,key,rule[1],rule[2]) end
  end
  if name=='frame' then assert(p.width and p.height,'frame requires width and height') end
  if name=='sequence' then assert(p.sources,'sequence requires sources') end
  if name=='reorder' then assert(p.order,'reorder requires a complete child order') end
  if name=='reflow' then assert(p.kind,'reflow requires a layout kind') end
  if name=='expand' then assert(p.width or p.height,'expand requires width or height') end
  if name=='move' then assert(next(p),'move requires a target rectangle property') end
end
local function authored(node,key,fallback) return base(node,key,fallback) end
local function rect(node)
  return {x=authored(node,'x',0),y=authored(node,'y',0),width=authored(node,'width',0),height=authored(node,'height',0)}
end
local function numericRect(node)
  local result=rect(node)
  R.with_context(hooks.context(node),function()
    finite(R.resolve(result.width),'layout requires a positive node width',.001)
    finite(R.resolve(result.height),'layout requires a positive node height',.001)
    finite(R.resolve(result.x),'node x');finite(R.resolve(result.y),'node y')
  end)
  return result
end
local function record(track,channel,initial,target,mode)
  local result={};for key,value in pairs(track) do result[key]=value end
  result.presentation={channel=channel,initial=initial,target=target,mode=mode or 'absolute'}
  return result
end
local function fields(values) local result={};for key in pairs(values) do result[key]=true end;return result end
local function entry(node,track,affected) return {node=node,track=track,fields=affected} end
local function info(src,kind)
  assert(type(src)=='string' and src:find('%S'),'media requires src')
  local result=(kind=='video' and M._video_info or M._image_info)(hooks.asset(src))
  assert(type(result)=='table',result)
  finite(result.width,'source width',.001);finite(result.height,'source height',.001)
  return result
end
local function imageTarget(node)
  if media[node] then return media[node].content,media[node] end
  assert(node.type=='Image','media style requires scene:media or an Image node')
  local src=R.with_context(hooks.context(node),function() return R.resolve(authored(node,'src')) end)
  local size=info(src)
  local w=R.with_context(hooks.context(node),function() return R.resolve(authored(node,'width',size.width)) end)
  local h=R.with_context(hooks.context(node),function() return R.resolve(authored(node,'height',size.height)) end)
  return node,{content=node,width=w,height=h,source_width=w,source_height=h,natural_width=size.width,natural_height=size.height}
end
function E.prepare(node,track)
  track.presentation_clock=node
  local p=track.params
  local ctx=hooks.context(node)
  R.with_context(ctx,function() E.validate(track.family,track.name,R.resolve(p)) end)
  if track.family=='annotation' then
    assert(annotations[node],'annotation motion requires scene:annotation')
    if not annotations[node].animate then return {} end
    return {entry(node,record(track,'ink',{annotation_progress=1,annotation_content_visible=1},function()
      local visible=track.name=='draw' and 1 or 0
      return {annotation_progress=visible,annotation_content_visible=visible}
    end),{annotation_progress=true,annotation_content_visible=true})}
  elseif track.family=='layout' then
    if track.name=='move' or track.name=='expand' then
      local initial=numericRect(node)
      local affected=track.name=='expand' and {width=true,height=true,x=true,y=true} or fields(p)
      return {entry(node,record(track,'rect',initial,function(previous)
        local target=R.copy(previous);local resolved=R.resolve(p)
        for _,key in ipairs{'x','y','width','height'} do if resolved[key]~=nil then target[key]=resolved[key] end end
        if track.name=='expand' and resolved.anchor=='center' then
          target.x=previous.x+(previous.width-target.width)/2
          target.y=previous.y+(previous.height-target.height)/2
        end
        return target
      end),affected)}
    end
    assert(not hooks.automatic_layout(node),'layout motion requires an explicit initial layout, without auto=true')
    assert(#node.children>0,'layout motion requires children')
    local ordered={};local byName={};local sizes={}
    for _,child in ipairs(node.children) do
      assert(not child.type:match('3D$'),'layout motion requires 2D children')
      sizes[child]=numericRect(child)
      local name=child.props['layer-id']
      if name then assert(not byName[name],'layout child names must be unique');byName[name]=child end
    end
    if p.order then
      assert(#p.order==#node.children,'order must include every child exactly once')
      local seen={}
      for _,name in ipairs(p.order) do
        local child=byName[name];assert(child and not seen[child],'order contains an unknown or duplicate child: '..name)
        ordered[#ordered+1]=child;seen[child]=true
      end
    else for _,child in ipairs(node.children) do ordered[#ordered+1]=child end end
    local function boxes()
      local options=R.resolve(p);options.order=nil
      local kind=track.name=='grid' and 'grid' or track.name=='reorder' and 'stack' or options.kind
      options.kind=nil
      if track.name=='reorder' and options.direction==nil then options.direction='row' end
      if kind=='grid' and options.columns==nil then options.columns=2 end
      local items={};for _,child in ipairs(ordered) do
        local r=R.resolve(sizes[child]);items[#items+1]={width=r.width,height=r.height}
      end
      local result=M.layout[kind](items,options)
      return result
    end
    R.with_context(ctx,boxes) -- Validate native layout constraints before installing any track.
    local result={}
    for index,child in ipairs(ordered) do
      result[#result+1]=entry(child,record(track,'rect',sizes[child],function() return boxes()[index] end),
        {x=true,y=true,width=true,height=true})
    end
    return result
  elseif track.name=='parallax' then
    assert(#node.children>0,'parallax requires a group with children')
    if p.depths then assert(#p.depths==#node.children,'depths must match the number of children') end
    local result={}
    for index,child in ipairs(node.children) do
      assert(not child.type:match('3D$'),'parallax requires 2D children')
      local depth=p.depths and p.depths[index] or index/#node.children
      result[#result+1]=entry(child,record(track,'parallax',{x=0,y=0},function()
        local v=R.resolve(p);return {x=(v.x or 0)*depth,y=(v.y or 0)*depth}
      end,'offset'),{x=true,y=true})
    end
    return result
  elseif track.name=='sequence' then
    local content,meta=imageTarget(node)
    assert(content.type=='Image','sequence requires image content')
    local sources={}
    for _,src in ipairs(p.sources) do
      local size=info(src)
      assert(size.width==(meta.natural_width or meta.source_width) and size.height==(meta.natural_height or meta.source_height),
        'sequence sources must have matching dimensions')
      sources[#sources+1]=src
    end
    local nextTrack=record(track,'source',{src=authored(content,'src')},function() end)
    nextTrack.presentation.sources=sources
    return {entry(content,nextTrack,{src=true})}
  else
    local content,meta=imageTarget(node)
    local initial={x=authored(content,'x',0),y=authored(content,'y',0),scale=authored(content,'scale',1)}
    local function target()
      local v=R.resolve(p);local b=R.resolve(initial)
      finite(b.scale,'media scale',.001)
      local out={x=b.x,y=b.y,scale=b.scale}
      if track.name=='pan_zoom' then
        local zoom=v.scale or 1.15
        out.scale=b.scale*zoom
        out.x=meta.width/2+(b.x-meta.width/2)*zoom+(v.x or 0)
        out.y=meta.height/2+(b.y-meta.height/2)*zoom+(v.y or 0)
      elseif track.name=='scroll' then
        local maxX=math.max(0,meta.source_width*b.scale-meta.width)
        local maxY=math.max(0,meta.source_height*b.scale-meta.height)
        local x,y=v.x or 0,v.y
        if y==nil then y=maxY end
        finite(x,'scroll x',0,maxX);finite(y,'scroll y',0,maxY)
        out.x=-x;out.y=-y
      else
        local x,y=v.x or 0,v.y or 0
        assert(x+v.width<=meta.source_width and y+v.height<=meta.source_height,'frame must be inside the source')
        local fit=v.fit or 'contain'
        out.scale=(fit=='cover' and math.max or math.min)(meta.width/v.width,meta.height/v.height)
        out.x=(meta.width-v.width*out.scale)/2-x*out.scale
        out.y=(meta.height-v.height*out.scale)/2-y*out.scale
      end
      return out
    end
    R.with_context(ctx,target)
    return {entry(content,record(track,'camera',initial,target,'camera'),{x=true,y=true,scale=true})}
  end
end
local function interpolate(a,b,q)
  local result={};for key,v in pairs(a) do result[key]=v+(b[key]-v)*q end;return result
end
local function eventTime(track,ctx)
  local clock=track.presentation_clock and hooks.context(track.presentation_clock) or ctx
  local at=R.timing(track.at,clock,0)
  local duration=track.duration and R.timing(track.duration,clock,0) or nil
  assert(at>=0 and (not duration or duration>=0),'presentation timing must be non-negative')
  -- Child groups can own a sequence-local clock. Keep expanded tracks on the
  -- declaring group's clock, while returning a start in this binding's clock.
  return at+ctx.time-clock.time,duration
end
-- Reconstruct transition starts from the timeline, including interrupted events.
-- This never stores the last frame's state, so out-of-order requests are identical.
function E.sample(plan,ctx)
  local channels={}
  for _,track in ipairs(plan.tracks) do if track.presentation then
    local channel=track.presentation.channel
    channels[channel]=channels[channel] or {};table.insert(channels[channel],track)
  end end
  local result={}
  for channel,list in pairs(channels) do
    table.sort(list,function(a,b)
      local x,y=eventTime(a,ctx),eventTime(b,ctx)
      return x<y or (x==y and a.order<b.order)
    end)
    local first=list[1];local initial=R.resolve(first.presentation.initial)
    if channel=='ink' and first.name=='draw' then
      initial.annotation_progress=0;initial.annotation_content_visible=0
    end
    local value=initial;local active
    local function sample(time)
      if not active then return value end
      local q=active.span==0 and 1 or math.max(0,math.min(1,(time-active.at)/active.span))
      local eased=(q==0 or q==1) and q or active.track.curve(q)
      finite(eased,'animation easing result')
      local sampled=interpolate(active.from,active.to,eased)
      if channel=='ink' then
        -- Fade only after completion time; easing overshoot cannot reveal early.
        -- Erase hides contents immediately. An already complete block retains
        -- its reveal clock, even if another draw starts during the fade.
        sampled.annotation_content_visible=active.track.name=='erase' and 0 or
          (active.reveal_at and math.max(0,math.min(1,(time-active.reveal_at)/contentFadeDuration)) or 1)
      end
      return sampled
    end
    for _,track in ipairs(list) do
      local at,span=eventTime(track,ctx)
      if at>ctx.time then break end
      E.validate(track.family,track.name,R.resolve(track.params))
      value=sample(at)
      if channel=='source' then break -- Source frames use their own cadence below.
      else
        local nextActive={at=at,span=span,track=track,from=value,to=track.presentation.target(value)}
        if channel=='ink' and track.name=='draw' then
          if active and active.track.name=='draw' and (not active.reveal_at or at>=active.reveal_at) then
            nextActive.reveal_at=active.reveal_at
          elseif active or initial.annotation_content_visible==0 then nextActive.reveal_at=at+span end
        end
        active=nextActive
      end
    end
    local out={offset={},factor={},absolute={}}
    if channel=='source' then
      active=nil
      for _,track in ipairs(list) do local at,span=eventTime(track,ctx)
        if at<=ctx.time then active={at=at,span=span,track=track} end
      end
      if active then
        local p=R.resolve(active.track.params);E.validate('media','sequence',p)
        local elapsed=ctx.time-active.at
        if active.span then elapsed=math.min(elapsed,active.span) end
        local sources=active.track.presentation.sources;local frame=math.floor(elapsed*(p.fps or 12))
        local index=p.loop==false and math.min(frame+1,#sources) or frame%#sources+1
        out.absolute.src=sources[index]
      else out.absolute.src=initial.src end
    else
      value=sample(ctx.time)
      local mode=first.presentation.mode
      if mode=='camera' then
        out.offset.x=value.x-initial.x;out.offset.y=value.y-initial.y
        out.factor.scale=value.scale/initial.scale
      elseif mode=='offset' then out.offset=value
      else out.absolute=value end
    end
    result[#result+1]=out
  end
  return result
end

-- A stationary clip owns a natural-size source. Camera styles move the source,
-- while ordinary entrances/effects act on the viewport and everything inside it.
function Node:media(options)
  R.setup_only(hooks.owner(self),'media')
  assert(type(options)=='table','media requires an options table')
  local kind=options.kind or 'image';choice(kind,{'image','video'},'media kind')
  local w=finite(options.width,'media width',.001);local h=finite(options.height,'media height',.001)
  local fit=options.fit or 'cover';choice(fit,{'cover','contain','width','height'},'media fit')
  local size=info(options.src,kind)
  local ratio=fit=='width' and w/size.width or fit=='height' and h/size.height or
    (fit=='cover' and math.max or math.min)(w/size.width,h/size.height)
  if options.playback~=nil then
    assert(kind=='video' and type(options.playback)=='table','playback requires video timing options')
    local allowed={from=true,duration=true,trim_before=true,trim_after=true,playback_rate=true,loop=true,
      volume=true,muted=true,fade_in=true,fade_out=true}
    for key in pairs(options.playback) do assert(allowed[key],'unknown media playback option: '..tostring(key)) end
  end
  local attrs={};for key,value in pairs(options) do
    if key~='kind' and key~='src' and key~='fit' and key~='playback' then attrs[key]=value end
  end
  local viewport=self:clip(attrs)
  local source={src=options.src,width=size.width,height=size.height,scale=ratio,
    x=(w-size.width*ratio)/2,y=fit=='width' and 0 or (h-size.height*ratio)/2,anchor_x=0,anchor_y=0}
  if options.name then source.name=options.name..':content' end
  if kind=='video' and options.playback then
    assert(type(options.playback)=='table','media playback must be a video options table')
    for key,value in pairs(options.playback) do
      assert(key~='src' and key~='width' and key~='height' and key~='x' and key~='y' and key~='scale',
        'playback accepts video timing options only')
      source[key]=value
    end
  end
  local content=kind=='video' and viewport:video(source) or viewport:image(source)
  media[viewport]={content=content,width=w,height=h,source_width=size.width,source_height=size.height}
  return viewport
end
local function pathString(points,closed)
  local commands={}
  for index,point in ipairs(points) do
    commands[#commands+1]=string.format('%s %.9g %.9g',index==1 and 'M' or 'L',point[1],point[2])
  end
  if closed then commands[#commands+1]='Z' end
  return table.concat(commands,' ')
end
local annotationOptions={kind=true,x=true,y=true,width=true,height=true,name=true,color=true,stroke_width=true,
  hand_drawn=true,roughness=true,seed=true,text=true,font_size=true,font_family=true,text_color=true,
  label_width=true,label_height=true,label_fill=true,head_size=true,opacity=true,effects=true,rotation=true,scale=true,
  anchor_x=true,anchor_y=true,fill_opacity=true,radius=true,reveal_content_after_draw=true,animate=true}
function Node:annotation(options)
  R.setup_only(hooks.owner(self),'annotation')
  assert(type(options)=='table','annotation requires an options table')
  for key in pairs(options) do assert(annotationOptions[key],'unknown annotation option: '..tostring(key)) end
  local kind=options.kind or 'arrow';choice(kind,{'arrow','circle','ellipse','highlight','callout'},'annotation kind')
  assert(options.hand_drawn==nil or type(options.hand_drawn)=='boolean','hand_drawn must be boolean')
  assert(options.reveal_content_after_draw==nil or type(options.reveal_content_after_draw)=='boolean',
    'reveal_content_after_draw must be boolean')
  assert(options.animate==nil or type(options.animate)=='boolean','animate must be boolean')
  local rough=options.hand_drawn and finite(options.roughness or 1.8,'roughness',0,12) or 0
  if options.roughness~=nil then finite(options.roughness,'roughness',0,12) end
  assert(options.seed==nil or type(options.seed)=='string' or type(options.seed)=='number','seed must be a string or number')
  if type(options.seed)=='number' then finite(options.seed,'seed') end
  local seed=tostring(options.seed or 'annotation')
  local w=finite(options.width or 160,'annotation width',0)
  local h=finite(options.height or (kind=='arrow' and 0 or kind=='callout' and 64 or w),'annotation height',0)
  if kind=='circle' then assert(w==h and w>0,'circle requires equal positive width and height') end
  if kind=='ellipse' or kind=='highlight' then assert(w>0 and h>0,'annotation requires positive dimensions') end
  if kind=='arrow' or kind=='callout' then assert(w+h>0,'arrow/leader must have a non-zero length') end
  local stroke=finite(options.stroke_width or 3,'stroke_width',.001,128)
  local color=options.color or '#FFDA66';assert(type(color)=='string','annotation color must be a string')
  local head=finite(options.head_size or 12,'head_size',.001,128)
  local labelW=finite(options.label_width or 200,'label_width',.001)
  local labelH=finite(options.label_height or 48,'label_height',.001)
  local radius=finite(options.radius or 0,'radius',0)
  local alpha=finite(options.fill_opacity or .14,'fill_opacity',0,1)
  if options.font_size~=nil then finite(options.font_size,'font_size',.001) end
  if kind=='callout' then assert(type(options.text)=='string','callout requires text') end
  local attrs={x=options.x or 0,y=options.y or 0,width=w,height=h,annotation_progress=1,annotation_content_visible=1}
  for _,key in ipairs{'name','opacity','effects','rotation','scale','anchor_x','anchor_y'} do attrs[key]=options[key] end
  if kind=='callout' then attrs.width=w+labelW;attrs.height=math.max(h+labelH/2,labelH) end
  local root=self:group(attrs);annotations[root]={animate=options.animate~=false}
  local function progress() return R.resolve(hooks.authored(root,'annotation-progress')) end
  local function contentsVisible() return R.resolve(hooks.authored(root,'annotation-content-visible')) end
  local function binding(fn)
    return R.with_context(hooks.context(root),function() return M.state.derived(fn) end)
  end
  local trim=binding(progress)
  local common={stroke=color,stroke_width=stroke,stroke_cap='round',stroke_join='round',fill='#00000000',trim_end=trim}
  local function outline(data)
    local a=R.copy(common);a.data=data;return root:path(a)
  end
  if kind=='circle' or kind=='ellipse' then
    if rough==0 then local a=R.copy(common);a.width=w;a.height=h;root:ellipse(a)
    else outline(M.geometry._hand_drawn(kind,w,h,rough,seed,head,radius,labelH)) end
  elseif kind=='highlight' then
    local fillOpacity=binding(function()
      return alpha*(options.reveal_content_after_draw and contentsVisible() or progress())
    end)
    if rough==0 then
      root:rectangle {width=w,height=h,radius=radius,fill=color,opacity=fillOpacity}
      local a=R.copy(common);a.width=w;a.height=h;a.radius=radius;root:rectangle(a)
    else
      local data=M.geometry._hand_drawn(kind,w,h,rough,seed,head,radius,labelH)
      root:path {data=data,fill=color,opacity=fillOpacity}
      outline(data)
    end
  else
    if kind=='arrow' then
      if rough==0 then
        local angle=math.atan(h,w)
        local ax=w-head*math.cos(angle-.55);local ay=h-head*math.sin(angle-.55)
        local bx=w-head*math.cos(angle+.55);local by=h-head*math.sin(angle+.55)
        outline(pathString({{0,0},{w,h}})..' '..pathString({{ax,ay},{w,h},{bx,by}}))
      else outline(M.geometry._hand_drawn(kind,w,h,rough,seed,head,radius,labelH)) end
    else
      if rough==0 then outline(pathString({{0,h+labelH/2},{w*.5,labelH/2},{w,labelH/2}}))
      else outline(M.geometry._hand_drawn(kind,w,h,rough,seed,head,radius,labelH)) end
      local label=root:group {x=w,y=0,width=labelW,height=labelH,
        opacity=binding(function()
          if options.reveal_content_after_draw then return contentsVisible() end
          return math.max(0,math.min(1,(progress()-.7)/.3))
        end)}
      label:rectangle {width=labelW,height=labelH,radius=8,fill=options.label_fill or '#213044'}
      label:text {x=12,y=0,width=labelW-24,height=labelH,text=options.text,font_size=options.font_size or 20,
        font_family=options.font_family,color=options.text_color or '#FFFFFF',align='center',vertical_align='center'}
    end
  end
  if options.reveal_content_after_draw then setmetatable(root,Annotation) end
  return root
end
return E
end
