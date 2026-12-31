-- Exercise cold setup and per-word setters in the same frame, with the
-- retained text branch nested in an ordinary snapshot tree.
local count = 3334
local wall = Layercake.composition {
  incremental = true,
  setup = function(scene)
    local nodes, widths = {}, {}
    local font = {width=1280, font_family='monospace', font_size=13, font_weight=500, wrap='none'}
    for i=1,count do
      local text = string.format('%02d', i % 10)
      widths[text] = widths[text] or Layercake.text.measure_text(text, font).width
      nodes[i] = scene:text {
        id='word-'..i, text=text, x=((i-1)%62)*20, y=((i-1)//62)*13,
        width=widths[text]+2, height=19.5, font_family=font.font_family,
        font_size=13, font_weight=500, font_style='normal', letter_spacing=0,
        color='#ece8e1', wrap='none', opacity=0,
      }
    end
    return function(ctx)
      local visible = math.floor(count * (ctx.frame-2400) / 42)
      for i,node in ipairs(nodes) do
        node:set {color=(i+ctx.frame)%3==0 and '#fb6a22' or '#6b665f'}
        node:set {opacity=i<=visible and 1 or 0}
      end
    end
  end,
}

return {
  width=1280, height=720, fps=60, duration_in_frames=2500,
  render=function(frame, props, format)
    local branch = wall.render(frame, props, format)
    return {type='Scene', children={{type='Group', props={x=frame}, children={branch}}}}
  end,
}
