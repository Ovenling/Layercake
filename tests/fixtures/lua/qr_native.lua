return Layercake.composition{
  setup=function(scene)
    for i,length in ipairs{17,32,53,78} do
      local qr=Layercake.components.qr_code(scene,{
        x=(i-1)*260,width=240,value=string.rep(string.char(64+i),length),
        quiet_zone=4,color="#123456",background="#fefefe",
      })
      assert(#qr.root.children==2)
      assert(qr.parts.surface.type=="Rectangle")
      assert(qr.parts.path.type=="Path")
      assert(qr.parts.modules[1]==qr.parts.path and #qr.parts.modules==1)
      assert(type(qr.parts.path.props.data)=="userdata")
    end
    assert(not pcall(Layercake.components.qr_code,scene,{value=string.rep("x",79)}))
    assert(not pcall(Layercake.components.qr_code,scene,{value=string.rep("é",40)}))
    assert(not pcall(Layercake.components.qr_code,scene,{value=42}))
    assert(not pcall(Layercake.components.qr_code,scene,{quiet_zone=-1}))
  end
}
