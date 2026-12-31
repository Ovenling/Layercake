local M=Layercake
local C=M.components.with_theme{foreground='#ffffff',background='#000000',accent='#00ff00',info='#0000ff',warning='#ffff00',font_family='DejaVu Sans'}
local function mark(n,name)n:set{['layer-id']=name}end
local function invalid(c,patch)assert(not pcall(c.set_state,c,patch),'invalid state accepted')end
return M.composition{width=640,height=400,fps=60,duration_in_frames=240,setup=function(scene)
  local math=C.math_transform(scene,{x=800,width=420,height=160,font_size=36,easing='linear',steps={
    {id='a',latex=[[\id{x}{x}+3=9]],at=0},
    {id='b',latex=[[9=\id{x}{x}+\id{new}{3}]],at=1,duration=1},
  }})
  mark(math.parts.by_id.x.from.root,'math-x');mark(math.parts.by_id.x.to.root,'math-x-target');mark(math.parts.by_id.new.to.root,'math-new')
  invalid(math,{steps={{id='a',latex=[[\id{unknown}{x}]]},{id='b',latex='x',at=1}}})
  invalid(math,{steps={{id='a',latex='x'},{id='b',latex=[[\notACommand{x}]],at=1}}})
  invalid(math,{path_capacity=9});invalid(math,{font_size=0})
  local segmented=M.text.latex([[\id{outer}{a+\id{inner}{b}}]],{separate_terms=true});local seen={}
  for _,p in ipairs(segmented.segments)do assert(not seen[p.id] and #p.paths>0);seen[p.id]=true end
  assert(seen.outer and seen.inner and not pcall(M.text.latex,'x',{separate_terms=1}))
  local scalar=M.state(0);scalar:set{2,at=M.seconds(1),duration=M.seconds(1),easing='linear'}
  local number=C.number_line(scene,{x=800,width=360,height=200,min=-2,max=2,tick_count=5,points={{id='p',value=scalar}},intervals={{id='range',from=-1,to=1,closed_start=false,closed_end=true}},jumps={
    {id='jump',from=0,to=2,label='+2',at=1,duration=1},
    {id='static',from=-2,to=-1,label='+1'},
    {id='manual',from=-1,to=1,label='+2',progress=scalar:map(function(v)return v/2 end)},
    {id='hidden',from=-2,to=0,label='+2',visible=false},
  }})
  mark(number.parts.by_id.p.point,'number-point');mark(number.parts.by_id.p.label,'number-value');mark(number.parts.jumps_by_id.jump.line,'number-jump');mark(number.parts.intervals_by_id.range.start,'number-open');mark(number.parts.intervals_by_id.range.finish,'number-closed')
  for _,id in ipairs{'jump','static','manual','hidden'}do local p=number.parts.jumps_by_id[id];mark(p.label,'number-'..id..'-label');assert(p.label_background==nil)end
  local unanimated=C.number_line(scene,{x=800,width=360,height=200,animate=false,jumps={{id='jump',from=0,to=2,label='+2',at=10,duration=1}}})
  mark(unanimated.parts.jumps_by_id.jump.label,'number-unanimated-label');assert(unanimated.parts.jumps_by_id.jump.label_background==nil)
  invalid(number,{max=-2});invalid(number,{points={{id='unknown',value=1}}});invalid(number,{intervals={{id='range',from=2,to=1}}})
  local x=M.state(.5);x:set{1,at=M.seconds(1),duration=M.seconds(1),easing='linear'}
  local geo=C.geometry_board(scene,{x=800,width=360,height=260,x_min=-.2,x_max=2.2,y_min=-.2,y_max=1.4,points={{id='A',x=0,y=0},{id='B',x=2,y=0},{id='C',x=x,y=1}},segments={{id='base',from='A',to='B',at=0,duration=1}},circles={{id='circle',center='A',through='C'}},angles={{id='angle',from='B',vertex='A',to='C'}},perpendiculars={{id='height',from='C',line_from='A',line_to='B'}}})
  local order={}
  for i,child in ipairs(geo.parts.content.children) do order[child]=i end
  local parts=geo.parts
  assert(order[parts.segments[1].line]<order[parts.circles[1].line]
    and order[parts.circles[1].line]<order[parts.angles[1].line]
    and order[parts.angles[1].line]<order[parts.perpendiculars[1].line],
    'geometry board construction order must be stable across Lua sessions')
  mark(geo.parts.angles_by_id.angle.label,'geometry-angle');mark(geo.parts.perpendiculars_by_id.height.line,'geometry-height');mark(geo.parts.segments_by_id.base.line,'geometry-base');mark(geo.parts.circles_by_id.circle.line,'geometry-circle')
  invalid(geo,{points={{id='A',x=0,y=0},{id='C',x=1,y=1}}});invalid(geo,{perpendiculars={{id='height',from='C',line_from='A',line_to='A'}}})
end}
