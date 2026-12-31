local names={'marker_outline','frayed_fabric','shoreline','arc_weld','chase_lights','chain_drive','contour_sonar','sand_erosion','water_stream','money_flow','lava_stream','sketched_border','god_rays','speed_lines','glitch_border','police_tape','neon_tube','growing_vines','burning_fire','smoke','lightning','candy_stripes','braided_stream','voxel_relief','speed_boost','respawn_dither','neural_paths','tensor_planes','op_checker','chromatic_rings','microchip','fiber_optics','logic_gates','spell_circle','dragon_embers','steam_veil','knife_cuts','luggage_tags','heartbeat','sonogram','handheld','damage_flash','binary_stream','syntax_highlight','byte_blocks','data_packets','flag_wave','page_curl','cushion','triangular_facets','hex_relief','wood_rings','crosshatch','scratchboard','plotter_paths','constellation','pinwheel_tiles','flip_discs','aperture_tiles','lcd_cells','zipper_rows','polar_twist','brushed_steel','mosaic_grout','chain_mail',
  'carbon_fiber','herringbone','stipple',
  'line_wave','rosette_tiles','ascii_mono',
  'jelly','bevel_light','edge_current','rain_lens','heat_haze',
  'engraving','sequin_flip','cracked_glaze','liquid_chrome','oil_slick',
  'caustic_light','ripple_lens','glass_tiles','led_matrix','embroidered_stitch',
  'vinyl_groove','cmyk_press','pin_art','sliding_tiles','wave_ribbons',
  'vhs_tracking','lacquer','circuit_trace','cut_crystal','anamorphic_flare',
  'diffraction_spikes','glitter_coat','lenticular_tilt','parallax_relief',
  'radial_slats','polar_wrap','recursive_zoom','spectral_echo',
  'halation','crt_display','laser_raster','pencil_wobble',
  'ascii_mosaic','liquid_warp',
  'dot_orbit',
  'chromatic_breath','focus_orbit','spherical_wrap','cylindrical_wrap',
  'glass_orb','xray_scan','blueprint_scan','cyanotype',
  'echo_zoom','echo_rotate','radar_sweep','signal_blocks',
  'seven_segment','glyph_rain','shape_mosaic',
  'terrazzo','cross_stitch','basket_weave','linocut','newsprint','stained_glass',
  'kaleidoscope','accordion','magnifying_glass','slit_stretch','broken_mirror','paper_shred'}
return Layercake.composition {
  width=256,height=224,fps=60,duration_in_frames=120,
  inputs={
    shader=Layercake.inputs.enum {choices=names,default='jelly'},
    source=Layercake.inputs.string {default='../images/filter_source.png'},
    kind=Layercake.inputs.enum {choices={'image','text','shape'},default='image'},
    amount=Layercake.inputs.number {default=1}, phase=Layercake.inputs.number {default=.13},
    speed=Layercake.inputs.number {default=.2}, time_offset=Layercake.inputs.number {default=0},
    source_inset=Layercake.inputs.number {default=0},
    offset_x=Layercake.inputs.number {default=0}, offset_y=Layercake.inputs.number {default=0},
    opacity=Layercake.inputs.number {default=1}, width=Layercake.inputs.number {default=160},
    height=Layercake.inputs.number {default=144}, control=Layercake.inputs.string {default=''},
    value=Layercake.inputs.number {default=0},
    control2=Layercake.inputs.string {default=''}, value2=Layercake.inputs.number {default=0},
    control3=Layercake.inputs.string {default=''}, value3=Layercake.inputs.number {default=0},
    control4=Layercake.inputs.string {default=''}, value4=Layercake.inputs.number {default=0},
    control5=Layercake.inputs.string {default=''}, value5=Layercake.inputs.number {default=0},
    control6=Layercake.inputs.string {default=''}, value6=Layercake.inputs.number {default=0},
    control7=Layercake.inputs.string {default=''}, value7=Layercake.inputs.number {default=0},
    color_param=Layercake.inputs.string {default='color'},color_value=Layercake.inputs.string {default=''},
    vector_color=Layercake.inputs.boolean {default=false},
    bypass=Layercake.inputs.boolean {default=false}, empty=Layercake.inputs.boolean {default=false},
    direct=Layercake.inputs.boolean {default=false}, stack=Layercake.inputs.boolean {default=false},
    reference=Layercake.inputs.boolean {default=false},
  },
  setup=function(scene,p)
    local params={amount=p.amount,phase=p.phase,speed=p.speed,time_offset=p.time_offset}
    if p.control~='' then params[p.control]=p.value end
    if p.control2~='' then params[p.control2]=p.value2 end
    if p.control3~='' then params[p.control3]=p.value3 end
    if p.control4~='' then params[p.control4]=p.value4 end
    if p.control5~='' then params[p.control5]=p.value5 end
    if p.control6~='' then params[p.control6]=p.value6 end
    if p.control7~='' then params[p.control7]=p.value7 end
    if p.color_value~='' then params[p.color_param]=p.vector_color and {1,39/255,106/255} or p.color_value end
    local effects=p.bypass and {} or {Layercake.fx[p.shader](params)}
    local parent=scene:group {x=16+p.offset_x,y=16+p.offset_y,width=p.width,height=p.height,opacity=p.opacity}
    local extra=Layercake.fx.fluted_glass {rib_width=14,refraction=.7,highlight=.5,phase=.3}
    if p.stack and not p.reference then effects[#effects+1]=extra end
    if p.stack and p.reference then
      parent=parent:group {width=p.width,height=p.height,effects={extra}}
    end
    local node=parent:group {width=p.width,height=p.height,effects=p.direct and {} or effects}
    if not p.empty then
      local attrs={x=p.source_inset,y=p.source_inset,width=p.width-2*p.source_inset,
        height=p.height-2*p.source_inset,effects=p.direct and effects or {}}
      if p.kind=='image' then attrs.src=p.source;node:image(attrs)
      elseif p.kind=='text' then
        attrs.text='Aa';attrs.font_size=72;attrs.font_family='sans-serif';attrs.font_weight=700
        attrs.color='#ff9a78';node:text(attrs)
      else attrs.fill='#68c7ba';attrs.radius=24;node:rectangle(attrs) end
    end
    scene:rectangle {y=208,width=256,height=16,fill='#427F99'}
  end,
}
