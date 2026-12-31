local M = Layercake
return M.composition {setup = function(scene)
 local mechanical_odometer = scene.add:mechanical_odometer {width=640,height=400,duration=6,digits=6, fractional_digits=2, from=999.95, to=1000.15}
 local completion_mechanical_odometer = scene.add:mechanical_odometer {}
 local state_mechanical_odometer = mechanical_odometer:set_state {}
 local tally_marks = scene.add:tally_marks {width=640,height=400,duration=6,count=23,capacity=40}
 local completion_tally_marks = scene.add:tally_marks {}
 local state_tally_marks = tally_marks:set_state {}
 local burning_fuse = scene.add:burning_fuse {width=640,height=400,duration=6,path=M.path():move_to(50,100):line_to(450,200),spark_count=24,burst_duration=0}
 local completion_burning_fuse = scene.add:burning_fuse {}
 local state_burning_fuse = burning_fuse:set_state {}
 local bad_count = scene.add:mechanical_odometer {digits='many'}
 local bad_tally = scene.add:tally_marks {count='lots'}
 local bad_path = scene.add:burning_fuse {path=false}
end}
