local clock = Layercake.bg.clock_tower
local live = clock {time=true, speed=0, seed=31}
local now = {hour=23, min=59, sec=59}
-- Change the wall clock without sleeping or depending on a particular timezone.
os.date = function(format)
  assert(format=="*t")
  return now
end

return Layercake.composition {
  width=320, height=180, fps=60, duration_in_frames=60,
  setup=function(scene)
    for _,bad in ipairs{"24:00", "7:60", "8:55:61", "9:1", "noon", -2, 86400, {}} do
      assert(not pcall(clock, {time=bad}))
    end
    local tower=scene:shader {width=320, height=180, source=live}
    return function(ctx)
      if ctx.frame==1 then
        now = {hour=0, min=0, sec=1}
      elseif ctx.frame==2 then
        tower:set_params {time="9:15:30"}
      elseif ctx.frame==3 then
        tower:set_params {time=true}
        assert(not pcall(function() tower:set_params {time="25:00"} end))
      elseif ctx.frame==4 then
        now = {hour=15, min=45, sec=0}
      elseif ctx.frame==5 then
        tower:set_params {time=false}
      end
    end
  end,
}
