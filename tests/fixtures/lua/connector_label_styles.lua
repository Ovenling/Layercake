return Layercake.composition {
  width=640,height=360,fps=30,duration_in_frames=4,
  inputs={kind=Layercake.inputs.enum {choices={'connector','decision','dependency','swimlane','number','board','measurement','sequence'},default='connector'}},
  setup=function(scene,input)
    for mode=0,3 do
      local o={x=20,y=20,width=600,height=320,font_family='DejaVu Sans',
        label_background_color=(mode==1 or mode==2) and '#ff0000' or nil,
        label_background_radius=mode>=2 and 10 or 0}
      local c
      if input.kind=='connector' then
        o.x1,o.y1,o.x2,o.y2,o.label,o.font_size=20,140,560,140,'Connector label',24
        c=scene.add.diagrams:connector(o)
      elseif input.kind=='decision' then
        o.nodes={{id='a',label='Source'},{id='b',label='Target',parent='a',choice='Connector label'}}
        c=scene.add.diagrams:decision_tree(o)
      elseif input.kind=='dependency' then
        o.node_width,o.level_gap=140,220
        o.nodes={{id='a',label='Source'},{id='b',label='Target'}}
        o.edges={{from='a',to='b',label='Connector label'}}
        c=scene.add.diagrams:dependency_graph(o)
      elseif input.kind=='swimlane' then
        o.lanes={'one'};o.columns=2;o.edge_font_size=18
        o.nodes={{id='a',lane='one',column=1},{id='b',lane='one',column=2}}
        o.edges={{id='e',from='a',to='b',label='Connector label'}}
        c=scene.add.diagrams:swimlane_diagram(o)
      elseif input.kind=='number' then
        o.min,o.max,o.axis_y,o.tick_count=0,10,190,2
        o.intervals={{id='a',from=2,to=8,label='Connector label',offset_y=0}}
        c=scene.add.math:number_line(o)
      elseif input.kind=='board' then
        o.x_min,o.x_max,o.y_min,o.y_max=0,10,0,5
        o.points={{id='a',x=5,y=2.5,label='Connector label',label_dy=30},{id='b',x=0,y=2.5,label=''},{id='c',x=10,y=2.5,label=''}}
        o.segments={{id='s',from='b',to='c'}}
        c=scene.add.math:geometry_board(o)
      elseif input.kind=='measurement' then
        o.from,o.to,o.label,o.font_size={20,140},{560,140},'Connector label',24
        c=scene.add:measurement_overlay(o)
      else
        o.participants={'Source','Target'}
        o.messages={{id='e',from='Source',to='Target',label='Connector label'}}
        o.font_size=24
        c=scene.add.diagrams:sequence_diagram(o)
      end
      if mode==1 and c.set_state then
        assert(not pcall(function() c:set_state {label_background_radius=-1} end),'negative label background radius accepted')
        assert(not pcall(function() c:set_state {label_background_color='not-a-color'} end),'invalid label background color accepted')
      end
      c.root:set {opacity=Layercake.state.derived(function(ctx) return ctx.frame==mode and 1 or 0 end)}
    end
  end,
}
