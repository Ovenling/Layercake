local M,C=Layercake --[[@as Layercake.FixtureApi]],Layercake.components
local function near(a,b,label)assert(math.abs(a-b)<.001,label)end
return M.composition{
 inputs={case=M.inputs.enum{choices={'ecc','logo','images','limits'},default='ecc'}},
 setup=function(scene,inputs)
  local value='https://layercake.test'
  if inputs.case=='ecc' then
   local expected={L=25,M=25,Q=29,H=29}
   for _,level in ipairs{'L','M','Q','H'} do
    local matrix=M._qr_matrix(value,level)
    assert(matrix.error_correction==level,'QR error-correction level ignored')
    assert(matrix.size==expected[level],'QR correction selected wrong version')
    assert(M._qr_matrix(string.rep('x',78),level).size>=33,'higher correction loses supported payload capacity')
   end
   local plain=C.qr_code(scene,{value=value})
   assert(plain.error_correction=='L','plain QR correction default changed')
   local high=C.qr_code(scene,{value=value,error_correction='H'})
   assert(high.error_correction=='H' and high.version==3,'explicit high correction ignored')
  elseif inputs.case=='logo' then
   local logo=C.qr_code(scene,{value='hello',width=290,center_image='logo.png',center_size=40,center_padding=2,cell_rounding=3})
   assert(logo.error_correction=='H','logo QR must default to high correction')
   assert(logo.version==2,'logo clearance must avoid the version-one format corner')
   local box=logo.parts.center_surface.props
   near(box.x,13*290/33,'logo clearance not on module boundary')
   near(box.y,13*290/33,'logo clearance not on module boundary vertically')
   near(box.width,7*290/33,'logo clearance cuts through modules')
   near(box.height,7*290/33,'logo clearance cuts through rows')
   near(logo.parts.center_image.props.x,125,'image must remain centered')
   local bordered=C.qr_code(scene,{value='hello',width=290,center_image='logo.png',center_size=40,
     center_padding=2,cell_rounding=3,cell_border_color='#123456',cell_border_width=4,center_radius=8})
   assert(bordered.parts.path.props.stroke==nil and bordered.parts.path.props['stroke-width']==0,
     'logo QR must not apply an unclipped cell stroke')
   assert(bordered.parts.cell_border.props.fill=='#123456' and type(bordered.parts.cell_border.props.data)=='userdata',
     'logo cell border must use clipped filled geometry')
   local matrix=M._qr_matrix('hello','H',logo.version)
   local area=assert(logo.center_bounds,'logo clearance is missing')
   for y=area.module_y+1,area.module_y+area.modules do
    for x=area.module_x+1,area.module_x+area.modules do
     assert(matrix.functions[y]:sub(x,x)=='0','logo removes functional patterns')
    end
   end
   local dense=C.qr_code(scene,{value=string.rep('x',78),width=480,center_image='logo.png',center_size=32})
   assert(dense.version>8,'logo overlaps central alignment pattern of dense symbol')
   local m=M._qr_matrix(string.rep('x',78),'H',dense.version)
   local a=assert(dense.center_bounds,'dense logo clearance is missing')
   for y=a.module_y+1,a.module_y+a.modules do for x=a.module_x+1,a.module_x+a.modules do
    assert(m.functions[y]:sub(x,x)=='0','dense logo obscures a functional module')
   end end
   local fractional=C.qr_code(scene,{value=value,width=281,quiet_zone=4.5,center_image='logo.png',center_size=30})
   local f=assert(fractional.center_bounds,'fractional logo clearance is missing')
   near((f.x/ fractional.module_size)-4.5,f.module_x,'fractional quiet zone moves clearance off grid')
  elseif inputs.case=='images' then
   local qr=C.qr_code(scene,{value='hello',width=290,cell_image='cell.png',center_image='logo.png',center_size=40,center_padding=2})
   local m=M._qr_matrix('hello','H',qr.version);local a=assert(qr.center_bounds,'image logo clearance is missing');local count=0
   for y,row in ipairs(m.cells) do for x=1,m.size do
    local hidden=x-1>=a.module_x and x-1<a.module_x+a.modules and y-1>=a.module_y and y-1<a.module_y+a.modules
    if row:sub(x,x)=='1' and not hidden then count=count+1 end
   end end
   assert(#qr.parts.cells==count,'image modules remain under logo clearance')
   for _,cell in ipairs(qr.parts.cells) do
    local p=cell.props
    assert(p.x+p.width<=a.x+.001 or p.x>=a.x+a.width-.001 or p.y+p.height<=a.y+.001 or p.y>=a.y+a.height-.001,'logo cuts an image cell')
   end
  elseif inputs.case=='limits' then
   for _,level in ipairs{'bad','h',false,42} do assert(not pcall(C.qr_code,scene,{error_correction=level}),'invalid QR correction accepted') end
   assert(not pcall(C.qr_code,scene,{width=290,center_image='logo.png',center_size=280}),'logo clearance may cover functional patterns')
   assert(not pcall(C.qr_code,scene,{width=0,center_image='logo.png',center_size=0,center_padding=0}),'zero-width logo QR accepted')
  end
 end}
