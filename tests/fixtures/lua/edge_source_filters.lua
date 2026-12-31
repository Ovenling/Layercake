local names={'growing_vines','burning_fire','smoke','lightning'}
return Layercake.composition {
  width=256,height=224,fps=30,duration_in_frames=90,
  setup=function(scene)
    local amount=Layercake.state.tween {from=0,to=1,duration=Layercake.seconds(2)}
    for _,name in ipairs(names) do
      assert(type(Layercake.fx[name])=='function','Missing edge filter: '..name)
      assert(Layercake.bg[name]==nil)
      if name=='burning_fire' or name=='smoke' then
        for _,key in ipairs {'gust','gust_frequency','gust_duration'} do
          assert(pcall(Layercake.fx[name],{[key]=1}),'Missing wind control: '..name..'.'..key)
          for _,value in ipairs {false,'windy',math.huge,0/0} do
            assert(not pcall(Layercake.fx[name],{[key]=value}))
          end
        end
      end
      if name=='lightning' then
        assert(Layercake.fx.lightning().params.envelope==0,'Lightning must default to the existing burst mode')
        for _,value in ipairs {false,'continuous',math.huge} do
          assert(not pcall(Layercake.fx.lightning,{envelope=value}))
        end
      end
      for _,params in ipairs {{unknown=1},{amount=false},{phase=math.huge},{amount=0/0},{color={1,0,math.huge}}} do
        assert(not pcall(Layercake.fx[name],params))
      end
      local params={amount=amount,phase=amount,speed=0}
      if name=='lightning' then params.envelope=amount end
      if name=='burning_fire' or name=='smoke' then
        params.gust=amount
        params.gust_frequency=amount
        params.gust_duration=amount
      end
      if name=='growing_vines' then params.growth=amount end
      local node=scene:group {width=160,height=144,effects={Layercake.fx[name](params)}}
      node:rectangle {x=20,y=20,width=100,height=90,fill='#267E8D'}
      node:set_effect_params(1,{speed=.2})
      node:set_effect_params(1,{phase=amount})
      assert(not pcall(function() node:set_effect_params(1,{phase='invalid'}) end))
    end
    assert(type(Layercake.transitions.smoke)=='function')
    assert(type(Layercake.transitions.lightning)=='function')
  end,
}
