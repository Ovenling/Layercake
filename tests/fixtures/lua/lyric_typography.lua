local M=Layercake

local function find(node,id)
  if node.props and node.props['layer-id']==id then return node.props end
  for _,child in ipairs(node.children or {}) do
    local props=find(child,id)
    if props then return props end
  end
end

local function near(a,b)
  assert(type(a)=='number' and math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))
end

local entrySample
local spiralStarts={}
local directions={'inward','outward'}
local function radius(p)
  return math.sqrt((p.x-100)^2+(p.y-100)^2)
end
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  assert(type(scene.counterpoint_type)=='function','missing Counterpoint Type')
  assert(type(scene.spiral_text)=='function','missing Spiral Text')
  local before=#scene.children
  for _,options in ipairs{{text='one two',exit_at=.1},{text='\u{200B}'},{text='a\nb'},{text='one',alternate_scale=0}} do
    assert(not pcall(scene.counterpoint_type,scene,options),'invalid counterpoint options accepted')
  end
  for _,options in ipairs{{text='one',turns=0},{text='one',direction='left'},
      {text='one',period=0},{text='one',radius=30,inner_radius=30},{text='\u{200B}'}} do
    assert(not pcall(scene.spiral_text,scene,options),'invalid spiral options accepted')
  end
  assert(#scene.children==before,'invalid options allocated nodes')

  local saved=scene:sequence{start=2,duration=9}:group{}
  local text='אב 123! é ב'
  local alternate=M.text.shapes(text,{font_family='DejaVu Serif',font_size=96,font_weight=500}).words[2].path
  for i,mode in ipairs{'reverse','opposite'} do
    local c=saved:counterpoint_type{text=text,width=240,start=.5,duration=1,stagger=.125,
      exit_at=3,exit_duration=2,exit_mode=mode,color='#ffddcc',alternate_color='#6677ff',
      font_family='DejaVu Sans',alternate_font_family='DejaVu Serif'}
    assert(#c.parts.words==4 and c.layout.ink_width<=240)
    for word,p in ipairs(c.parts.words) do p:set{layer_id='word-'..i..'-'..word} end
    assert(c.parts.ink[1].props.fill~=c.parts.ink[2].props.fill,'alternate color was ignored')
    local path=c.parts.ink[2].props.data
    local actualBounds,expectedBounds=path:bounds(),alternate:bounds()
    for _,sample in ipairs{0,.25,.5,.75} do
      local actual,expected=path:sample(sample),alternate:sample(sample)
      assert(math.abs((actual.x-actualBounds.x)-(expected.x-expectedBounds.x))<1e-6,
        'alternate face lost the paragraph direction of numeric punctuation')
    end
  end
  entrySample=nil
  for _,direction in ipairs(directions) do
    local c=saved:spiral_text{text='A',width=200,height=200,font_size=30,
      radius=90,inner_radius=20,turns=1.25,period=2,start=.5,copies=1,direction=direction}
    assert(#c.parts.glyphs==1 and c.layout.path_length>360)
    local glyph=c.parts.glyphs[1].root
    local p=glyph.props
    spiralStarts[direction]={x=p.x,y=p.y,rotation=p.rotation}
    glyph:set{layer_id='spiral-'..direction}
  end
end}

local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format)
  local t=frame/(format.fps or 60)-2
  if t>=0 then
    for _,direction in ipairs(directions) do
      local p=assert(find(tree,'spiral-'..direction))
      local initial=spiralStarts[direction]
      if t<=.5 or t==2.5 then
        near(p.x,initial.x)
        near(p.y,initial.y)
        near(p.rotation,initial.rotation)
        near(p.opacity,1)
      elseif t==1 then
        local sign=direction=='outward' and 1 or -1
        assert(sign*(radius(p)-radius(initial))>8,'text did not travel radially')
        local angle=math.rad(p.rotation)
        local tangent=(p.x-100)*math.cos(angle)+(p.y-100)*math.sin(angle)
        assert(sign*tangent>0,'glyph did not follow the spiral tangent')
      elseif t==1.5 then
        near(p.opacity,0)
      end
    end
    for mode=1,2 do
      local first=assert(find(tree,'word-'..mode..'-1'))
      local last=assert(find(tree,'word-'..mode..'-4'))
      assert(first.x>last.x,'RTL words lost their visual order')
      if t<=.5 or t>=5 then near(first.opacity,0) end
      if t>=1.5 and t<=3 then near(first.opacity,1);near(last.opacity,1) end
      if t==1 then assert(first.opacity>last.opacity,'word stagger was ignored') end
    end
    if t==1 then entrySample=find(tree,'word-1-1') end
    if t==4 and entrySample then
      local reverse=find(tree,'word-1-1')
      local opposite=find(tree,'word-2-1')
      near(reverse.opacity,entrySample.opacity)
      near(reverse.y,entrySample.y)
      assert(reverse.y~=opposite.y,'opposite exit did not change direction')
    end
  end
  return tree
end
return demo
