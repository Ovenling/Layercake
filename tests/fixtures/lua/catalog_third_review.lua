local M,C=Layercake --[[@as Layercake.FixtureApi]],Layercake.components
local function near(a,b,message)assert(math.abs(a-b)<.01,message..': '..tostring(a)..' vs '..tostring(b))end
return M.composition{fps=60,duration_in_frames=240,
 inputs={case=M.inputs.enum{choices={'step','tree','qr'},default='step'}},
 setup=function(scene,inputs)
  local stage=scene:sequence{start=0,duration=4}
  if inputs.case=='step' then
   local c=C.step_path(stage,{steps={{label='A',size=40,color='#000000'},{label='B',size=20,color='#000000'}}})
   c:animate_to(stage,{items={{label='A',size=20,color='#ffffff'},{label='B',size=40,color='#ffffff'}},at=1,duration=1,easing='linear'})
   c:animate_to(stage,{index=2,item={label='B',size=20,color='#000000'},at=2.5,duration=1,easing='linear'})
   local rapid=C.step_path(stage,{steps={{label='A',size=20}}})
   rapid:animate_to(stage,{index=1,item={label='A',size=40},at=1,duration=2,easing='linear'})
   rapid:animate_to(stage,{index=1,item={label='A',size=20},at=2,duration=1,easing='linear'})
   stage:on_frame(function(ctx)
    if ctx.frame==90 then
     near(c.parts.steps[1].root.props.width,30,'previous step does not shrink smoothly')
     near(c.parts.steps[2].root.props.width,30,'new step does not grow smoothly')
     assert(c.parts.steps[2].dot.props.fill=='#808080','step color does not interpolate')
    elseif ctx.frame==120 then near(rapid.parts.steps[1].root.props.width,30,'interrupted step switch snaps')
    elseif ctx.frame==180 then near(c.parts.steps[2].root.props.width,30,'later step switch does not interpolate') end
   end)
  elseif inputs.case=='tree' then
   -- Input order deliberately differs from breadth-first order; depth only lays out nodes.
   local nodes={{title='Root'},{title='Left',depth=1,parent=1},{title='Grandchild',depth=0,parent=2},{title='Right',depth=2,parent=1}}
   local c=C.tree_diagram(stage,{nodes=nodes})
   c:animate(stage,{at=1,duration=.5,connector_duration=.5,easing='linear'})
   local static=C.tree_diagram(stage,{nodes=nodes,animate=false})
   static:animate(stage,{at=1})
   local instant=C.tree_diagram(stage,{nodes=nodes})
   instant:animate(stage,{animate=false})
   for _,plain in ipairs{static,instant} do
    for _,node in ipairs(plain.parts.nodes) do near(node.root.props.opacity or 1,1,'static tree hides a node') end
    for _,edge in ipairs(plain.parts.connectors) do near(edge.parts.shaft.props['trim-end'] or 1,1,'static tree trims an arrow') end
   end
   stage:on_frame(function(ctx)
    local left,right,grand=c.parts.incoming[2],c.parts.incoming[4],c.parts.incoming[3]
    if ctx.frame==0 then
     for _,node in ipairs(c.parts.nodes) do near(node.root.props.opacity,0,'tree appears before its start on reverse seek') end
    elseif ctx.frame==90 then
     near(c.parts.nodes[1].root.props.opacity,1,'tree root phase wrong on reverse seek')
     near(c.parts.nodes[2].root.props.opacity,0,'future tree child visible on reverse seek')
     near(grand.root.props.opacity,0,'future grandchild arrow visible on reverse seek')
    elseif ctx.frame==105 then
     near(left.parts.shaft.props['trim-end'],.5,'child arrow phase wrong')
     near(right.parts.shaft.props['trim-end'],.5,'sibling arrows not parallel')
     near(c.parts.nodes[2].root.props.opacity,0,'child appears before arrows finish')
     near(c.parts.nodes[4].root.props.opacity,0,'sibling appears before arrows finish')
     near(grand.root.props.opacity,0,'grandchild arrow appears too early')
    elseif ctx.frame==135 then
     near(c.parts.nodes[2].root.props.opacity,.5,'child phase wrong')
     near(c.parts.nodes[4].root.props.opacity,.5,'sibling nodes not parallel')
     near(grand.root.props.opacity,0,'next level starts before children finish')
    elseif ctx.frame==165 then
     near(grand.parts.shaft.props['trim-end'],.5,'grandchild arrow phase wrong')
     near(c.parts.nodes[3].root.props.opacity,0,'grandchild appears before arrow finishes')
    elseif ctx.frame==195 then near(c.parts.nodes[3].root.props.opacity,.5,'grandchild node phase wrong') end
    for _,plain in ipairs{static,instant} do
     for _,node in ipairs(plain.parts.nodes) do near(node.root.props.opacity or 1,1,'static tree animates') end
    end
   end)
  elseif inputs.case=='qr' then
   local plain=C.qr_code(stage,{value='hello',width=290})
   assert(plain.parts.path.props.fill=='#000000','QR default foreground must be black')
   assert(plain.parts.surface.props.fill=='#ffffff','QR default background must be white')
   local squares=M._qr_path('hello',290,4)
   near(plain.parts.path.props.data:length(),squares:length(),'QR defaults style cells')
   local rounded=C.qr_code(stage,{value='hello',width=290,cell_rounding=3})
   local connected=C.qr_code(stage,{value='hello',width=290,cell_rounding=3,rounding_mode='continuous'})
   local separate=C.qr_code(stage,{value='hello',width=290,cell_rounding=3,rounding_mode='cell'})
   near(rounded.parts.path.props.data:length(),connected.parts.path.props.data:length(),'requested rounding does not join connected cells')
   assert(math.abs(rounded.parts.path.props.data:length()-separate.parts.path.props.data:length())>1,'per-cell override has no effect')
   local shape=C.qr_code(stage,{value='hello',width=290,cell_shape='rounded'})
   local explicit=C.qr_code(stage,{value='hello',width=290,cell_shape='rounded',rounding_mode='continuous'})
   near(shape.parts.path.props.data:length(),explicit.parts.path.props.data:length(),'rounded shape default does not join cells')
  end
 end}
