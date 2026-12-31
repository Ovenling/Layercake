local M=Layercake
local groups={
  charts={'area_chart','bar_chart','box_plot','bump_chart','calendar_heatmap','candlestick_chart',
            'chord','comparison_bars','correlogram','donut_chart','dumbbell_chart','flame_graph',
            'funnel_chart','gantt_chart','gauge','heatmap','histogram','line_chart',
            'lollipop_chart','marimekko_chart','parallel_coordinates','polar_area_chart','population_pyramid','proportion_bar',
            'quadrant_chart','radar_chart','radial_bar_chart','sankey','scatter_plot',
            'slope_chart','sparkline','stacked_area_chart','streamgraph','sunburst_chart','target_meter',
            'ternary_plot','treemap','unit_grid','waterfall_chart'},
  diagrams={'connector','database_schema','decision_tree','dependency_graph','diagram_node','fishbone',
      'flow_diagram','genealogical_tree','mind_map','organization_chart',
      'sequence_diagram','step_path','swimlane_diagram','timeline',
      'tournament_bracket','tree_diagram','venn_diagram'},
  math={'formula_block','geometry_board','math_derivation','math_transform','number_line'},
}
local bars,world,spatialMesh
local demo=M.composition {width=600,height=400,fps=30,duration_in_frames=90,setup=function(scene)
  local card=scene.add:group {width=500,height=340}
  for family,expected in pairs(groups) do
    local factory=assert(card.add[family],family..' namespace is missing')
    assert(factory==card.add[family] and factory~=scene.add[family],'Namespace lost its bound parent')
    local names=factory:names()
    assert(#names==#expected,'Incomplete '..family..' discovery')
    for i,name in ipairs(expected) do
      assert(names[i]==name and type(factory[name])=='function','Wrong constructor in '..family)
    end
  end
  local rootNames={};for _,name in ipairs(card.add:names()) do rootNames[name]=true end
  assert(rootNames.button and rootNames.text)
  assert(card.add.charts.button==nil and card.add.math.bar_chart==nil and card.add.diagrams.formula_block==nil)
  assert(not pcall(function() card.add.charts.bar_chart({values={1}}) end),'Unbound chart call was accepted')
  local themed=card.add:with_theme {accent='#12ab34'}
  local inherited=themed.charts:with_theme {foreground='#fedcba'}
  bars=inherited:bar_chart {values={3,5},width=200,height=150}
  assert(card.children[1]==bars.root and bars.add==bars.root.add,'Chart attached to the wrong parent')
  bars.parts.bars[1]:set {name='namespace-bar'}
  local sink=themed.charts:sankey {x=10000,nodes={{id='a'},{id='b'}},links={{from='a',to='b',value=2}}}
  local chord=themed.charts:chord {x=10000,items={'a','b'},links={{from='a',to='b',value=2}}}
  assert(#sink.parts.nodes==2 and #chord.parts.items==2,'Renamed flow charts lost their data')
  local node=themed.diagrams:diagram_node {x=10000,title='Bound diagram'}
  local formula=themed.math:formula_block {x=10000,latex='x+1'}
  assert(card.children[#card.children-1]==node.root and card.children[#card.children]==formula.root)
  local surface=card.add:surface {x=10000,content=function(slot)
    local chart=slot.add.charts:bar_chart {values={1}}
    assert(slot.children[#slot.children]==chart.root,'Content-slot chart lost its parent')
  end}
  assert(type(surface.add.diagrams.connector)=='function','Component wrapper lacks scoped factories')
  assert(card.add.three_d.mesh==nil)
  assert(table.concat(card.add.three_d:names(),',')=='scene')
  world=scene.add.three_d:scene {x=10000,width=400,height=300}
  assert(world.add.charts==nil)
  assert(world.add.diagrams==nil and world.add.math==nil and world.add.three_d.scene==nil)
  assert(#world.add:names()==0 and world.add.three_d.with_theme==nil)
  assert(table.concat(world.add.three_d:names(),',')=='camera,group,light,mesh,model,sequence')
  local spatial=world.add.three_d:group {}
  assert(spatial.type=='Group3D' and world.children[1]==spatial)
  spatial.add.three_d:mesh {geometry='box'}
  world.add.three_d:camera {position={0,0,600},look_at={0,0,0}}
  world.add.three_d:light {kind='directional'}
  world.add.three_d:sequence {start=.5,duration=2,setup=function(stage)
    local time=M.state.derived(function(ctx)return ctx.time end)
    spatialMesh=stage.add.three_d:mesh {geometry='sphere',position={time,0,0}}
  end}
end}
local render=demo.render
function demo.render(frame,props,composition)
  local tree=render(frame,props,composition)
  assert(bars.parts.bars[1].props.fill=='#12ab34','Child namespace dropped an inherited theme override')
  if frame==30 then assert(spatialMesh.props.position[1]==.5,'3D namespace lost its sequence-local clock') end
  return tree
end
return demo
