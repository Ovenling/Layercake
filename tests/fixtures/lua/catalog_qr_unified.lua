local M,C=Layercake --[[@as Layercake.FixtureApi]],Layercake.components
return M.composition{
 inputs={case=M.inputs.enum{choices={'native','images'},default='native'}},
 setup=function(scene,inputs)
  if inputs.case=='native' then
   for _,shape in ipairs{'rounded','circle','diamond','triangle','hexagon','star','path'} do
    local opts={value='hello',width=290,cell_shape=shape,cell_path='M0 0 L1 0 L.5 1 Z',cell_gap=1}
    local qr=C.qr_code(scene,opts)
    local expected=M._qr_path('hello',290,4,{cell_shape=shape,cell_path=opts.cell_path,cell_gap=1})
    assert(math.abs(qr.parts.path.props.data:length()-expected:length())<.01,
      'native QR styles still exempt control cells: '..shape)
   end
  elseif inputs.case=='images' then
   local qr=C.qr_code(scene,{value='hello',width=290,cell_image='../presentation/blue.png'})
   local matrix=M._qr_matrix('hello')
   local count=0
   for _,row in ipairs(matrix.cells) do local _,n=row:gsub('1','');count=count+n end
   assert(#qr.parts.cells==count,'image styling does not cover all dark QR modules')
   assert(qr.parts.path.props.data:length()==0,'image styling leaves square control cells underneath')
  end
 end}
