return Layercake.composition {
  setup=function(scene)
    local C=Layercake.components
    local colored=C.qr_code(scene,{value='hello',foreground='#143c52',
      border_color='#acbcc4',border_width=2,border_radius=12})
    assert(colored.parts.path.props.fill=='#143c52','QR foreground option was ignored')
    assert(colored.parts.surface.props.stroke=='#acbcc4' and
      colored.parts.surface.props.radius==12,'QR outer border option was ignored')
    for _,opts in ipairs{{cell_shape='unknown'},{cell_gap=-1},
      {cell_rounding=math.huge},{rounding_mode='unknown'},{center_size=0/0}} do
      assert(not pcall(C.qr_code,scene,opts),'invalid QR styles must fail before rendering')
    end
  end,
}
