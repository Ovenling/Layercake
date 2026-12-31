
return function(M,H)
local U = require('layercake.motion_toolkit_helpers')(M,H)
local D = {}
local Canvas = {}
Canvas.__index = Canvas

-- Names are local to the component, even for nodes inside moving subgroups.
-- Only animated attributes are bound. Static geometry is created once.
local function add(g,kind,key,attrs,extra,animate)
  assert(type(key)=='string' and not g.parts[key], 'duplicate object part: '..tostring(key))
  for k,v in pairs(extra or {}) do attrs[k]=v end
  local node = g.node[kind](g.node,attrs)
  g.parts[key] = node
  if animate then g.bind(node,animate) end
  return node
end
function Canvas:rect(key,x,y,w,h,fill,radius,extra,animate)
  return add(self,'rectangle',key,{x=x,y=y,width=w,height=h,fill=fill,radius=radius or 0},extra,animate)
end
function Canvas:circle(key,cx,cy,r,fill,extra,animate)
  return add(self,'ellipse',key,{x=cx-r,y=cy-r,width=2*r,height=2*r,fill=fill or '#00000000'},extra,animate)
end
function Canvas:path(key,data,fill,extra,animate)
  return add(self,'path',key,{data=data,fill=fill or '#00000000',stroke_join='round',stroke_cap='round'},extra,animate)
end
function Canvas:text(key,text,x,y,w,h,px,color,extra,animate)
  if animate then
    -- A moving object may keep the same inscription for thousands of frames.
    -- Fit only when its text changes, retaining other animated attributes.
    local sample,last,lastWidth,fitted=animate
    local family=extra and extra.font_family or self.family
    local weight=extra and extra.font_weight or 700
    animate=function(v)
      local props=sample(v)
      if props.text~=nil then
        local width=props.width or w
        if props.text~=last or width~=lastWidth then
          last,lastWidth=props.text,width
          fitted=M.text.fit_text(last,{width=width,height=h,min_font_size=8,max_font_size=px,
            font_family=family,font_weight=weight,max_lines=1,wrap='none'})
        end
        props.text,props.font_size=fitted.text,fitted.font_size
      end
      return props
    end
  end
  return add(self,'text',key,{text=text,x=x,y=y,width=w,height=h,font_size=px,font_family=self.family,
    font_weight=700,color=color,text_align='center',vertical_align='center',wrap='none'},extra,animate)
end
function Canvas:group(key,extra,animate)
  local node = add(self,'group',key,{anchor_x=0,anchor_y=0},extra,animate)
  return setmetatable({node=node,parts=self.parts,bind=self.bind,family=self.family},Canvas)
end
function Canvas:clip(key,x,y,w,h,extra,animate)
  local node = add(self,'clip',key,{x=x,y=y,width=w,height=h},extra,animate)
  return setmetatable({node=node,parts=self.parts,bind=self.bind,family=self.family},Canvas)
end

-- Position an intrinsic drawing in a uniformly scaled, centered stage.
function D.stage(clip,w,h,dw,dh)
  local scale=math.min(w/dw,h/dh)
  local art=clip:group{x=(w-dw*scale)/2,y=(h-dh*scale)/2,width=dw,height=dh,
    anchor_x=0,anchor_y=0,scale=scale}
  return {art=art}
end
function D.canvas(parts,bind,family)
  return setmetatable({node=parts.art,parts=parts,bind=bind,family=family},Canvas)
end

-- A single local clock drives every moving part, including after reverse seeks.
function D.builder(draw,defaults)
  return function(parent,o,t)
    local function view(s,ctx)
      local phase=U.number(s.phase,'phase',0,-10000,10000)
      local speed=U.number(s.speed,'speed',defaults.speed,-100,100)
      local offset=U.number(s.time_offset,'time_offset',0,-100000,100000)
      local cycles=phase+(ctx.time+offset)*speed
      local label=U.string(s.label,'label',defaults.label)
      assert(utf8.len(label)<=64,'label is limited to 64 characters')
      return {phase=cycles, turn=cycles*2*math.pi, time=ctx.time,
        accent=U.color(s.accent,t.accent), label=label, value=U.number(s.value,'value',defaults.value,0,1)}
    end
    local function create(clip,w,h)
      return D.stage(clip,w,h,640,360)
    end
    local function connect(parts,bind,w,h,initial)
      local g=D.canvas(parts,bind,initial.font_family or t.font_family)
      draw(g,t)
    end
    return U.build(parent,o,t,640,360,64,36,view,create,connect)
  end
end
return D
end
