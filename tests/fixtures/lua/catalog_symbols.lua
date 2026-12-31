-- These checks catch silent unknown-icon fallbacks, ignored QR styles and
-- inconsistent styling between data and control modules.
return Layercake.composition {
  setup=function(scene)
    local C=Layercake.components
    local gear=C.icon(scene,{symbol='settings',color='#43aa88'})
    assert(gear.parts.path and type(gear.parts.path.props.data)=='userdata',
      'icons must resolve to actual bundled Lucide native paths')
    assert(gear.parts.path.props.stroke=='#43aa88','icon tint was ignored')
    for _,name in ipairs{'accessibility','printer-3d','file-code-corner','heart-handshake',
      'x','file-text','settings','chevron-right','arrow-right','triangle-alert','dot','circle-question-mark','house'} do
      local icon=C.icon(scene,{symbol=name,width=32,stroke_width=1.5})
      assert(icon.parts.path.props['stroke-width']==1.5,'icon stroke width was ignored')
      assert(type(icon.parts.path.props.data)=='userdata','missing native Lucide path: '..name)
    end
    local ok,err=pcall(C.icon,scene,{symbol='definitely-not-an-icon'})
    assert(not ok and tostring(err):find('Unknown Lucide icon',1,true),
      'unknown icon names must fail instead of becoming a dot')
    assert(not pcall(C.icon,scene,{symbol='../check'}),'icon traversal names must fail')
    local plain=C.qr_code(scene,{value='hello',width=290})
    assert(type(plain.parts.path.props.data)=='userdata' and #plain.parts.modules==1,
      'default QR must stay one prepared native path')
    local matrix=(Layercake --[[@as Layercake.FixtureApi]])._qr_matrix('hello')
    assert(matrix.size==21 and matrix.cells[1]:sub(1,7)=='1111111' and
      matrix.cells[2]:sub(1,8)=='10000010' and matrix.cells[4]:sub(1,8)=='10111010',
      'QR finder matrix does not match the standard seven-module finder')
    assert(matrix.functions[1]:sub(1,8)=='11111111',
      'QR functional regions must include finder separator modules')
    for _,shape in ipairs{'square','rounded','circle','diamond'} do
      local q=C.qr_code(scene,{value='hello',width=290,foreground='#143c52',
        background='#f8fafc',cell_shape=shape,cell_rounding=2,cell_gap=1,
        cell_border_color='#143c52',cell_border_width=.1,border_color='#acbcc4',
        border_width=2,border_radius=12})
      assert(q.parts.path.props.fill=='#143c52','QR foreground was ignored')
      assert(q.parts.surface.props.fill=='#f8fafc' and
        q.parts.surface.props.stroke=='#acbcc4' and q.parts.surface.props.radius==12,
        'QR surface style was ignored')
      assert(type(q.parts.path.props.data)=='userdata','QR style lost prepared paths')
    end
    C.qr_code(scene,{value='hello',width=290,cell_rounding=2,rounding_mode='continuous'})
    C.qr_code(scene,{value='hello',cell_shape='path',cell_path='M0 0 L1 0 L.5 1 Z',
      cell_viewbox={x=0,y=0,width=1,height=1}})
    local image=C.qr_code(scene,{value='hello',cell_shape='image',
      cell_image='../presentation/blue.png',cell_gap=.5})
    assert(#image.parts.cells>0 and image.parts.cells[1].type=='Image',
      'custom cell image must render the shared asset once per data module')
    assert(image.parts.path.type=='Path','custom image must retain its prepared path handle')
    local logo=C.qr_code(scene,{value='hello',width=290,
      center_image='../presentation/blue.png',center_size=20,
      center_padding=2,center_background='#ffffff'})
    assert(logo.parts.center_image.type=='Image' and logo.parts.center_image.props.x==135 and
      logo.parts.center_surface.props.x==130 and logo.parts.center_surface.props.width==30,
      'center image must be centered inside whole-cell clearance')
    for _,opts in ipairs{
      {cell_shape='unknown'},{cell_gap=-1},{cell_gap=math.huge},{cell_rounding=0/0},
      {rounding_mode='unknown'},{cell_shape='path'},{cell_shape='image'},
      {center_image='x',center_size=math.huge},{border_width=-1},
      {cell_viewbox={width=0,height=1},cell_shape='path',cell_path='M0 0 L1 1'},
    } do
      assert(not pcall(C.qr_code,scene,opts),'invalid QR style must be rejected')
    end
    assert(pcall(C.qr_code,scene,{value=string.rep('x',78)}),'styles cannot lower existing QR capacity')
    assert(not pcall(C.qr_code,scene,{value=string.rep('x',79)}),'QR byte capacity must be enforced')
  end,
}
