local names = {
  'fireworks', 'explosion', 'glass_break', 'shockwave',
  'confetti_burst',
  'glitter_burst', 'lens_flash', 'paper_tear', 'pixel_scatter',
  'sticker_peel', 'tile_reveal', 'prism_split',
}

return Layercake.composition {
  width=64, height=64, fps=30, duration_in_frames=60,
  setup=function(scene)
    local progress=Layercake.state.tween {from=0, to=1, duration=Layercake.seconds(1), easing='linear'}
    local outline = Layercake.path():move_to(0, 0):line_to(20, 0):line_to(10, 20):close()
    local currentWidth = Layercake.state(24)
    local rectangle = scene:rectangle {x=80, width=currentWidth, height=12, radius=3, fill='#fff'}
    local detachedLine = Layercake.add:line {x1=2, y1=3, x2=30, y2=4, scale_y=1.5}
    local fireworks = Layercake.fx.fireworks
    local childCount = #scene.children
    assert(fireworks {shape=detachedLine}.params.shape.props.data:length() > 28)
    assert(#scene.children == childCount, 'A detached shape must not add a scene node')
    assert(fireworks {shape=Layercake.add:ellipse {width=12, height=8}}.params.shape.type == 'Ellipse')
    assert(fireworks {shape=Layercake.add:polygon {radius=12, points=6}}.params.shape.type == 'Polygon')
    assert(fireworks {shape=Layercake.add:star {outerRadius=12, points=5}}.params.shape.type == 'Star')
    local polygon = scene.add:polygon {radius=12, points=4}
    assert(fireworks {shape=polygon}.params.shape.props.points == 4)
    local star = scene.add:star {outer_radius=2, outerRadius=11, scaleX=1.4, scale_x=3, points=6}
    local starProps = fireworks {shape=star}.params.shape.props
    assert(starProps['outer-radius'] == 11 and starProps['scale-x'] == 1.4)
    local boundLine = scene.add:line {x1=0, y1=0, x2=10, y2=0}
    local directLine = scene:line {x1=0, y1=0, x2=0, y2=10}
    assert(boundLine.type == 'Path' and directLine.type == 'Path')
    assert(fireworks {shape=boundLine}.params.shape.props.data:length() == 10)
    assert(fireworks {shape=directLine}.params.shape.props.data:length() == 10)
    local svg = scene:path {data='M0 0 L0 20'}
    assert(fireworks {shape=svg}.params.shape.props.data:length() == 20)
    assert(not pcall(fireworks, {shape=Layercake.add:polygon {radius=1, points=257}}))
    assert(not pcall(fireworks, {shape=Layercake.add:rectangle {width=0, height=20}}))
    assert(not pcall(fireworks, {shape=Layercake.add:group {width=20, height=20}}))
    assert(not pcall(scene.line, scene, {x1=0, y1=0, x2=5}))
    local retained = fireworks {shape=rectangle}.params.shape
    rectangle:set {width=36}
    assert(retained.props.width == 24 and fireworks {shape=rectangle}.params.shape.props.width == 36)
    assert(retained.props.x == nil and retained.props.fill == nil)

    local attachedGroup = scene.add:group {x=96, rotation=8, children={
      Layercake.add:rectangle {x=4, y=10, width=currentWidth, height=12, radius=3,
        anchorX=2, anchor_x=9, ref='tile', fill='#fff'},
      Layercake.add:group {x=20, scale_x=1.5, children={
        Layercake.add:ellipse {y=12, width=7, height=9, skewY=14, skew_y=30},
      }},
    }}
    local attachedOutline = fireworks {shape=attachedGroup}.params.shape
    assert(attachedOutline.props.rotation == 8 and attachedOutline.props.x == nil)
    assert(#attachedOutline.children == 2 and attachedOutline.children[1].props['anchor-x'] == 2)
    assert(attachedOutline.children[2].children[1].props['skew-y'] == 14)
    attachedGroup.children.tile:set {x=6}
    assert(attachedOutline.children[1].props.x == 4)

    local detachedGroup = Layercake.add:group {x=110, y=30, scale_y=1.25, children={
      detachedLine,
      Layercake.add:group {x=41, y=18, anchor_y=4, rotation=9, children={
        Layercake.add:polygon {radius=9, points=4, y=2},
      }},
    }}
    childCount = #scene.children
    local detachedOutline = fireworks {shape=detachedGroup}.params.shape
    assert(#scene.children == childCount and detachedOutline.props.x == nil and detachedOutline.props.y == nil)
    assert(detachedOutline.children[2].props['anchor-y'] == 4)

    local badGroup = Layercake.add:group {children={detachedLine, Layercake.add:text {text='Unsupported'}}}
    local ok, errorMessage = pcall(fireworks, {shape=badGroup})
    assert(not ok and errorMessage:find('child 2 must be a Group', 1, true))
    ok, errorMessage = pcall(fireworks, {shape=Layercake.add:group {children={Layercake.add:group {}}}})
    assert(not ok and errorMessage:find('child 1 group must contain', 1, true))
    local options = {children={}}
    local cyclicGroup = Layercake.add:group(options)
    options.children[1] = cyclicGroup
    ok, errorMessage = pcall(fireworks, {shape=cyclicGroup})
    assert(not ok and errorMessage:find('group contains a cycle', 1, true))

    for _, name in ipairs(names) do
      local effect = Layercake.fx[name]
      assert(type(effect)=='function' and Layercake.bg[name]==nil, 'Missing source filter: '..name)
      local descriptor = effect {}
      assert(descriptor.type==name:gsub('_','-'))
      local defaults = descriptor.params
      assert(defaults.amount==1 and defaults.progress==0 and defaults.scale==1 and defaults.speed==nil)
      assert(defaults.center_x==0.5 and defaults.center_y==0.5)
      assert(#defaults.color==3 and #defaults.accent==3)
      assert(not pcall(effect, {progress=math.huge}))
      assert(not pcall(effect, {color='not a color'}))
      assert(not pcall(effect, {speed=1}))
      local options = {progress=progress, color='#ABCDEF'}
      if name == 'fireworks' then
        assert(defaults.count == 1)
        assert(effect {count=3}.params.count == 3)
        assert(not pcall(effect, {count=math.huge}))
        options.count = Layercake.state.tween {from=2, to=5, duration=Layercake.seconds(1), easing='linear'}
      end
      local shaped = name == 'fireworks' or name == 'confetti_burst'
      if shaped then
        assert(defaults.shape == false)
        assert(effect {shape=false}.params.shape == false)
        assert(effect {shape=outline}.params.shape == outline)
        assert(not pcall(effect, {shape=true}))
        assert(not pcall(effect, {shape='M0 0 L20 20'}))
        assert(not pcall(effect, {shape=Layercake.path():move_to(0, 0)}))
        assert(not pcall(effect, {shape=Layercake.state.tween {from=0, to=1, duration=Layercake.seconds(1)}}))
        options.shape = name == 'fireworks' and attachedGroup or detachedGroup
      else
        assert(not pcall(effect, {shape=outline}))
      end
      local group = scene:group {width=64, height=64, effects={effect(options)}}
      group:rectangle {width=64, height=64, fill='#267E8D'}
      if shaped then
        group:set_effect_params(1, {shape=false})
        assert(group.props.effects[1].params.shape == false)
        group:set_effect_params(1, {shape=options.shape})
      end
      group:set_effect_params(1, {center_y=0.6})
    end
  end,
}
