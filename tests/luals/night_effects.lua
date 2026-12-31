local M = Layercake

return M.composition {
  setup = function(scene)
    local speed = M.state(.5)
    local city_options = scene.add:neon_city {}
    local city = scene.add:neon_city {
      speed = speed,
      children = {M.add:text {ref = 'sign', text = 'Midnight'}},
    }
    local width = city.layout.width
    local front = city.parts.buildings[1].face
    local sign = city.children.sign
    local patch = city:set_state {speed = speed}
    local bad_speed = scene.add:neon_city {speed = 'fast'}
    local bad_patch = city:set_state {speed = false}
    local bad_layout = city.layout.count
    local bad_part = city.parts.buildings[1].roof

    local relay = scene:caption_relay {chunks = {'After hours'}}
    local baseline = relay.layout.baseline
    local chunk = relay.parts.chunks[1]
    local phosphor = scene.add:phosphor_title {}
    local rows = phosphor.layout.rows
    local ink = phosphor.parts.ink
    local lamps = scene.add:heart_lamps {}
    local lens = lamps.parts.lamps[1].lens
    local panel = scene.add:dashed_outline {
      children = {M.add:battery_indicator {ref = 'battery', charge = speed}},
    }
    local readout = panel.children.battery.parts.value
    local spiral = scene.add:spiral_text {text = 'LIGHTS'}
    local glyph = spiral.parts.glyphs[1].ink
    local path_length = spiral.layout.path_length
    local title = scene:text_entrance {
      text = 'Welcome', style = M.text_entrance.outline_resolve {travel = 1},
    }
    local font_size = title.font_size
    local bad_style_option = M.text_entrance.outline_resolve {travel = true}
  end,
}
