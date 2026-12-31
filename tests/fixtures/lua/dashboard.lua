local M=Layercake --[[@as Layercake.FixtureApi]]
local names={'heart_lamps','wheel_glint','swing_charm','rearview_mirror','dash_indicators','chrome_insignia'}
local options={
  heart_lamps={period=2,stagger=.25},
  wheel_glint={spokes=6,rpm=10,glint_speed=-55},
  swing_charm={amplitude=24,period=2,damping=.4,phase=90},
  rearview_mirror={lights=12,speed=1,sway=5},
  dash_indicators={segments=5,rate=4},
  chrome_insignia={text='APEX',font_family='DejaVu Sans',depth=.14,period=2},
}

local function get(node,key)
  return node:_property_value(key:gsub('_','-'))
end

local function near(a,b,reason)
  assert(math.abs(a-b)<1e-5,reason..' ('..a..' / '..b..')')
end

local function reject(scene,callback,reason)
  local count=#scene.children
  assert(not pcall(callback),reason)
  assert(#scene.children==count,'invalid dashboard options attached nodes')
end

local function mount(scene)
  local effects={}
  for index,name in ipairs(names) do
    ---@type table<string, number|string>
    local o={x=((index-1)%3)*320,y=math.floor((index-1)/3)*260,width=320,height=260}
    for key,value in pairs(options[name]) do o[key]=value end
    effects[name]=scene.add[name](scene.add,o)
  end
  return effects
end

local live,nested
local demo=M.composition{width=960,height=520,fps=60,duration_in_frames=240,setup=function(scene)
  local parked=scene:group{x=1400}
  for _,name in ipairs(names) do
    assert(type(M.components[name])=='function','missing dashboard component '..name)
    assert(type(M.add[name])=='function' and type(scene.add:with_theme{}[name])=='function',
      'missing dashboard constructor '..name)
    local c=M.components[name](parked)
    assert(c.root and c.parts and c.layout and c.add and c.set_state,'incomplete dashboard handle '..name)
    assert(c.layout.width>0 and c.layout.height>0,'empty dashboard layout '..name)
  end
  live=mount(scene)
  scene.add:sequence{start=1,duration=3,setup=function(stage) nested=mount(stage:group{x=1400}) end}

  local lamps=live.heart_lamps.parts.lamps
  assert(#lamps==2 and get(lamps[1].root,'x')<get(lamps[2].root,'x'),'heart lamp placement')
  assert(get(lamps[1].tube,'data'):bounds().height>1,'heart lamp has no contour')
  local configurable=parked.add:heart_lamps{highlight=false,color='#d32186'}
  assert(get(configurable.parts.lamps[1].highlight,'opacity')==0,'disabled heart highlight is visible')
  assert(get(configurable.parts.lamps[1].tube,'stroke')==M.text._math_color('#d32186'),
    'heart lamp color was ignored')

  local wheel=live.wheel_glint.parts
  assert(#wheel.spokes==6 and #wheel.arc_segments>=3,'wheel lacks the configured spokes or prismatic arcs')
  assert(get(wheel.spokes[1],'data'):bounds().width>0,'alloy spoke has no face')
  assert(#live.swing_charm.parts.facets>=5,'pendant has no cut facets')
  local mirror=live.rearview_mirror.parts
  assert(mirror.lens.type=='Mask' and get(mirror.lens,'data'):bounds().width>0,
    'reflection field has no path mask')
  assert(#mirror.far_lights+#mirror.near_lights==12,'mirror light count ignored')
  assert(#live.dash_indicators.parts.segments==5,'indicator count ignored')

  local chrome=live.chrome_insignia.parts
  assert(#chrome.side>1 and get(chrome.side[1],'x')>get(chrome.face,'x'),
    'metal insignia has no extruded side')
  local original=get(chrome.face,'data'):bounds().width
  live.chrome_insignia:set_state{text='AFTER HOURS'}
  assert(get(chrome.face,'data'):bounds().width>original,'insignia text edit failed to reshape the word')
  live.chrome_insignia:set_state{text='APEX'}

  for _,case in ipairs{
    {'heart_lamps',{spacing=1}}, {'heart_lamps',{highlight='yes'}},
    {'wheel_glint',{spokes=4.5}}, {'wheel_glint',{rpm=math.huge}},
    {'swing_charm',{length=0}}, {'swing_charm',{damping=-1}},
    {'rearview_mirror',{frame_color='invalid'}}, {'rearview_mirror',{lights=3}},
    {'dash_indicators',{segments=13}}, {'dash_indicators',{rate=-1}},
    {'chrome_insignia',{text='two\nlines'}}, {'chrome_insignia',{bevel=-.2}},
  } do
    reject(scene,function() scene.add[case[1]](scene.add,case[2]) end,case[1]..' accepted an invalid option')
  end
  reject(scene,function() live.wheel_glint:set_state{spokes=9,rpm=8} end,'wheel spoke count changed after construction')
  reject(scene,function() live.dash_indicators:set_state{segments=6} end,'indicator count changed after construction')
  reject(scene,function() live.chrome_insignia:set_state{text='\n'} end,'insignia accepted a multiline edit')
  near(get(chrome.face,'data'):bounds().width,original,'invalid insignia edit replaced the retained word')
end}

local function pose(effects)
  local lamps=effects.heart_lamps.parts.lamps
  local wheel=effects.wheel_glint.parts
  local mirror=effects.rearview_mirror.parts
  local segments=effects.dash_indicators.parts.segments
  return {
    left=get(lamps[1].core,'opacity'),right=get(lamps[2].core,'opacity'),
    wheel=get(wheel.rotor,'rotation'),glint=get(wheel.glint,'rotation'),
    charm=get(effects.swing_charm.parts.pivot,'rotation'),
    mirror=get(mirror.mirror,'rotation'),far=get(mirror.far_lights[1],'x'),near=get(mirror.near_lights[1],'x'),
    first=get(segments[1].lamp,'opacity'),third=get(segments[3].lamp,'opacity'),
    reflection=get(effects.chrome_insignia.parts.reflection,'gradient_start_x'),
  }
end

local function equal(actual,expected,reason)
  for key,value in pairs(actual) do near(value,expected[key],reason..' '..key) end
end

local originalRender=demo.render
local snapshots={}
function demo.render(frame,...)
  local result=originalRender(frame,...)
  local current=pose(live)
  if snapshots[frame] then equal(current,snapshots[frame],'reverse seek changed') end
  snapshots[frame]=current
  if frame>=60 and snapshots[frame-60] then
    equal(pose(nested),snapshots[frame-60],'sequence clock changed')
  end
  if frame==0 then
    assert(current.left>current.right,'heart lamps have no pulse stagger')
    assert(current.first>current.third,'first dashboard indicator did not fire')
    near(current.charm,24,'pendant initial swing')
  elseif frame==30 and snapshots[0] then
    local base=snapshots[0]
    assert(current.left<current.right,'second heart did not receive the pulse')
    near((current.wheel-base.wheel+180)%360-180,30,'wheel did not respect rpm')
    near((current.glint-base.glint+180)%360-180,-27.5,'prismatic rim glint did not move independently')
    assert(current.mirror~=base.mirror,'mirror sway did not move')
    assert(current.far~=base.far and current.near~=base.near and
      math.abs(current.far-base.far-(current.near-base.near))>1,'mirror layers did not drift independently')
    assert(current.first<current.third,'dashboard indicator sequence did not advance')
    assert(current.reflection~=base.reflection,'insignia reflection did not sweep across the face')
  elseif frame==60 then
    assert(current.charm<0 and current.charm>-24,'pendant swing did not decay')
  end
  return result
end

return demo
