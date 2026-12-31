local M = Layercake
local fire_effect = M.fx.burning_fire {height=40, gust=.8, gust_frequency=2, gust_duration=.5, color='#ff6600', core_color='#fff8dc'}
local collection_money_flow = M.fx.money_flow {color='#ff276a', width=12}
local collection_lava_stream = M.fx.lava_stream {color='#ff276a', width=10}
local collection_sketched_border = M.fx.sketched_border {color='#ff276a', width=22}
local marker_outline_effect = M.fx.marker_outline {color='#c3317b', width=24, roughness=.7, wobble=.8, speed=2.5}
local collection_god_rays = M.fx.god_rays {color='#ff276a', reach=28}
local collection_speed_lines = M.fx.speed_lines {color='#ff276a', reach=24}
local collection_glitch_border = M.fx.glitch_border {color='#ff276a', width=14}
local collection_police_tape = M.fx.police_tape {color='#ff276a', width=14}
local collection_neon_tube = M.fx.neon_tube {color='#ff276a', width=16}
local edge_water = M.fx.water_stream {width=18, foam=.8, foam_color='#bbffff'}
local smoke_effect = M.fx.smoke {rise=55, gust=1, gust_frequency=2, gust_duration=.5, density=.8, color='#bb66ff'}
local vines_effect = M.fx.growing_vines {growth=.7, leaf_size=10, color='#51a236'}
local lightning_effect = M.fx.lightning {reach=9, branching=.6, envelope=1}
local spiral_transition = M.transitions.golden {duration=.8, edge_smoothness=.3}
local blur_effect = M.fx.blur {radius=2}
local burn_effect = M.fx.film_burn {canvas=true, origin='left'}
local shader_background = M.bg.synthwave {sun_radius=.3}
local graphic_ramp = M.color_ramp {{stop=0,color='#000000'}, {stop=1,color='#ffffff'}}
local generated_graphic = M.graphics.noise {scale=4, ramp=graphic_ramp}
local invalid_blur = M.fx.blur {radius='wide'}
local invalid_effect_name = M.fx.bluur {}
local invalid_burn = M.fx.film_burn {canvas='false'}
local invalid_background = M.bg.synthwave {sun_radius=false}
local invalid_graphic = M.graphics.noise {scale='wide'}
---@type 'golden'
local transition_style = spiral_transition.transition_style
---@type 'wipe'
local invalid_transition_style = spiral_transition.transition_style
---@type number
local transition_duration = spiral_transition.duration
local page_transition = M.transitions.page_curl {curl_radius=.16, corner="top_right"}
local aperture_transition = M.transitions.aperture {blade_count=7, angle=20}
local spatial_transition = M.transitions.shatter {columns=7, rows=4, stagger=.4}
local cube_transition = M.transitions.cube {perspective=.7, direction="up"}
local torn_transition = M.transitions.tear {roughness=.8}
local television_transition = M.transitions.crt {glow=1.2}
local puzzle_transition = M.transitions.jigsaw {columns=5, rows=3, tab_size=.22}
local film_transition = M.transitions.film_strip {border_width=.09}
local fan_transition = M.transitions.pinwheel {frequency=7, angle=15}
local hex_transition = M.transitions.hex_flip {cell_size=.2, stagger=.4}
local roll_transition = M.transitions.roller {curl_radius=.2, direction="up"}
local scan_transition = M.transitions.scanline {glow=1.3}
local ember_transition = M.transitions.burn_away {roughness=.7, glow=1.2}
local radar_transition = M.transitions.radar {angle=35, frequency=6}
local print_transition = M.transitions.halftone {cell_size=.1, stagger=.4}
local flower_transition = M.transitions.petals {frequency=5, center_x=.4}
local jelly_effect = M.fx.jelly {stretch=.2, damping=.4}
local current_effect = M.fx.edge_current {color='#00aaff', pulse_length=.2}
local cracks_effect = M.fx.cracked_glaze {growth=.7, gap=2}
local chrome_effect = M.fx.liquid_chrome {flow=.8, tint='#aaccff'}
local caustic_effect = M.fx.caustic_light {sharpness=.6, color='#77eeff'}
local circuit_effect = M.fx.circuit_trace {width=2, glow=.8}
local print_effect = M.fx.cmyk_press {registration=2, dot_gain=.1}
local flare_effect = M.fx.anamorphic_flare {reach=80, tint='#aaccff'}
local ascii_effect = M.fx.ascii_mosaic {size=16, change=.8}
local halation_effect = M.fx.halation {tint='#ff5522', radius=20}
local sphere_effect = M.fx.spherical_wrap {tilt=25, gloss=.5}
local spell_effect = M.fx.spell_circle {center_x=.3, center_y=.6, rings=4}
local mono_effect = M.fx.ascii_mono {size=16, contrast=1.2, dither=0}
local curl_effect = M.fx.page_curl {curl=.5, backside=.6}
local add = M.add
local three = add.three_d
local camera = three.camera
local saved = camera(three, {ref='camera',position={0,0,600}})
-- Fake code in comments and strings must not create refs.
local fake = "three:mesh {ref='fake',children={}}"
---@param value number
local function require_number(value) return value end
return M.composition {width=640,height=480,duration_in_frames=90,setup=function(scene)
  scene.sfx:success{.2}:success{.4,variant='blip'}:success{.6,variant='piano'}
  scene.sfx:suspense{1}:suspense{2,variant='cinematic'}:suspense{4,variant='harp'}
  local root_child = scene.children[1]
  local animation_stage = scene.add:sequence {duration=3}
  local hierarchies = scene.add:group {children={
    Layercake.add.diagrams:genealogical_tree {ref='family',people={{id='a'}}},
    Layercake.add.diagrams:organization_chart {ref='organization',nodes={{id='a'}}},
    Layercake.add.diagrams:mind_map {ref='mind',nodes={{id='a'},{id='b',parent='a'}}},
    Layercake.add.diagrams:tournament_bracket {ref='bracket',entrants={{id='a'},{id='b'}}},
    Layercake.add.diagrams:database_schema {ref='schema',tables={{id='a',fields={{id='id'}}}}},
    Layercake.add.diagrams:dependency_graph {ref='dependency',nodes={{id='a'}}},
    Layercake.add.diagrams:decision_tree {ref='decision',nodes={{id='a'},{id='b',parent='a'}}},
    Layercake.add.diagrams:fishbone {ref='fish',categories={{id='a',causes={{id='b'}}}}},
  }}
  local inferred_family = hierarchies.children.family
  local inferred_organization = hierarchies.children.organization
  inferred_family:animate(animation_stage, {at=0})
  inferred_organization:animate(animation_stage, {at=0})
  local inferred_mind = hierarchies.children.mind
  local inferred_bracket = hierarchies.children.bracket
  local inferred_schema = hierarchies.children.schema
  local inferred_dependency = hierarchies.children.dependency
  local inferred_decision = hierarchies.children.decision
  local inferred_fish = hierarchies.children.fish
  inferred_mind:collapse(animation_stage,'a')
  inferred_bracket:advance(animation_stage,'r1-m1',{winner='a'})
  inferred_schema:highlight(animation_stage,{'a'})
  inferred_dependency:highlight_dependencies(animation_stage,'a')
  inferred_decision:select_path(animation_stage,{'a','b'})
  inferred_fish:animate(animation_stage)
  local viewport = scene.add.three_d:scene {children={
    saved,
    three:mesh {ref='cube',geometry='box'},
    three:group {ref='nested',children={three:mesh {ref='sphere',geometry='sphere'}}},
  }}
  local inferred_camera = viewport.children.camera
  local inferred_cube = viewport.children.cube
  local nested_mesh = viewport.children.nested.children.sphere
  local numeric_child = viewport.children[1]
  local missing_ref = viewport.children.missing -- expect unknown-field
  inferred_camera:set {position={0,1,600}}
  local wrong_camera = inferred_camera -- control for type checking
  ---@type number
  local wrong_type = wrong_camera
  require_number(inferred_camera) -- expect param-type-mismatch
  local other = scene.add.three_d:scene {children={three:camera {ref='orbit'}}}
  local orbit_camera = other.children.orbit
  local themed = add:with_theme {accent='#abcdef'}
  local card = scene.add:group {children={
    themed:button {ref='button',text='Start'},
    add:group {ref='inner',children={add:text {ref='label',text='Braces: } {'}}},
  }}
  local inferred_button = card.children.button
  local button_face = inferred_button.parts.face
  local missing_button_part = inferred_button.parts.missing
  local nested_text = card.children.inner.children.label
  local panes = scene.add:split_pane {slots={
    left={add:text {ref='left_label'}},right={add:text {ref='right_label'}},
  }}
  local slot_text = panes.parts.left.children.left_label
  local window = scene.add:browser_window {children={add:text {ref='heading'}}}
  local content_text = window.parts.content.children.heading
  local window_header = window.parts.header
  local keyboard = scene.add:keyboard_visualizer {}
  local keyboard_label = keyboard.parts.keys.C.label
  local keyboard_bounds = keyboard.layout.keys.C.bounds
  local keycap = M.components.with_theme({}).keycap(scene, {text='C'})
  keycap:click(scene, {at=.1})
  local tabs = scene.add:tabs {items={'First','Second'}}
  tabs:animate_to(scene, {selected=2})
  local timeline = scene.add.diagrams:timeline {events={'Build'}}
  timeline:animate_to(scene, {index=1, item={label='Render', shape='diamond'}})
  local options = {children={three:mesh {ref='from_options',geometry='box'}}}
  local via_options = viewport.add.three_d:group(options)
  local options_mesh = via_options.children.from_options
  local unusual = scene.add:group {children={add:text {ref='odd-name'}}}
  local unusual_text = unusual.children['odd-name']
  local dynamic_name = tostring(math.random())
  local dynamic = scene.add:group {children={add:text {ref=dynamic_name}}}
  local dynamic_child = dynamic.children[1]
  local changing_options = {children={add:text {ref='old_name'}}}
  changing_options.children = {add:text {ref='new_name'}}
  local changed_options = scene.add:group(changing_options)
  local changed_child = changed_options.children[1]
  local multiline = scene.add:group {children={add:text {ref='line\nbreak'}}}
  local multiline_text = multiline.children['line\nbreak']
  local timed = scene.add:sequence {duration=2,children={add:text {ref='clock'}},setup=function(stage)
    local setup_text = stage.children.clock
  end}
  local timed_world = scene.add.three_d:scene {children={
    three:sequence {duration=2,children={three:mesh {ref='cube'}},setup=function(stage)
      local setup_mesh = stage.children.cube
    end},
  }}
  do
    local Layercake = {add={group=function(_, options) return {children={}} end}}
    local shadowed = Layercake.add:group {children={}}
    local shadow_child = shadowed.children
  end
  local text_factory = add.text
  text_factory = function() return 'shadowed' end
  local reassigned = text_factory()
end}
