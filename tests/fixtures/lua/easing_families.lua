local easing = Layercake.animation.easing
local function close(a,b)
  assert(math.abs(a-b)<1e-10, tostring(a)..' ~= '..tostring(b))
end
local families={'quad','cubic','quart','quint','sine','circ','expo','back','elastic','bounce'}
local count=0
for _ in pairs(easing) do count=count+1 end
assert(count==32)
for _,family in ipairs(families) do
  local into,out,both=easing['in_'..family],easing['out_'..family],easing['in_out_'..family]
  assert(type(into)=='function' and type(out)=='function' and type(both)=='function')
  for _,fn in ipairs({into,out,both}) do close(fn(0),0);close(fn(1),1) end
  close(both(.5),.5)
  for i=0,100 do
    local t=i/100
    close(out(t),1-into(1-t))
    close(both(t),1-both(1-t))
    for _,fn in ipairs({into,out,both}) do
      local value=fn(t)
      assert(value==value and math.abs(value)<math.huge)
      if family~='back' and family~='elastic' then assert(value>=-1e-12 and value<=1+1e-12) end
    end
  end
end
-- Independent reference samples catch mislabeled families and wrong exponents.
local samples={
  in_quart=.00390625,in_quint=.0009765625,in_circ=.031754163448145745,
  in_expo=.005524271728019903,in_back=-.0641365625,
  in_elastic=-.005524271728019903,in_bounce=.02734375,
  in_out_quart=.03125,in_out_quint=.015625,in_out_circ=.0669872981077807,
  in_out_expo=.015625,in_out_back=-.09968184375,
  in_out_elastic=.011969444423734,in_out_bounce=.1171875,
  out_bounce=.47265625,
}
for name,value in pairs(samples) do close(easing[name](.25),value) end
assert(easing.out_back(.75)>1 and easing.out_elastic(.15)>1)
assert(easing.out_bounce(.4)>easing.out_bounce(.5))
return Layercake.composition {
  width=32,height=32,fps=60,duration_in_frames=120,
  setup=function(scene)
    local values={}
    for name,expected in pairs(samples) do
      local value=Layercake.state.tween {
        from=0,to=1,duration=Layercake.seconds(1),easing=name,
      }
      values[name]=value
      scene:rectangle {x=value,width=1,height=1}
      -- Exercise the shared native string resolver as well as direct functions.
      close(Layercake.animation.ease(.25,0,1,name),expected)
    end
    return function(ctx)
      if ctx.frame==15 then
        for name,expected in pairs(samples) do close(values[name]:get(),expected) end
      end
    end
  end,
}
