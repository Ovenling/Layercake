local M,C=Layercake,Layercake.components
return M.composition{width=640,height=400,fps=60,duration_in_frames=240,inputs={kind=M.inputs.enum{choices={'math','number','geometry'},default='math'}},setup=function(scene,inputs)
  local kind=inputs.kind
  if kind=='math' then local a,b={},{};for i=1,32 do a[i]=('\\id{t%d}{x}'):format(i);b[33-i]=a[i]end;C.math_transform(scene,{x=800,steps={{latex=table.concat(a,'+')},{latex=table.concat(b,'+'),at=0,duration=2}}})
  elseif kind=='number' then local ps,ints,jumps={},{},{};for i=1,64 do ps[i]={value=i/10}end;for i=1,32 do ints[i]={from=i/10,to=(i+1)/10};jumps[i]={from=i/10,to=(i+1)/10,at=0,duration=2}end;C.number_line(scene,{x=800,min=0,max=7,points=ps,intervals=ints,jumps=jumps,tick_count=65})
  elseif kind=='geometry' then local ps,segs,circles,angles,perps={},{},{},{},{};for i=1,64 do ps[i]={id=i,x=math.cos(i/64*math.pi*2),y=math.sin(i/64*math.pi*2)}end;for i=1,128 do segs[i]={from=(i-1)%64+1,to=i%64+1}end;for i=1,32 do circles[i]={center=1,through=i+1};angles[i]={from=i+1,vertex=1,to=i+2};perps[i]={from=i+2,line_from=1,line_to=i+1}end;C.geometry_board(scene,{x=800,x_min=-1.2,x_max=1.2,y_min=-1.2,y_max=1.2,points=ps,segments=segs,circles=circles,angles=angles,perpendiculars=perps})
  end
end}
