local M=Layercake --[[@as Layercake.FixtureApi]]
local function near(a,b,message) assert(math.abs(a-b)<.01,message) end
return M.composition {width=800,height=600,fps=30,duration_in_frames=120,
  inputs={kind=M.inputs.enum {choices={'geometry','callout','decision','dependency','swimlane','number','board'},default='geometry'}},
  setup=function(scene,input)
    if input.kind=='geometry' then
      local cut=assert(M.geometry._path_rect_gaps,'missing rectangle path clipping')
      local source=M.path():move_to(0,0):line_to(200,0)
      local boxes={{x=40,y=-10,width=20,height=20},{x=100,y=-10,width=30,height=20}}
      near(cut(source,boxes):length(),150,'multiple gaps were not cut')
      near(cut(source,boxes,.5):length(),80,'reveal was applied after cutting')
      near(source:length(),200,'gap clipping mutated the source')
      near(cut(source,{{x=40,y=-10,width=40,height=20},{x=60,y=-10,width=40,height=20}}):length(),140,'overlapping gaps were counted twice')
      near(cut(source,boxes,0):length(),0,'zero progress exposes a path')
      near(cut(source,{{x=-10,y=-10,width=220,height=20}}):length(),0,'fully covered path remains visible')
      local curve=M.path():move_to(0,0):cubic_to(40,100,160,-100,200,0)
      local clipped=cut(curve,{{x=80,y=-60,width=40,height=120}})
      assert(clipped:length()<curve:length()-35,'curve was not cut')
      near(clipped:sample(0).x,0,'curve start changed');near(clipped:sample(1).x,200,'curve end changed')
      local ring=cut('M -40 0 A 40 40 0 1 0 40 0 A 40 40 0 1 0 -40 0 Z',{{x=-10,y=-50,width=20,height=25}})
      near(math.abs(ring:sample(0).x),10,'clipped circle exposes its original closure seam')
      assert(not pcall(cut,source,{{x=0,y=0,width=-1,height=1}}),'negative gap bounds accepted')
      return
    end
    if input.kind=='callout' then
      local c=scene.add:callout {width=220,height=74,target_x=110,target_y=108}
      local x,y=c.parts.pointer.props.data:match('M ([%d%.%-]+) ([%d%.%-]+)')
      near(tonumber(x),110,'callout pointer starts at wrong x');near(tonumber(y),74,'callout pointer starts under bubble')
      local side=scene.add:callout {width=220,height=74,target_x=300,target_y=37}
      local sx,sy=side.parts.pointer.props.data:match('M ([%d%.%-]+) ([%d%.%-]+)')
      near(tonumber(sx),220,'side pointer misses border');near(tonumber(sy),37,'side pointer misses border')
      local corner=scene.add:callout {width=220,height=74,target_x=300,target_y=100}
      local x,y=corner.parts.pointer.props.data:match('M ([%d%.%-]+) ([%d%.%-]+)')
      near(math.sqrt((tonumber(x)-208)^2+(tonumber(y)-62)^2),12,'pointer misses the rounded corner')
      local inside=scene.add:callout {width=220,height=74,target_x=110,target_y=37}
      assert(inside.parts.pointer.props.data=='','inside target creates a concealed pointer')
      return
    end
    local c
    if input.kind=='decision' then
      c=scene.add.diagrams:decision_tree {nodes={{id='a'},{id='b',parent='a',choice='Yes'}}}
    elseif input.kind=='dependency' then
      c=scene.add.diagrams:dependency_graph {nodes={{id='a'},{id='b'}},edges={{from='a',to='b',label='Next'}}}
    elseif input.kind=='swimlane' then
      c=scene.add.diagrams:swimlane_diagram {width=600,height=200,lanes={'one'},columns=2,
        nodes={{id='a',lane='one',column=1},{id='b',lane='one',column=2}},edges={{id='e',from='a',to='b',label='Next'}}}
      assert(c.parts.edges_by_id.e.background==nil,'swimlane still paints over its edge')
      assert(getmetatable(c.parts.edges_by_id.e.line.props.data)=='Layercake.Path','swimlane edge lacks a native gap')
      return
    elseif input.kind=='number' then
      c=scene.add.math:number_line {width=600,height=300,axis_y=190,min=0,max=10,
        intervals={{id='a',from=2,to=8,label='Range',offset_y=0}},jumps={{id='j',from=0,to=10,height=18,label=''}}}
      assert(c.parts.intervals_by_id.a.label_background==nil,'number line still paints label masks')
      assert(getmetatable(c.parts.jumps_by_id.j.line.props.data)=='Layercake.Path','number line paths lack real label gaps')
      return
    elseif input.kind=='board' then
      c=scene.add.math:geometry_board {width=600,height=300,x_min=0,x_max=10,y_min=0,y_max=5,
        points={{id='a',x=5,y=2.5,label='Tag',label_dy=30},{id='b',x=0,y=2.5,label=''},{id='c',x=10,y=2.5,label=''}},
        segments={{id='s',from='b',to='c'}}}
      assert(c.parts.by_id.a.label_background==nil,'geometry board still paints label masks')
      assert(getmetatable(c.parts.segments_by_id.s.line.props.data)=='Layercake.Path','geometry lines lack real label gaps')
      return
    end
    local edge=c.parts.edges[1]
    assert(#edge.label_group.children==1,'diagram label still has a painted background')
    assert(getmetatable(edge.path.props.data)=='Layercake.Path','diagram edge lacks a native gap')
    local stage=scene.add:sequence {duration=4}
    c:animate(stage,{duration=.2,connector_duration=1,level_gap=0})
  end,
}
