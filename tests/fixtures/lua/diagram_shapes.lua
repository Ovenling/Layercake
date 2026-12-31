local lc=Layercake
assert(debug.getinfo(lc.geometry.diagram_shape).what=='C')
for _,kind in ipairs{'rounded_rectangle','capsule','diamond','parallelogram','trapezoid','hexagon','cylinder','document','cloud','callout','arrow','chevron'}do
 local shape,details=lc.geometry.diagram_shape(kind,{width=200,height=120})
 assert(shape:length()>0)
 assert((kind=='cylinder')==(details:length()>0))
 for i=0,100 do local point=shape:sample(i/100);assert(point.x>=-.01 and point.x<=200.01 and point.y>=-.01 and point.y<=120.01)end
 local large=lc.geometry.diagram_shape(kind,{width=400,height=240,radius=24})
 assert(math.abs(large:length()/shape:length()-2)<.01)
end
for _,opts in ipairs{{width=0},{height=-1},{inset=1000},{depth=1000},{radius=-1},{shaft=0},{tail=2},{width=math.huge}}do assert(not pcall(lc.geometry.diagram_shape,'diamond',opts))end
assert(not pcall(lc.geometry.diagram_shape,'invalid'))
local options={width=120,height=80};lc.geometry.diagram_shape('diamond',options);assert(options.inset==nil)
return lc.composition{setup=function(scene)
 local body,details=lc.geometry.diagram_shape('cylinder',{width=120,height=80})
 scene:path{width=120,height=80,data=body,fill='#7bb2ff',stroke='#ffffff',stroke_width=2}
 scene:path{width=120,height=80,data=details,fill='#00000000',stroke='#ffffff',stroke_width=2}
end}
