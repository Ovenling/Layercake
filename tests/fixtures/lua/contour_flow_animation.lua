return Layercake.composition {
  width=256,height=224,fps=30,duration_in_frames=12,
  inputs={
    shader=Layercake.inputs.enum {choices={'frayed_fabric','money_flow','police_tape','shoreline','arc_weld','chase_lights','chain_drive','contour_sonar','sand_erosion'},default='money_flow'},
    moving=Layercake.inputs.boolean {default=true},
  },
  setup=function(scene,p)
    local function change(a,b)
      if not p.moving then return a end
      return Layercake.state.tween {from=a,to=b,at=Layercake.seconds(0),
        duration=Layercake.seconds(11/30),easing='linear'}
    end
    local art=scene:group {x=16,y=16,width=224,height=192,
      effects={Layercake.fx[p.shader] {width=22,speed=.7,phase=.23}}}
    art:rectangle {x=change(20,105),y=38,width=change(70,95),height=78,
      radius=change(1,24),fill='#467b91'}
    art:ellipse {x=154,y=125,width=34,height=34,fill='#ed9c7a',opacity=.35}
  end,
}
