local lc = Layercake
return lc.composition {width = 600, height = 400, fps = 60, duration_in_frames = 96,
  inputs = {
    kind = lc.inputs.enum {choices = {'joined','empty','blank','wrap','alpha','square','large','units','reactive','effect','ink','small_step','small_default','selector','highlight','highlight_timeline','highlight_sequence','highlight_retained','highlight_effect','highlight_schedule','highlight_schedule_sequence','highlight_list'}, default = 'joined'},
    highlight_mode = lc.inputs.enum {choices = {'base','range','soft','default_unit','square','radius8','tight','padded','translucent','overlap','fade','fade_overlap','fade_overlap_narrow','move','fade_clear','move_clear','empty','layers','opacity','wrap','instant','interrupted'}, default = 'base'},
    selected = lc.inputs.number {default = 1, min = 0, max = 100},
    transition = lc.inputs.enum {choices = {'fade','move'}, default = 'fade'},
    align = lc.inputs.enum {choices = {'left','center','right'}, default = 'center'},
    radius = lc.inputs.number {default = 16, min = 0, max = 1000},
    selector_mode = lc.inputs.enum {choices = {'half','soft','offset','reverse','default','full','second','clear','shorthand','unset'}, default = 'half'},
  },
  setup = function(scene, props)
    local kind = props.kind or 'joined'
    if kind:find('highlight', 1, true) == 1 then
      local mode = props.highlight_mode or 'base'
      local function create(stage)
        local selection = props.selected or 1
        local overlap = mode == 'fade_overlap' or mode == 'fade_overlap_narrow'
        if kind == 'highlight_timeline' or kind == 'highlight_sequence' then
          selection = lc.state(1)
          selection:set {value = 2, at = lc.seconds(.5)}
          if mode == 'interrupted' then selection:set {value = 1, at = lc.seconds(.6)} end
          selection:set {value = 0, at = lc.seconds(1.2)}
        end
        if kind == 'highlight_schedule' or kind == 'highlight_schedule_sequence' then
          selection = {[1] = mode == 'interrupted' and {0,.6} or {0}, [2] = {.5}, [0] = {1.2}}
        elseif kind == 'highlight_list' then selection = {0,.5,1.2,1.4} end
        local highlight = stage:text {
          x = 80, y = 80, width = 440, height = 240,
          text = mode == 'empty' and ' \n\t' or mode == 'wrap' and 'MM\nWWWWWW' or 'MM WWWWWW',
          font_family = 'DejaVu Sans', font_size = 40, font_weight = 700,
          line_height = 64, text_align = 'left', color = '#00000000',
          selector_unit = 'word', selector = selection, animate_background_color = '#ff0000',
          selector_background_transition = props.transition or 'fade',
          selector_background_duration = mode == 'instant' and 0 or .2,
        }
        if mode == 'soft' then highlight:set {selector_smoothness = 2} end
        if mode == 'default_unit' then highlight:unset('selector_unit') end
        if mode == 'radius8' then highlight:set {animate_background_radius = 8} end
        if mode == 'range' then highlight:unset('selector'); highlight:set {selector_start = 1, selector_end = 2} end
        if mode == 'square' or mode == 'tight' or mode == 'padded' then highlight:set {animate_background_radius = 0} end
        if mode == 'tight' then highlight:set {animate_background_padding_x = 0, animate_background_padding_y = 0} end
        if mode == 'padded' then highlight:set {animate_background_padding_x = 20, animate_background_padding_y = 12} end
        if mode == 'translucent' or mode == 'overlap' or overlap then highlight:set {animate_background_color = '#80ff0000'} end
        if overlap then highlight:set {animate_background_padding_x = mode == 'fade_overlap_narrow' and 8 or 20} end
        if mode == 'overlap' then
          highlight:unset('selector')
          highlight:set {selector_unit = 'character', selector_start = 0, selector_end = 2,
            animate_background_radius = 0, animate_background_padding_x = 20}
        end
        if mode == 'fade' or overlap or mode == 'move' or mode == 'fade_clear' or mode == 'move_clear' then
          highlight:set {selector_background_transition = (mode == 'move' or mode == 'move_clear') and 'move' or 'fade',
            selector_background_samples = {
              {selector = 1, weight = overlap and (1 - selection) or .5},
              {selector = (mode == 'fade_clear' or mode == 'move_clear') and 0 or 2, weight = overlap and selection or .5},
            }}
        end
        if mode == 'layers' then highlight:set {color = '#ffffff', background_color = '#0000ff'} end
        if mode == 'opacity' then highlight:set {opacity = .5, animate_opacity = .25} end
        if kind == 'highlight_effect' then highlight:set {effects = {lc.fx.blur {radius = 2}}} end
        if kind == 'highlight_retained' or kind == 'highlight_effect' then
          return function(ctx)
            highlight:set {selector = ctx.frame == 1 and 0 or ctx.frame >= 2 and 2 or 1,
              animate_background_color = ctx.frame == 4 and '#0000ff' or '#ff0000',
              animate_background_padding_x = ctx.frame >= 3 and 24 or 8,
              animate_background_radius = ctx.frame == 3 and 0 or 8}
          end
        end
      end
      if kind == 'highlight_sequence' or kind == 'highlight_schedule_sequence' then
        scene:sequence {start = .3, duration = 1.3, setup = create}
        return
      end
      return create(scene)
    end
    local text = scene:text {
      x = 80, y = 80, width = 440, height = 240,
      text = kind == 'empty' and ' \n\t' or
        (kind == 'small_step' or kind == 'small_default') and 'line as this\ntext wraps.' or
        kind == 'blank' and 'MMMMMMMM\n\nMMMMMMMM' or
        kind == 'wrap' and 'MMMM MMMM MMMM MMMM' or 'MMMMMMMM\nMM\nMMMMMMMM',
      font_family = 'DejaVu Sans', font_size = 40, font_weight = 700,
      line_height = 64, text_align = props.align or 'center',
      color = kind == 'ink' and '#ffffff' or '#00000000', background_color = kind == 'alpha' and '#80ff0000' or '#ff0000',
      background_padding_x = 16, background_padding_y = 8,
      background_radius = kind == 'square' and 0 or kind == 'large' and 1000 or props.radius,
    }
    if kind == 'small_default' then text:unset('background_radius') end
    if kind == 'wrap' then text:set {width = 160, max_lines = 2} end
    if kind == 'units' then text:set {selector_unit = 'character', animate_opacity = 0.5, opacity = 0.5} end
    if kind == 'selector' then
      local mode = props.selector_mode
      text:set {
        text = 'M\nM\nM\nM', color = '#ffffff', background_color = '#00000000',
        selector_unit = 'word', animate_color = '#ff0000',
        selector = mode == 'shorthand' and 2 or mode == 'clear' and 0 or nil,
        selector_start = mode == 'default' and 2 or (mode == 'second' or mode == 'unset') and 1 or mode == 'reverse' and 3 or 0,
        selector_end = mode ~= 'default' and (mode == 'full' and 4 or
          (mode == 'offset' or mode == 'reverse') and 1 or 2) or nil,
        selector_offset = mode == 'offset' and 5 or 0,
        selector_smoothness = (mode == 'soft' or mode == 'full') and 2 or 0,
      }
    end
    if kind == 'selector' and props.selector_mode == 'unset' then text:set {selector = 4}; text:unset('selector') end
    if kind == 'effect' then text:set {effects = {lc.fx.blur {radius = 4}}} end
    if kind == 'reactive' or kind == 'effect' then
      local widths = lc.state.derived(function(ctx) return kind == 'reactive' and ctx.frame == 2 and 160 or 440 end)
      text:set {width = widths}
      return function(ctx)
        text:set {text = kind == 'reactive' and ctx.frame == 2 and 'MMMM MMMM MMMM MMMM' or 'MMMMMMMM\nMM\nMMMMMMMM',
          font_size = kind == 'reactive' and ctx.frame == 3 and 24 or 40,
          background_color = ctx.frame == 1 and '#00000000' or ctx.frame == 4 and '#0000ff' or '#ff0000',
          background_padding_x = kind == 'effect' and ctx.frame >= 2 and 28 or 16,
          background_padding_y = kind == 'effect' and ctx.frame >= 2 and 24 or 8,
          background_radius = ctx.frame == 3 and 0 or 16}
      end
    end
  end,
}
