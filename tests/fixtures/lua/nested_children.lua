local M = Layercake
assert(type(M.add) == 'table', 'Layercake.add must expose deferred constructors')
local add, spatial = M.add, M.add.three_d
local saved = add:text {ref='label', text='Saved definition', width=180, height=30}
assert(not pcall(function() saved:set {text='Too early'} end), 'Unattached definitions must fail clearly')
local stage, world
local demo = M.composition {width=640,height=480,fps=30,duration_in_frames=120,setup=function(scene)
  assert(add.group == add.group and add.charts == add.charts, 'Static factories must be stable')
  local card = scene.add:group {name='nested-card', width=200,height=100,children={
    saved,
    add:group {ref='inner',children={add:rectangle {ref='box',width=20,height=20,fill='#12ab34'}}},
  }}
  assert(card.children[1] == card.children.label and card.children[2] == card.children.inner)
  assert(card.children.inner.children.box.props.fill == '#12ab34')
  assert(card.props.ref == nil and card.props.children == nil, 'Child metadata leaked into node properties')
  saved:set {text='Attached definition'}
  assert(card.children.label.props.text == 'Attached definition')
  local themed = add:with_theme {accent='#abcdef'}
  local window = scene.add:browser_window {x=10000,width=300,height=200,children={
    themed:button {ref='button',text='Nested button'},
  }}
  assert(window.children == window.parts.content.children)
  assert(window.children.button.root == window.parts.content.children[1])
  assert(window.children.button.parts.face.props.fill == '#abcdef')
  local panes = scene.add:split_pane {x=10000,slots={
    left={add:text {ref='label',text='Left'}},
    right={add:text {ref='label',text='Right'}},
  }}
  assert(panes.parts.left.children.label.props.text == 'Left')
  assert(panes.parts.right.children.label.props.text == 'Right')
  local annotated = scene.add:annotation {x=10000,kind='highlight',reveal_content_after_draw=true,
    children={add:text {ref='content',text='Gated'}}}
  assert(annotated.children.content.props.text == 'Gated')
  assert(annotated.children[#annotated.children].children[1] == annotated.children.content)
  local entrance = scene.add:group {x=10000,children={
    add:text_entrance {ref='heading',text='Nested entrance',children={add:text {ref='extra',text='Extra'}}},
  }}
  assert(entrance.children.heading.children.extra.props.text == 'Extra', 'Native wrapper lost nested content')
  local target = add:rectangle {ref='moving',width=20,height=20}
  stage = scene.add:sequence {start=.5,duration=2,children={
    target, add:text {ref='clock',name='nested-clock',text='0.00'},
  },setup=function(sequence)
    assert(sequence.children.clock, 'Sequence setup must see its nested refs')
    local clock = M.state.derived(function(ctx) return ctx.time end)
    sequence.children.clock:set {text=clock:map(function(t) return string.format('%.2f',t) end)}
    sequence:animate(target,{x={{at=0,value=0},{at=1,value=100}}})
  end}
  world = scene.add.three_d:scene {x=10000,width=200,height=160,children={
    spatial:camera {ref='camera',position={0,0,600},look_at={0,0,0}},
    spatial:light {},
    spatial:sequence {ref='stage',start=.5,duration=2,children={
      spatial:mesh {ref='cube',geometry='box',position={0,0,0}},
    },setup=function(sequence)
      local clock = M.state.derived(function(ctx) return ctx.time end)
      sequence.children.cube:set {position={clock,0,0}}
    end},
  }}
  assert(world.children[1] == world.children.camera and world.children.stage.type == 'Group3D')
  local count = #scene.children
  for _,options in ipairs {
    {children={add:text {ref='same'},add:text {ref='same'}}},
    {children={[2]=add:text {}}},
    {children={label=add:text {}}},
    {children={saved}},
    {children={{}}},
    {children=false},
    {slots=false},
    {ref=''},
    {slots={missing={add:text {}}}},
  } do
    assert(not pcall(function() scene.add:group(options) end), 'Invalid child metadata accepted')
    assert(#scene.children == count, 'Invalid metadata attached a parent')
  end
  assert(not pcall(function() world.add.three_d:group {children={add:text {}}} end), '2D definition attached in 3D')
  assert(not pcall(function() scene.add:group {children={spatial:mesh {geometry='box'}}} end), '3D definition attached in 2D')
  local flat = scene.add:text {ref='flat',text='Flat API'}
  assert(scene.children.flat == flat)
  assert(not pcall(function() scene.add:text {ref='flat'} end), 'Duplicate flat ref accepted')
end}
local render = demo.render
function demo.render(frame,props,composition)
  local tree = render(frame,props,composition)
  if frame == 30 then
    assert(stage.children.clock.props.text == '0.50', 'Nested children lost the sequence clock')
    assert(stage.children.moving.props.x == 50, 'Saved definition animation target was not resolved')
    assert(world.children.stage.children.cube.props.position[1] == .5, 'Nested 3D clock was lost')
  end
  return tree
end
return demo
