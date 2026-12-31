local M=Layercake
local C=M.components
return M.composition{duration_in_frames=120,
  inputs={kind=M.inputs.enum{choices={'math','chord','calendar'},default='math'}},
  setup=function(scene,inputs)
    local v=M.state(1);v:set{2,at=M.seconds(0),duration=M.seconds(1),easing='linear'}
    if inputs.kind=='math' then
      local steps={}
      for i=1,16 do local terms={};for j=1,31 do terms[j]={id=j,text=j==31 and 'END' or 'very_long_term + '} end
        steps[i]={id=i,terms=terms,substitutions={[1]=v},cancel={31},at=0,duration=.5}
      end
      local c=C.math_derivation(scene,{x=10000,width=640,height=1600,row_height=90,steps=steps})
      assert(#c.parts.steps==16)
      c.parts.steps[1].formula.parts.content:set{name='capacity-fit'}
    elseif inputs.kind=='chord' then
      local groups,links={},{}
      for i=1,32 do groups[i]={id=i} end
      for i=1,128 do links[i]={id=i,from=(i-1)%32+1,to=i%32+1,value=v} end
      local c=C.chord(scene,{x=10000,items=groups,links=links})
      assert(#c.parts.items==32 and #c.parts.links==128)
    elseif inputs.kind=='calendar' then
      local items={}
      for year=2022,2024 do for month=1,12 do
        local days=month==2 and (year==2024 and 29 or 28) or (month==4 or month==6 or month==9 or month==11) and 30 or 31
        for day=1,days do items[#items+1]={date=('%d-%02d-%02d'):format(year,month,day),value=v} end
      end end
      local c=C.calendar_heatmap(scene,{x=10000,width=1800,height=220,start_date='2022-01-01',end_date='2024-12-31',items=items})
      assert(#c.parts.days==1096 and #items==1096 and c.parts.by_date['2024-02-29'])
    end
  end}
