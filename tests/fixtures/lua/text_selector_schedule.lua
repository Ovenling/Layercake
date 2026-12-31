local lc = Layercake
return lc.composition {
  width = 600, height = 300, fps = 60, duration_in_frames = 240,
  inputs = {
    form = lc.inputs.enum {choices = {'list','dense','keyed','repeated','subframe','empty',
      'negative','fractional_key','named_key','empty_times','conflict','bad_time','unsorted','replace','unset',
      'reject_replacement'}, default = 'list'},
    scoped = lc.inputs.boolean {default = false},
  },
  setup = function(scene, props)
    local schedules = {
      list = {.4, 1.05, 1.6, 1.9, 2.1, 2.5, 2.9, 3.1},
      dense = {[1]=.4, [2]=1.05, [3]=1.6, [4]=1.9, [5]=2.1, [6]=2.5, [7]=2.9, [8]=3.1},
      keyed = {[0]=1.9, [3]=1.6, [1]=.4, [2]=1.05},
      repeated = {[0]={1.9,3.1}, [1]={.4,2.1}, [2]={1.05,2.5}, [3]={1.6,2.9}},
      subframe = {[0]=3.1, [1]=.4, [2]=.501, [3]=.509},
      empty = {}, negative = {-.1}, fractional_key = {[1.5]=.4},
      named_key = {word=.4}, empty_times = {[1]={}},
      conflict = {[1]={.4}, [2]={.4}}, bad_time = {[1]={'oops'}},
      unsorted = {1.05,.4},
    }
    local function build(host)
      local node = host:text {
        x = 80, y = 80, width = 440, height = 100,
        text = 'Red longer end', font_size = 40, color = '#ffffff',
        selector = schedules[props.form] or schedules.list,
        animate_background_color = '#ff0000',
        selector_background_transition = 'move', selector_background_duration = .2,
      }
      if props.form == 'replace' then node:set {selector = 2} end
      if props.form == 'unset' then node:unset('selector') end
      if props.form == 'reject_replacement' then
        local accepted = pcall(function() node:set {selector = {-.1}} end)
        assert(not accepted, 'Invalid selector replacement must fail')
      end
    end
    if props.scoped then
      scene:sequence {start = .3, duration = 3.7, setup = build}
    else build(scene) end
  end,
}
