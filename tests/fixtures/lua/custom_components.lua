local M = Layercake
assert(type(M.component) == 'function', 'Layercake.component must define reusable layouts')
local builds = 0
local defaults = {title='Untitled', width=180, data={count=0}}
local Card = M.component {
  defaults=defaults,
  build=function(props)
    builds=builds+1
    props.data.count=props.data.count+1
    assert(props.data.count==1, 'Nested default props are shared between instances')
    local clock=M.state.derived(function(ctx) return string.format('%.2f',ctx.time) end)
    return M.add:group {width=props.width,height=90,children={
      M.add:rectangle {ref='face',width=props.width,height=90,fill='#202e40'},
      M.add:text {ref='title',text=props.title,width=props.width,font_size=20},
      M.add:text {ref='clock',y=35,text=clock,font_size=16},
    }}
  end,
}
local Wrapper = M.component {build=function(props)
  return M.add:group {children={Card {ref='card',title=props.title}}}
end}
local saved=Card {ref='timed',title='Local clock',x=15}
assert(builds==0, 'Deferred components must build when attached, not when declared')
local first,second,timed,wrapped
local demo=M.composition {width=640,height=480,fps=30,duration_in_frames=120,setup=function(scene)
  first=scene.add:component {Card,title='First',ref='first',x=20,opacity=.7}
  second=scene.add:component {Card,title='Second',ref='second',x=220,width=200,
    children={M.add:text {ref='extra',y=60,text='Extra'}}}
  assert(first~=second and first.children.title~=second.children.title, 'Component instances share nodes')
  assert(first.props.x==20 and first.props.opacity==.7 and second.props.width==200)
  assert(first.children.face.props.width==180 and second.children.face.props.width==200)
  assert(second.children.extra.props.text=='Extra' and scene.children.first==first)
  first.children.title:set {text='Changed'}
  assert(second.children.title.props.text=='Second')
  assert(first.props.title==nil and first.props.defaults==nil and first.props[1]==nil and first.props.ref==nil,
    'Component props or metadata leaked into the scene tree')
  assert(defaults.data.count==0 and defaults.title=='Untitled', 'Component mutated caller defaults')
  local stage=scene.add:sequence {start=.5,duration=2,children={saved}}
  timed=stage.children.timed
  assert(saved.children.title==timed.children.title)
  wrapped=scene.add:group {children={Wrapper {ref='wrapper',title='Nested'}}}
  assert(wrapped.children.wrapper.children.card.children.title.props.text=='Nested')
  local themed=scene.add:with_theme {accent='#abcdef'}
  local Button = M.component {build=function() return M.add:button {text='Start'} end}
  local button=themed:component {Button}
  assert(button.parts.face.props.fill=='#abcdef', 'Custom component lost the inherited theme')
  local window=scene.add:component {M.component {build=function() return M.add:browser_window {} end},
    children={M.add:text {ref='content',text='Window content'}}}
  assert(window.children.content==window.parts.content.children.content)
  local Recursive
  Recursive=M.component {build=function() return Recursive {} end}
  local count=#scene.children
  local Shared=M.add:group {}
  local Bad=M.component {build=function() return Shared end}
  scene.add:component {Bad}
  count=#scene.children
  for _,options in ipairs {{},{false},{Card,Card},{Card,ref=''},{function() end},
    {M.component {build=function() return {} end}}, {Bad}, {Recursive},
    {Card,children={M.add:text {ref='a'},M.add:text {ref='a'}}}} do
    assert(not pcall(function() scene.add:component(options) end), 'Invalid custom component accepted')
    assert(#scene.children==count, 'Invalid custom component attached a node')
  end
  assert(not pcall(function() scene.add:group {children={saved}} end), 'Custom definition attached twice')
  assert(not pcall(function() M.component {} end), 'Component without a builder accepted')
  assert(not pcall(function() M.component {defaults=false,build=function() end} end))
end}
local render=demo.render
function demo.render(frame,inputs,composition)
  local tree=render(frame,inputs,composition)
  assert(first.children.title.props.text=='Changed' and second.children.title.props.text=='Second')
  if frame==30 then assert(timed.children.clock.props.text=='0.50', 'Component lost the sequence-local clock') end
  if frame==60 then assert(timed.children.clock.props.text=='1.50', 'Component clock did not advance') end
  return tree
end
return demo
