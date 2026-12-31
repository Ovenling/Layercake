local organization, family, static
local function near(value, expected, label)
  assert(math.abs(value-expected)<.001, label..': '..tostring(value))
end
local function fork_phase(edge, stem, branches, label)
  near(edge.paths[1].props['trim-end'],stem,label..' stem phase')
  for i=2,#edge.paths do
    near(edge.paths[i].props['trim-end'],branches,label..' branch phase')
    if branches==0 then near(edge.paths[i].props.opacity,0,label..' detached branch is visible') end
  end
end
local function continuous_branches(edge)
  local _,_,end_x,end_y=edge.paths[1].props.data:match('^M (%S+) (%S+) L (%S+) (%S+)$')
  for i=2,#edge.paths do
    local x,y,hx,hy,vx,vy=edge.paths[i].props.data:match('^M (%S+) (%S+) L (%S+) (%S+) L (%S+) (%S+)$')
    assert(x and vy,'branch must follow a continuous horizontal-then-vertical path')
    near(tonumber(x),tonumber(end_x),'branch starts away from stem')
    near(tonumber(y),tonumber(end_y),'branch starts away from junction')
    near(tonumber(hy),tonumber(y),'branch rail is not horizontal')
    near(tonumber(vx),tonumber(hx),'branch drop is not vertical')
  end
