local lc=Layercake
assert(debug.getinfo(lc.geometry.morph).what=='C')
local morph=lc.geometry.morph('../svg/morph-from.svg','../svg/morph-to.svg',{samples=96})
local a,b,mid=morph:sample(0),morph:sample(1),morph:sample(.5)
assert(#a==3 and #b==3 and #mid==3)
assert(a[1].fill=='#ff66e4be' and b[1].fill=='#ff7a9cff')
assert(a[3].fill:sub(2,3)=='00' and b[3].data:length()>0)
assert(mid[1].data:length()>0)
local original=a[1].data:length()
a[1].data:clear()
assert(morph:sample(0)[1].data:length()==original,'editing a sampled endpoint changed the morph')
local endpoint=lc.path():move_to(0,0):cubic_to(0,100,100,100,100,0):close()
local sourceLength=endpoint:length()
local native=lc.geometry.morph(endpoint,lc.geometry.polyline({0,0,100,0,100,100,0,100},true))
endpoint:clear()
assert(native:sample(0)[1].data:length()==sourceLength,'editing source changed a prepared morph')
assert(not pcall(lc.geometry.morph,lc.path():move_to(1,1):line_to(5,2),endpoint))
assert(morph:sample(-1)[1].fill==a[1].fill and morph:sample(2)[1].fill==b[1].fill)
for _,bad in ipairs{math.huge,0/0,'x'}do assert(not pcall(function()morph:sample(bad)end))end
local empty='<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256"/>'
local circle='<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256"><circle cx="128" cy="128" r="50" fill="red"/></svg>'
for _,declaration in ipairs{
 '<!DOCTYPE svg>',
 '<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">',
 '<!DOCTYPE svg SYSTEM "https://example.invalid/not-loaded.dtd">',
}do
 local plain=lc.geometry.morph(circle,circle):sample(0)[1]
 local imported=lc.geometry.morph('<?xml version="1.0"?>\n'..declaration..'\n'..circle,circle):sample(0)[1]
 assert(imported.fill==plain.fill and math.abs(imported.data:length()-plain.data:length())<1e-8)
end
for _,declaration in ipairs{
 '<!DOCTYPE other>',
 '<!DOCTYPE svg [<!ENTITY color "red">]>',
 '<!DOCTYPE svg [<!ENTITY file SYSTEM "file:///not-loaded">]>',
 '<!DOCTYPE svg [<!ATTLIST circle fill CDATA "red">]>',
}do assert(not pcall(lc.geometry.morph,declaration..circle,circle))end
assert(#lc.geometry.morph(empty,empty):sample(.5)==0)
local grow=lc.geometry.morph(empty,circle)
assert(grow:sample(0)[1].data:length()==0 and grow:sample(.5)[1].data:length()>0)
assert(not pcall(lc.geometry.morph,'missing.svg',circle))
for _,bad in ipairs{'<svg>', '<svg><image href="foo.png"/></svg>', '<svg><linearGradient/></svg>', '<svg><mask/></svg>'}do
 assert(not pcall(lc.geometry.morph,bad,circle))
end
for _,options in ipairs{{samples=0},{samples=513},{samples=32.5},{width=0},{height=math.huge}}do assert(not pcall(lc.geometry.morph,circle,circle,options))end
return lc.composition{setup=function(scene)
 scene:rectangle{width=960,height=540,fill='#101827'}
 scene:text{x=40,y=25,width=880,height=50,font_size=30,color='#ffffff',text='SVG morph: ring + circle → star + diamond + stroke'}
 local root=scene:group{x=224,y=90,scale=1.5}
 local nodes={}
 for i,props in ipairs(morph:sample(0))do nodes[i]=root:path{width=256,height=256,data=props.data,fill=props.fill}end
 return function(ctx)
  local t=lc.animation.ping_pong(ctx.time,4)
  for i,props in ipairs(morph:sample(t))do nodes[i]:set(props)end
 end
end}
