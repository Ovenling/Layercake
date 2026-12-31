local function near(value,want,label)
  assert(math.abs(value-want)<.001,label..': '..tostring(value))
end
local diagrams={}
return Layercake.composition {width=800,height=600,fps=30,duration_in_frames=120,
  setup=function(scene)
    for _,name in ipairs{'mind_map','tournament_bracket','database_schema','dependency_graph','decision_tree','fishbone'} do
      assert(type(scene.add.diagrams[name])=='function',name..' is missing')
    end
    local stage=scene.add:sequence {duration=4}
    local definitions={}
    for _,name in ipairs{'mind_map','tournament_bracket','database_schema','dependency_graph','decision_tree','fishbone'} do
      definitions[#definitions+1]=Layercake.add.diagrams[name](Layercake.add.diagrams,{ref=name})
    end
    local nested=stage.add:group {x=10000,children=definitions}
    for _,name in ipairs{'mind_map','tournament_bracket','database_schema','dependency_graph','decision_tree','fishbone'} do
      local handle=nested.children[name]
      assert(handle.root and handle.parts.by_id and type(handle.animate)=='function',
        'nested diagram lost its component handle')
    end
    local mind=stage.add.diagrams:mind_map {x=10000,nodes={
      {id='root',label='Topic'},{id='a',label='Left',parent='root',side='left'},
      {id='b',label='Right',parent='root',side='right'},{id='leaf',label='Detail',parent='a'}},
    }
    assert(mind.parts.by_id.a.root.props.x<mind.parts.by_id.root.root.props.x)
    assert(mind.parts.by_id.b.root.props.x>mind.parts.by_id.root.root.props.x)
    for _,part in ipairs(mind.parts.nodes) do
      assert(part.toggle==nil,'mind map retained a collapse icon')
      for _,child in ipairs(part.root.children) do
        assert(child.props.text~='−' and child.props.text~='+','mind map rendered a collapse icon')
      end
    end
    mind:collapse(stage,'a',{at=2,duration=.3})
    local richMind=stage.add.diagrams:mind_map {x=10000,node_width=240,node_height=120,nodes={
      {id='rich',rich_text='<b>Rich</b><br/><i>content</i>',
        image={src='../presentation/wide.png',width=64,height=48}},
      {id='child',parent='rich',rich_text='<font color="#ffcc00">Child</font>'}}}
    local richDecision=stage.add.diagrams:decision_tree {x=10000,node_width=260,node_height=160,nodes={
      {id='rich',rich_text='<b>Ready?</b><br/><i>Review assets</i>',
        image={src='../presentation/blue.png',width=24,height=24}},
      {id='done',parent='rich',choice='Yes',rich_text='<b>Publish</b><br/>Approved',
        image={src='../presentation/wide.png',position='top',width=72,height=40,fit='cover'}}}}
    for _,chart in ipairs{richMind,richDecision} do
      local part=chart.parts.by_id.rich
      assert(part.label.type=='RichText' and part.label.props.text:find('<b>',1,true),
        'rich node markup was lost')
      assert(part.image_content.type=='Image' and part.image_content.props.src:find('.png',1,true),
        'node image embed was lost')
      local rp,lp=part.root.props,part.label.props
      assert(lp.x>=0 and lp.y>=0 and lp.x+lp.width<=rp.width and lp.y+lp.height<=rp.height,
        'rich label extends outside its card')
      local metrics=Layercake.text.measure_rich_text(lp.text,{width=lp.width,height=lp.height,font_size=lp['font-size'],font_family=lp['font-family']})
      assert(metrics.fits,'rich node was not fitted to its available content area')
    end
    near(richMind.parts.by_id.rich.image_content.props.width/richMind.parts.by_id.rich.image_content.props.height,2,
      'image embed lost its aspect ratio')
    local radial=stage.add.diagrams:mind_map {x=10000,layout='radial',nodes={
      {id='root'},{id='a',parent='root'},{id='b',parent='root'},{id='c',parent='root'}}}
    assert(radial.parts.layout.width>0)
    local bracket=stage.add.diagrams:tournament_bracket {x=10000,accent='#ffcc00',line_color='#445566',entrants={
      {id='a',name='A'},{id='b',name='B'},{id='c',name='C'},{id='d',name='D'},{id='e',name='E'}}}
    assert(#bracket.parts.rounds==3 and #bracket.parts.nodes==7,'odd entrant bracket has wrong rounds')
    assert(bracket.parts.by_id['r1-m1'].winner=='a','top seed bye did not advance')
    assert(bracket.parts.by_id['r2-m1'].winner==nil and bracket.parts.winner==nil,
      'pending opponent was treated as a bye in a later round')
    bracket:advance(stage,'r1-m2',{winner='d',scores={3,1},at=1,duration=.2})
    bracket:advance(stage,'r2-m1',{winner='a',scores={2,0},at=1.5,duration=.2})
    bracket:advance(stage,'r2-m2',{winner='b',scores={2,1},at=1.5,duration=.2})
    bracket:advance(stage,'r3-m1',{winner='a',scores={2,1},at=2.5,duration=.2})
    bracket:highlight(stage,{'r2-m2','r3-m1'},{at=2.8,duration=0})
    local staticBracket=stage.add.diagrams:tournament_bracket {x=10000,animate=false,
      accent='#ffcc00',line_color='#445566',entrants={{id='a'},{id='b'},{id='c'},{id='d'}},
      results={{match='r1-m1',winner='a'},{match='r1-m2',winner='b'},{match='r2-m1',winner='a'}}}
    assert(staticBracket.parts.incoming['r2-m1'][1].path.props.stroke=='#ffcc00',
      'static bracket winner route is not highlighted')
    assert(staticBracket.parts.incoming['r2-m1'][2].path.props.stroke=='#445566',
      'static bracket loser route remains highlighted')
    local schema=stage.add.diagrams:database_schema {x=10000,tables={
      {id='users',fields={{id='id',type='uuid',key='primary'},{id='name',type='text'}}},
      {id='orders',fields={{id='id',type='uuid',key='primary'},{id='user_id',type='uuid',key='foreign'}}}},
      relationships={{from='users',from_field='id',to='orders',to_field='user_id',kind='one_to_many'}}}
    assert(schema.parts.by_id.users.fields.id.key.props.text=='PK','primary key marker missing')
    assert(schema.parts.edges[1].kind=='one_to_many' and #schema.parts.edges[1].decorations==2)
    local prongs={}
    for x,y in schema.parts.edges[1].decorations[2].props.data:gmatch('([%d%.%-]+) ([%d%.%-]+)') do
      if tonumber(x)==schema.parts.by_id.orders.root.props.x then prongs[y]=true end
    end
    local prongCount=0;for _ in pairs(prongs) do prongCount=prongCount+1 end
    assert(prongCount==3,'many cardinality needs three prongs against the destination table')
    local verticalSchema=stage.add.diagrams:database_schema {x=10000,columns=1,tables={
      {id='a',fields={{id='id'}}},{id='b',fields={{id='id'}}}},
      relationships={{from='a',from_field='id',to='b',to_field='id'}}}
    local coordinateIndex=0
    for coordinate in verticalSchema.parts.edges[1].path.props.data:gmatch('[%d%.%-]+') do
      coordinateIndex=coordinateIndex+1
      if coordinateIndex%2==1 then
        assert(tonumber(coordinate)<=verticalSchema.parts.layout.width,
          'schema routing extends beyond its natural width')
      end
    end
    local dependency=stage.add.diagrams:dependency_graph {x=10000,
      nodes={{id='a'},{id='b'},{id='c'},{id='d'},{id='independent'}},
      edges={{from='a',to='b'},{from='a',to='c'},{from='b',to='d'},{from='c',to='d'}}}
    assert(dependency.parts.by_id.a.level==0 and dependency.parts.by_id.d.level==2)
    dependency:highlight_dependencies(stage,'d',{at=1.5,duration=.2})
    local decision=stage.add.diagrams:decision_tree {x=10000,accent='#cc99ff',line_color='#445566',nodes={
      {id='root',label='Ready?'},{id='yes',label='Check',parent='root',choice='Yes'},
      {id='no',label='Wait',parent='root',choice='No'},{id='done',label='Publish',parent='yes',choice='Pass'}}}
    assert(decision.parts.by_id.root.surface.type=='Path','decision should have a diamond')
    assert(decision.parts.incoming.yes[1].label.props.text=='Yes','decision edge label missing')
    decision:select_path(stage,{'root','yes','done'},{at=1.5,duration=.2})
    local fish=stage.add.diagrams:fishbone {x=10000,effect='Delay',categories={
      {id='people',label='People',causes={{id='training',label='Training'},{id='staff',label='Staff'}}},
      {id='process',label='Process',causes={{id='handoff',label='Handoff'}}}}}
    assert(fish.parts.spine.type=='Path' and #fish.parts.nodes==6,'fishbone structure missing')
    diagrams={mind,bracket,schema,dependency,decision,fish}
    for _,chart in ipairs(diagrams) do
      for i,a in ipairs(chart.parts.nodes) do
        for j=i+1,#chart.parts.nodes do
          local b=chart.parts.nodes[j];local pa,pb=a.root.props,b.root.props
          assert(pa.x+pa.width<=pb.x+.01 or pb.x+pb.width<=pa.x+.01 or
            pa.y+pa.height<=pb.y+.01 or pb.y+pb.height<=pa.y+.01,'diagram cards overlap')
        end
      end
      chart:animate(stage,{at=.1,duration=.25,connector_duration=.25,level_gap=0,easing='linear'})
    end
    local static=stage.add.diagrams:dependency_graph {x=10000,animate=false,
      nodes={{id='a'},{id='b'}},edges={{from='a',to='b'}}}
    static:animate(stage,{at=10})
    local count=#scene.children
    local invalid={
      function() scene.add.diagrams:mind_map {nodes={{id='a'},{id='b'}}} end,
      function() scene.add.diagrams:mind_map {nodes={{id='a',parent='a'}}} end,
      function() scene.add.diagrams:dependency_graph {nodes={{id='a'},{id='b'}},edges={{from='a',to='b'},{from='b',to='a'}}} end,
      function() scene.add.diagrams:dependency_graph {nodes={{id='a'}},edges={{from='a',to='missing'}}} end,
      function() scene.add.diagrams:decision_tree {nodes={{id='a'},{id='b',parent='a'}},selected_path={'b','a'}} end,
      function() scene.add.diagrams:tournament_bracket {entrants={{id='a'},{id='a'}}} end,
      function() scene.add.diagrams:database_schema {tables={{id='a',fields={{id='x'},{id='x'}}}}} end,
      function() scene.add.diagrams:database_schema {tables={{id='a',fields={{id='x'}}}},relationships={{from='a',from_field='missing',to='a',to_field='x'}}} end,
      function() scene.add.diagrams:fishbone {categories={{id='a',causes={{id='a'}}}}} end,
      function() scene.add.diagrams:dependency_graph {nodes={[2]={id='a'}}} end,
      function() scene.add.diagrams:mind_map {nodes={{id='a'}},width=0} end,
      function() scene.add.diagrams:mind_map {nodes={{id='a',rich_text={}}}} end,
      function() scene.add.diagrams:decision_tree {nodes={{id='a',image={src='../presentation/blue.png',width=0}}}} end,
      function() scene.add.diagrams:mind_map {nodes={{id='a',image={src='../presentation/blue.png',fit='wrong'}}}} end,
      function() scene.add.diagrams:decision_tree {nodes={{id='a',image='missing-image.png'}}} end,
    }
    for _,bad in ipairs(invalid) do
      assert(not pcall(bad),'invalid structured diagram accepted')
      assert(#scene.children==count,'invalid diagram attached a root')
    end
    assert(not pcall(function() decision:select_path(stage,{'root','done'}) end),'decision skipped a branch')
    assert(not pcall(function() bracket:advance(stage,'r1-m2',{winner='a',at=2}) end),'entrant outside matchup won')
    stage:on_frame(function(ctx)
      for _,part in ipairs(static.parts.nodes) do near(part.root.props.opacity,1,'static card hidden') end
      for _,edge in ipairs(static.parts.edges) do near(edge.path.props['trim-end'],1,'static edge incomplete') end
      if ctx.frame==0 then
        near(mind.parts.by_id.root.root.props.opacity,0,'root visible before reveal')
      elseif ctx.frame==18 then
        near(dependency.parts.by_id.b.root.props.opacity,0,'dependent appears before its edge')
        near(dependency.parts.incoming.b[1].path.props['trim-end'],1,'dependency edge did not finish first')
      elseif ctx.frame==60 then
        near(mind.parts.by_id.leaf.root.props.opacity,1,'collapse starts from wrong state after seek')
        assert(bracket.parts.by_id['r3-m1'].slots[1].label.props.text=='A','winner failed to propagate')
        assert(bracket.parts.by_id['r3-m1'].slots[2].label.props.text=='B','second winner failed to propagate')
        near(dependency.parts.by_id.d.surface.props['stroke-width'],3,'dependency chain not highlighted')
        near(dependency.parts.by_id.independent.surface.props['stroke-width'],1,'unrelated node highlighted')
        assert(bracket.parts.incoming['r3-m1'][1].path.props.stroke=='#ffcc00' and
          bracket.parts.incoming['r3-m1'][2].path.props.stroke=='#ffcc00',
          'semifinal winners need highlighted lines before the final result')
        assert(decision.parts.incoming.yes[1].label.props.color=='#cc99ff' and
          decision.parts.incoming.no[1].label.props.color=='#445566',
          'decision branch labels do not match their line colors')
        local order={}
        for i,node in ipairs(decision.parts.content.children) do order[node]=i end
        local selectedEdge=order[decision.parts.incoming.yes[1].root]
        local otherEdge=order[decision.parts.incoming.no[1].root]
        assert(selectedEdge>otherEdge and selectedEdge<order[decision.parts.by_id.yes.root],
          'highlighted route must remain above shared unselected connectors and behind cards')
      elseif ctx.frame==90 then
        assert(bracket.parts.winner=='a' and bracket.parts.incoming['r3-m1'][1].path.props.stroke=='#ffcc00',
          'final winner route lost its highlight')
        assert(bracket.parts.incoming['r3-m1'][2].path.props.stroke=='#445566',
          'losing semifinal winner remains highlighted after the final')
        near(mind.parts.by_id.leaf.root.props.opacity,0,'collapsed descendant remains visible')
        near(mind.parts.by_id.a.root.props.opacity,1,'collapse hides its branch root')
        for _,chart in ipairs{bracket,schema,dependency,decision,fish} do
          for _,node in ipairs(chart.parts.nodes) do near(node.root.props.opacity,1,'final diagram incomplete') end
        end
      end
    end)
  end,
}
