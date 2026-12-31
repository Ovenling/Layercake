return Layercake.composition {
  width=64, height=64, fps=10, duration_in_frames=100,
  setup=function(scene)
    local count=Layercake.state(2)
    local label=Layercake.state('é')
    local record=Layercake.state {position={x=10}, color={1,2,3}, value=7, sample=8, get=9}
    local text='Count: '..count..'!'
    local square=count^2
    local reversePower=2^count
    local modulo=count%3
    local reverseModulo=17%count
    local quotient=count//3
    local reverseQuotient=17//count
    local length=#label
    local listLength=#record.color
    local x=record.position.x
    local red=record.color[1]
    local storedValue=record.value
    local storedSample=record.sample
    local reserved=record:map(function(v) return v.get end)
    assert(length()==2) -- Lua string lengths count bytes.
    assert(count()==2 and tostring(count)=='2')
    assert(count {4,at=Layercake.seconds(1)}==count)
    assert(count:set {2,at=Layercake.seconds(0)}==count)
    assert(count()==2) -- Setup reads the initial value, not a scheduled event.
    assert(not pcall(function() count(nil) end))
    assert(not pcall(function() count(1,2) end))
    assert(not pcall(function() square(1) end))
    assert(not pcall(function() x(1) end))
    assert(not pcall(function() count.x() end))
    assert(record.missing()==nil)
    local boolean=Layercake.state(false)
    assert(boolean()==false and tostring(boolean)=='false')
    boolean {true,at=0};assert(boolean()==false)
    for frame=0,100 do
      local n=frame+2
      count:set {n,at=Layercake.seconds(frame/10)}
      label:set {string.rep('x',n),at=Layercake.seconds(frame/10)}
      record:set {value={position={x=n},color={n,2},value=n+1,sample=n+2,get=n+3},
        at=Layercake.seconds(frame/10)}
    end
    local node=scene:text {text=text, width=square, height=listLength}
    local stage=scene:sequence {start=2,duration=4}
    local seconds=Layercake.state.time()
    local position=Layercake.state.derived(function() return {x=seconds()} end)
    stage:rectangle {width=position.x^2,height=10}
    stage:on_frame(function(ctx)
      assert((position.x^2)()==ctx.global_time^2)
    end)
    return function(ctx)
      local n=ctx.frame+2
      collectgarbage('collect') -- Retained bindings must retain their state storage.
      assert(text()=='Count: '..n..'!')
      assert(square()==n^2 and reversePower()==2^n)
      assert(modulo()==n%3 and reverseModulo()==17%n)
      assert(quotient()==n//3 and reverseQuotient()==17//n)
      assert(length()==n and listLength()==2)
      assert(x()==n and red()==n)
      assert(storedValue()==n+1 and storedSample()==n+2 and reserved()==n+3)
      assert(tostring(count)==tostring(n))
    end
  end,
}
