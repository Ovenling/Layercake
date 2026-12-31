local M = Layercake --[[@as Layercake.FixtureApi]]
local names = {'neon_city', 'lane_flow', 'speed_ribbons', 'road_reflections', 'overhead_lanes', 'sign_parallax'}
for _, name in ipairs(names) do
  assert(type(M.components[name]) == 'function', 'missing driving component '..name)
end

local function find(node, id)
  if node.props and node.props['layer-id'] == id then return node.props end
  for _, child in ipairs(node.children or {}) do
    local props = find(child, id)
    if props then return props end
  end
end

local function mark(node, id)
  node:set{layer_id=id}
end

local function near(a, b)
  assert(math.abs(a-b) < 1e-5, tostring(a)..' ~= '..tostring(b))
end

local demo = M.composition{width=660,height=220,fps=60,duration_in_frames=660,setup=function(scene)
  local city = scene:neon_city{width=220,height=110,buildings=4,rows=4,columns=3,palette={'#ff328f'}}
  assert(#city.parts.buildings == 8 and city.layout.width == 220)
  mark(city.parts.buildings[3].face,'city-face')
  mark(city.parts.buildings[3].windows[1],'city-windows')

  local lanes = scene:lane_flow{x=220,width=220,height=110,horizon=.44,lanes={-.55,0,.55},dashes=5,speed=.31}
  assert(#lanes.parts.lanes == 3 and #lanes.parts.lanes[1].dashes == 5)
  lanes:set_state{color='#ffcb8f'}
  mark(lanes.parts.lanes[1].dashes[2],'lane-far')
  mark(lanes.parts.lanes[1].dashes[4],'lane-near')

  local ribbons = M.components.speed_ribbons(scene)
  assert(#ribbons.parts.ribbons == 14 and ribbons.layout.width == 1100)
  ribbons:set_state{x=440}
  mark(ribbons.parts.ribbons[2].body,'ribbon-body')

  local reflections = scene.add:road_reflections{y=110,width=220,height=110,horizon=.43,seed=2,
    lights={{x=.2,y=.55,length=.35,width=.09,color='#ff3b9b',intensity=.8}}}
  assert(#reflections.parts.reflections == 1 and #reflections.parts.reflections[1].segments == 12)
  mark(reflections.parts.reflections[1].segments[1],'reflection-top')
  mark(reflections.parts.reflections[1].segments[9],'reflection-low')

  local function overhead(parent, phase)
    return parent:overhead_lanes{x=220,y=110,width=220,height=110,rows={.21,.79},dashes=5,
      dash_length=.62,thickness=.03,speed=.24,phase=phase}
  end
  local overheadDirect = overhead(scene,.62)
  assert(#overheadDirect.parts.rows == 2)
  mark(overheadDirect.parts.rows[1].dashes[4],'overhead-first')
  mark(overheadDirect.parts.rows[2].dashes[4],'overhead-second')
  local saved = scene:sequence{start=2,duration=8}:group{}
  mark(overhead(saved,.1).parts.rows[1].dashes[4],'overhead-local')

  local signs = scene:sign_parallax{x=440,y=110,width=220,height=110,count=6,planes=3,speed=.28,phase=.2}
  assert(#signs.parts.signs == 6 and signs.parts.signs[1].plane == 1 and signs.parts.signs[5].plane == 3)
  mark(signs.parts.signs[1].root,'sign-far')
  mark(signs.parts.signs[5].root,'sign-near')
  mark(signs.parts.signs[5].stripes,'sign-stripes')

  local before = #scene.children
  for _, case in ipairs{
    {'neon_city',{buildings=0}}, {'neon_city',{horizon=1}}, {'neon_city',{palette={false}}},
    {'lane_flow',{lanes={[1]=.2,[3]=.6}}}, {'lane_flow',{lanes={.4,.4}}}, {'lane_flow',{dashes=17}},
    {'speed_ribbons',{count=2.5}}, {'speed_ribbons',{thickness=-1}}, {'speed_ribbons',{seed=math.huge}},
    {'road_reflections',{lights={{x=2}}}}, {'road_reflections',{lights={{x=.2,y=.55,unknown=1}}}},
    {'road_reflections',{segments=0}}, {'overhead_lanes',{rows={.2,1.2}}}, {'overhead_lanes',{dash_length=1}},
    {'sign_parallax',{count=2,planes=3}}, {'sign_parallax',{panel_color=false}}, {'sign_parallax',{clockwise=false}},
  } do
    assert(not pcall(scene[case[1]],scene,case[2]),'accepted invalid '..case[1]..' options')
    assert(#scene.children == before,'invalid driving options allocated nodes')
  end
  assert(not pcall(city.set_state,city,{buildings=5}),'changed retained city topology')
  assert(not pcall(lanes.set_state,lanes,{lanes={0}}),'changed retained lane topology')
end}

local render = demo.render
local initial
function demo.render(frame, props, format)
  local tree = render(frame,props,format)
  local function node(id) return assert(find(tree,id),'missing '..id) end
  local function bounds(id) return M._path_from_svg(node(id).data):bounds() end
  local laneFar, laneNear = bounds('lane-far'), bounds('lane-near')
  local reflection = bounds('reflection-top')
  local overheadFirst, overheadSecond = node('overhead-first'), node('overhead-second')
  near(overheadFirst.width,.62*220/5)
  near(overheadSecond.width,overheadFirst.width)
  near(overheadFirst.y,(.21-.03/2)*110)
  near(overheadSecond.y,(.79-.03/2)*110)
  assert(math.abs(overheadFirst.x-overheadSecond.x) > 1,'overhead rows moved in lockstep')
  if frame >= 120 and frame < 600 then near(node('overhead-local').x,overheadFirst.x) end
  assert(reflection.y >= .55*110-1e-5 and bounds('reflection-low').y > reflection.y)
  assert(bounds('sign-stripes').height > bounds('sign-stripes').width)
  assert(node('lane-near').fill == M.text._math_color('#ffcb8f'))

  local current = {city=bounds('city-face'),ribbon=bounds('ribbon-body'),reflection=reflection,
    overheadX=overheadFirst.x,signFarX=node('sign-far').x,signNearX=node('sign-near').x,lane=laneNear}
  if frame == 0 then
    assert(bounds('city-windows').width > 0,'no lit facade windows')
    assert(laneFar.y >= .44*110-1e-5 and laneNear.height > laneFar.height,'missing road perspective')
    initial = current
  elseif frame == 15 and initial then
    assert(math.abs(current.city.width-initial.city.width) > 1,'city facades did not advance in depth')
    assert(current.lane.y > initial.lane.y and current.lane.height > initial.lane.height,'dashes did not approach the camera')
    assert(math.abs(current.ribbon.x-initial.ribbon.x) > 1,'ribbons did not travel')
    assert(math.abs(current.reflection.x-initial.reflection.x) > .01,'pavement reflection did not ripple')
    assert(current.overheadX < initial.overheadX,'overhead stripes did not slide left')
    assert(math.abs(current.signNearX-initial.signNearX) > math.abs(current.signFarX-initial.signFarX),
      'distant signs did not move more slowly')
  end
  return tree
end
return demo
