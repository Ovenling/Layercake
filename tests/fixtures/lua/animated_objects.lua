local M=Layercake

local function near(actual,expected,message)
  assert(math.abs(actual-expected)<1e-6,message)
end

local function probe(stage,name)
  local before=#stage.children
  for _,bad in ipairs{
    {width=63},{height=35},{value=-.01},{speed=0/0},{phase=false},
    {time_offset=math.huge},{accent='bad color'},{label=string.rep('a',65)},
  } do
    assert(not pcall(M.components[name],stage,bad),name..' accepted invalid options')
    assert(#stage.children==before,name..' attached nodes before validation')
  end
  local c=stage.add[name](stage.add,{width=320,height=240,speed=-.5,phase=.125,time_offset=.25})
  local root,parts=c.root,c.parts
  assert(root.type=='Group' and c.add==root.add and parts.content.type=='Clip',name..' handle')
  assert(c.layout.width==320 and c.layout.height==240,name..' dimensions')
  near(parts.art:_property_value('scale'),.5,name..' aspect fit')
  near(parts.art:_property_value('y'),30,name..' centering')
  local retained={}
  for key,node in pairs(parts) do retained[key]=node end
  local function accent(time) return time<1 and '#ff25bf47' or '#ff9436fb' end
  local state=M.state.derived(function(ctx) return math.min(ctx.time/2,1) end)
  c:set_state {x=35,opacity=.65,value=state,label='B',
    accent=M.state.derived(function(ctx) return accent(ctx.time) end)}
  c:set_state {y=state:map(function(value) return 20*value end)}
  for _,bad in ipairs{{width=321},{value=1.01},{phase=math.huge},{label=2}} do
    bad.x=900
    assert(not pcall(c.set_state,c,bad),name..' accepted invalid patch')
    near(root:_property_value('x'),35,name..' partial update after failed patch')
  end

  stage:on_frame(function(ctx)
    assert(root==c.root and parts==c.parts,name..' replaced the handle')
    near(ctx.time,ctx.global_time+.25,name..' local clock')
    near(root:_property_value('y'),10*ctx.time,name..' reactive placement')
    near(root:_property_value('opacity'),.65,name..' patch merge')
    local color=accent(ctx.time)
    local tinted=false
    for key,node in pairs(retained) do
      assert(parts[key]==node,name..' replaced '..key)
      tinted=tinted or node:_property_value('fill')==color or
        node:_property_value('color')==color or node:_property_value('stroke')==color
    end
    assert(tinted,name..' did not apply the reactive accent')
    if name=='record_player' then
      -- phase + (localTime + offset) * speed = -.5 * localTime
      near(parts.disc:_property_value('rotation'),-180*ctx.time,'disc clock')
      near(parts.fader:_property_value('y'),274-39*ctx.time/2,'reactive value')
      assert(parts.label:_property_value('text')=='B','label update')
    end
  end)
end

return M.composition {
  width=672,height=392,fps=60,duration_in_frames=120,
  inputs={
    objects=M.inputs.array {items=M.inputs.string {},min_length=1,max_length=4},
    sheet=M.inputs.boolean {default=false},
  },
  setup=function(scene,inputs)
    if inputs.sheet then
      for i,name in ipairs(inputs.objects) do
        local x,y=(i-1)%2*336,math.floor((i-1)/2)*196
        M.components[name](scene,{x=x+8,y=y+8,width=320,height=180})
      end
      return
    end
    local names={}
    for _,name in ipairs(M.components.names()) do names[name]=true end
    local themed=scene.add:with_theme {accent='#da7b12'}
    -- Keep all nodes active while shifting their local time relative to the host.
    scene:sequence {start=0,time_origin=-.25,duration=3,setup=function(stage)
      for _,name in ipairs(inputs.objects) do
        assert(names[name] and type(M.components[name])=='function' and type(themed[name])=='function'
          and type(stage.add[name])=='function' and type(M.add[name])=='function','missing '..name)
        probe(stage,name)
      end
    end}
  end,
}