end
local people = {
  {id='child',name='Child'}, {id='parent',name='Parent'},
  {id='partner',name='Partner'}, {id='grandparent',name='Grandparent'},
  {id='sibling',name='Sibling'}, {id='other',name='Other partner'},
  {id='half',name='Half sibling'},
}
local families = {
  {parents={'parent','partner'},children={'child','sibling'}},
  {parents={'grandparent'},children={'parent'}},
  {parents={'parent','other'},children={'half'}},
}
return Layercake.composition {fps=60,duration_in_frames=420,setup=function(scene)
  assert(type(scene.add.diagrams.organization_chart)=='function','organization_chart is missing')
  assert(type(scene.add.diagrams.genealogical_tree)=='function','genealogical_tree is missing')
  local nodes={
    {id='engineer',name='Engineer',parent='cto'}, {id='ceo',name='CEO'},
    {id='designer',name='Designer',parent='design'}, {id='cto',name='CTO',parent='ceo'},
    {id='design',name='Design lead',parent='ceo'}, {id='intern',name='Intern',parent='engineer'},
    {id='independent',name='Independent'},
  }
  organization=scene.add.diagrams:organization_chart {nodes=nodes,width=800,height=520}
  family=scene.add.diagrams:genealogical_tree {x=10000,people=people,families=families,width=800,height=480}
  assert(organization.parts.by_id.engineer==organization.parts.nodes[1])
  assert(organization.parts.by_id.ceo.root.props.y<organization.parts.by_id.cto.root.props.y)
  assert(organization.parts.by_id.cto.root.props.y<organization.parts.by_id.engineer.root.props.y)
  near(family.parts.by_id.parent.root.props.y,family.parts.by_id.partner.root.props.y,'partners have different generations')
  near(family.parts.by_id.parent.root.props.y,family.parts.by_id.other.root.props.y,'second union has different generations')
  assert(family.parts.by_id.grandparent.root.props.y<family.parts.by_id.parent.root.props.y)
  assert(family.parts.by_id.parent.root.props.y<family.parts.by_id.child.root.props.y)
  assert(#family.parts.partners==2,'partner connections are missing')
  local balanced=scene.add.diagrams:genealogical_tree {x=10000,
    people={{id='a'},{id='b'},{id='c'},{id='d'},{id='e'},{id='f'},
      {id='g'},{id='h'},{id='i'},{id='j'},{id='k'},{id='l'},{id='m'},{id='n'}},
    families={{parents={'a','b'},children={'c','e'}},
      {parents={'c','d'},children={'g','i'}},{parents={'e','f'},children={'k','m'}},
      {parents={'g','h'}},{parents={'i','j'}},{parents={'k','l'}},{parents={'m','n'}}},
  }
  -- Each leaf couple is 408 wide; a pair needs 848. The first parent's
  -- partnership junction must sit at the center of that descendant span.
  local c,d=balanced.parts.by_id.c.root.props,balanced.parts.by_id.d.root.props
  near((c.x+c.width+d.x)/2,424,'couple is not centered over its descendant unions')
  for _,chart in ipairs{organization,family} do
    for i,a in ipairs(chart.parts.nodes) do
      for j=i+1,#chart.parts.nodes do
        local b=chart.parts.nodes[j]
        local pa,pb=a.root.props,b.root.props
        assert(pa.x+pa.width<=pb.x or pb.x+pb.width<=pa.x or
          pa.y+pa.height<=pb.y or pb.y+pb.height<=pa.y,'hierarchy cards overlap')
      end
      assert(a.root.props.x>=0 and a.root.props.y>=0,'layout uses negative card coordinates')
    end
  end
  local stage=scene.add:sequence {duration=7}
  for _,chart in ipairs{organization,family} do
    chart:animate(stage,{at=1,duration=.5,connector_duration=.5,level_gap=.25,easing='linear'})
  end
  static=scene.add.diagrams:organization_chart {x=10000,nodes=nodes,animate=false}
  static:animate(stage,{at=10})
  for _,node in ipairs(static.parts.nodes) do near(node.root.props.opacity,1,'static chart hides a card') end
  local empty=scene.add.diagrams:genealogical_tree {x=10000,people={},families={}}
  assert(#empty.parts.nodes==0 and #empty.parts.edges==0)
  local count=#scene.children
  for _,invalid in ipairs{
    {nodes={{id='a'},{id='a'}}}, {nodes={{id='a',parent='missing'}}},
    {nodes={{id='a',parent='b'},{id='b',parent='a'}}}, {nodes={{id='a',parent='a'}}},
    {nodes={[2]={id='a'}}}, {nodes={[1]={id='a'},[3]={id='b'}}}, {nodes=false},
    {nodes={{id=''} }}, {nodes={{id='a'}},node_width=0},
  } do
    assert(not pcall(function() scene.add.diagrams:organization_chart(invalid) end),'invalid organization data accepted')
    assert(#scene.children==count,'invalid organization attached a root')
  end
  for _,invalid in ipairs{
    {people={{id='a'}},families={{parents={'a'},children={'missing'}}}},
    {people={{id='a'}},families={{parents={'a'},children={'a'}}}},
    {people={{id='a'},{id='b'}},families={{parents={'a'},children={'b'}},{parents={'b'},children={'a'}}}},
    {people={{id='a'},{id='b'}},families={{parents={'a','a'},children={'b'}}}},
    {people={{id='a'},{id='b'}},families={{parents={'a'},children={'b','b'}}}},
    {people={{id='a'},{id='b'},{id='c'}},families={{parents={'a'},children={'c'}},{parents={'b'},children={'c'}}}},
  } do
    assert(not pcall(function() scene.add.diagrams:genealogical_tree(invalid) end),'invalid genealogy data accepted')
    assert(#scene.children==count,'invalid genealogy attached a root')
  end
  stage:on_frame(function(ctx)
    local root,child=organization.parts.by_id.ceo.root,organization.parts.by_id.cto.root
    if ctx.frame==0 then
      near(root.props.opacity,0,'root shows before start on reverse seek')
    elseif ctx.frame==108 then
      for _,edge in ipairs{organization.parts.incoming.cto,family.parts.incoming.parent} do
        fork_phase(edge,.3,0,'vertical-first reveal')
      end
    elseif ctx.frame==120 then
      near(root.props.opacity,1,'root reveal phase')
      near(child.props.opacity,0,'child shows before connections finish')
      for _,edge in ipairs{organization.parts.incoming.cto,family.parts.incoming.parent} do
        fork_phase(edge,1,.25,'outward branch reveal')
        continuous_branches(edge)
      end
      near(family.parts.by_id.parent.root.props.opacity,0,'generation shows before connections finish')
    elseif ctx.frame==150 then
      near(child.props.opacity,.5,'children do not reveal in parallel')
      near(organization.parts.by_id.design.root.props.opacity,.5,'sibling timing differs')
    elseif ctx.frame==195 then
      near(organization.parts.by_id.engineer.root.props.opacity,0,'grandchild shows before connection finishes')
      fork_phase(organization.parts.incoming.engineer,1,.25,'grandchild connection phase')
      fork_phase(family.parts.incoming.child,1,.25,'family branch phase')
      for _,edge in ipairs(family.parts.partners) do
        near(edge.paths[1].props['trim-end'],1,'partner bridge is incomplete when descendants start')
      end
    elseif ctx.frame==315 then
      for _,chart in ipairs{organization,family} do
        for _,node in ipairs(chart.parts.nodes) do near(node.root.props.opacity,1,'final hierarchy is incomplete') end
      end
    end
  end)
end}
