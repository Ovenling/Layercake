return Layercake.composition {
  width=760,height=500,fps=60,duration_in_frames=120,
  inputs={detail=Layercake.inputs.number {default=0}},
  setup=function(scene,p)
    local art=scene:group {x=32,y=32,width=680,height=420,
      effects={Layercake.fx.money_flow {width=28,bill_size=32,coin_ratio=0,
        detail=p.detail,shimmer=0,speed=.65,phase=.37,seed=31,color='#309e5c'}}}
    art:rectangle {x=40,y=40,width=600,height=320,fill='#283c50'}
  end,
}
