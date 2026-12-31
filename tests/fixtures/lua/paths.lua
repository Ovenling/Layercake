assert(debug.getinfo(Layercake.path).what == "C")
 assert(debug.getinfo(Layercake.geometry.polyline).what == "C")
 local geometry=Layercake.path()
 assert(debug.getinfo(geometry.line_to).what == "C")
 for _, points in ipairs {{1}, {0,0,math.huge,1}, {0,"bad"}} do
   assert(not pcall(Layercake.geometry.polyline,points))
 end
 assert(not pcall(geometry.move_to,geometry,0/0,0))

 -- The same mutable path can be queried, cloned and then rebuilt. Neither
 -- the numeric scene snapshot nor a cached fill may follow a later edit.
 local M=Layercake --[[@as Layercake.FixtureApi]]
 local function square(p, x)
   return p:clear():move_to(x,0):line_to(x+20,0):line_to(x+20,20):line_to(x,20):close()
 end
 local shape=square(M.path(),0)
 assert(shape:contains_rect(5,5,4,4) and shape:bounds().x==0)
 local saved=shape:clone()
 square(shape,80)
 assert(not shape:contains_rect(5,5,4,4) and shape:contains_rect(85,5,4,4))
 assert(shape:bounds().x==80 and saved:bounds().x==0 and saved:contains_rect(5,5,4,4))
 local arc=M._path_from_svg('M0 0A5 5 0 0110 0')
 local sample=arc:sample(.5,{rotate=false})
 assert(math.abs(sample.x-5)<.01 and math.abs(sample.y+5)<.01 and sample.rotation==nil)
 for _,invalid in ipairs{'M0 0C1 2','M4 5A2 2 0 3 0 7 1','M0 0H1e999','M1 1Z3'} do
   assert(not pcall(M._path_from_svg,invalid))
 end
 local empty=M.path():move_to(2,7):sample(.9,{rotation_offset=13})
 assert(empty.x==2 and empty.y==7 and empty.rotation==13)
 local flow=M.path():move_to(750,590):cubic_to(842.5,590,842.5,650,935,650)
 local point=flow:sample(1-13/240)
 assert(math.abs(point.x-924.25930492132943)<1e-9 and math.abs(point.y-649.71573420092318)<1e-9)
 assert(math.abs(point.rotation-3.11146876010338)<1e-9)
 return Layercake.composition {setup=function(scene)
   scene:path {data=geometry,stroke="#ffffff",fill="#00000000"}
   return function(ctx)
     geometry:clear():move_to(0,0):line_to(ctx.frame,10)
       :quad_to(20,0,30,10):cubic_to(40,0,50,20,60,10):close()
   end
 end}
