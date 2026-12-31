-- Clipping a counter creates touching contours; short diagonals exercise
-- antialiasing without hiding the edge behind a thick stroke or a background.
local M=Layercake
return M.composition{width=640,height=260,fps=30,duration_in_frames=120,inputs={
 kind=M.inputs.enum{choices={'glyphs','lines','fills','zero-fills','topology','minified','animated-strokes','gradient-stops'},default='glyphs'},
 offset=M.inputs.number{default=0,min=0,max=1},
 angle=M.inputs.number{default=0,min=-45,max=45},
 segments=M.inputs.number{default=4,min=4,max=63},
 zoom=M.inputs.number{default=1,min=1,max=1.5},
 wide=M.inputs.boolean{default=false},
},setup=function(scene,inputs)
 if inputs.kind=='gradient-stops' then
  -- The second path exceeds the direct brush's stop limit. Both paths
  -- should keep sharp gradients when magnified from normalized coordinates.
  local path=M.path():move_to(0,0):line_to(1,0):line_to(1,.5):line_to(0,.5):close()
  for i,count in ipairs{16,17} do
   local stops={}
   for j=1,count do stops[j]=j%2==0 and '#ffffff' or '#000000' end
   local parent=scene:group{x=32+(i-1)*320,y=64,scale=256}
   parent:path{data=path,gradient='linear-gradient('..table.concat(stops,', ')..')',
    gradient_start_x=0,gradient_start_y=0,gradient_end_x=1,gradient_end_y=0}
  end
 elseif inputs.kind=='animated-strokes' then
  local lines,curves={},{}
  local counts={53,72,131}
  local ranges={{0,.35},{.14,.74},{.7,.14},{0,1},{.14,.74},{0,.35}}
  for i,join in ipairs{'miter','round','bevel'} do
   local cap=({'butt','round','square'})[i]
   local y=42+(i-1)*86
   lines[i]=scene:path{x=12,y=y,fill='transparent',stroke='white',
    stroke_width=i+.5,stroke_cap=cap,stroke_join=join}
   curves[i]=scene:path{x=340,y=y,fill='transparent',stroke='white',
    stroke_width=4,stroke_cap=cap,stroke_join=join}
  end
  return function(ctx)
   local frame=ctx.frame%#ranges
   local range=ranges[frame+1]
   for i,n in ipairs(counts) do
    -- Different segment counts exercise independent bounds and prefix buffers
    -- in the same frame. Dense bends need more than two indices per tile.
    local path=M.path():move_to(0,0)
    for j=1,n do
     path:line_to(285*j/n,18*math.sin(j*.48+frame*.3)+(j%11==4 and 10 or 0))
    end
    lines[i]:set{data=path,x=12+frame*.25,trim_end=i==2 and frame==3 and .6 or 1}
    -- Reuse the same curve with changing trims, switch through wrapped and
    -- full strokes, then change the control points at an earlier trim range.
    local bend=frame==4 and -36 or 36
    curves[i]:set{data=M.path():move_to(0,0):cubic_to(30,-36,85,bend,120,0)
      :line_to(145,18):cubic_to(180,-24,225,30,270,0),
     trim_start=range[1],trim_end=range[2]}
   end
  end
 end
 if inputs.kind=='minified' then
  -- A local two-unit quad margin becomes less than a pixel when scaled down.
  for _,transform in ipairs{
   {x=100.65,y=25.65,scale_x=.05,scale_y=.05},
   {x=210.65,y=25.65,scale_x=.025,scale_y=.08},
   {x=330.65,y=45.65,scale_x=.05,scale_y=.05,rotation=23},
   {x=460.65,y=70.65,scale_x=.01,scale_y=.065,rotation=17,skew_x=30,skew_y=-8},
  }do scene:group(transform):path{data='M0 0 L1000 0 L1000 1000 L0 1000 Z',fill='white',stroke_width=0}end
  return
 end
 if inputs.kind=='topology' then
  -- Line contours must retain holes, winding cancellation and self-crossings.
  for _,data in ipairs{
   'M20 20 L180 20 L180 230 L20 230 Z M60 60 L60 190 L140 190 L140 60 Z',
   'M220 20 L380 20 L380 230 L220 230 Z M220 20 L220 230 L380 230 L380 20 Z',
   'M420 30 L600 230 L420 230 L600 30 Z',
  }do scene:path{data=data,fill='#80ffffff',stroke_width=0}end
  return
 end
 if inputs.wide then
  local points={}
  for index=0,inputs.segments do
   points[#points+1]=1000*index/inputs.segments;points[#points+1]=index%2==0 and 0 or 300
  end
  if inputs.kind=='fills' then
   for index=inputs.segments,0,-1 do
    points[#points+1]=1000*index/inputs.segments;points[#points+1]=index%2==0 and 320 or 340
   end
  end
  scene:group{x=(40+inputs.offset)*inputs.zoom,y=(60+inputs.offset)*inputs.zoom,rotation=inputs.angle,scale_x=inputs.zoom,scale_y=inputs.zoom}:path{
   data=M.geometry.polyline(points,inputs.kind=='fills'),fill=inputs.kind=='fills' and 'white' or 'transparent',
   stroke=inputs.kind=='fills' and 'transparent' or 'white',stroke_width=2,
   stroke_cap='round',stroke_join='round'}
  return
 end
 if inputs.kind=='glyphs' then
  for i,char in ipairs{'O','B','8','Q'} do
   local shape=M.text.shapes(char,{font_family='DejaVu Sans Mono',font_size=112,font_weight=700})
   local b=shape.ink_bounds;local middle=b.y+b.height/2
   for row,part in ipairs{'top','bottom'} do
    local y=part=='top' and b.y-1 or middle
    local path=shape.path:clip_rect(b.x-1,y,b.width+2,b.height/2+1)
    local group=scene:group{x=40+(i-1)*150+inputs.offset,y=15+(row-1)*125+inputs.offset,
      rotation=inputs.angle,scale_x=1.07,scale_y=.93}
    group:path{x=-b.x,y=-b.y,data=path,fill='white'}
   end
  end
 else
  local lines={
   {10,95,150,12,285,80,420,19,540,85},
   {10,15,150,101,285,30,420,85,540,12},
  }
  if inputs.kind=='zero-fills' then
   lines={{10,110,100,100,190,110,280,110,370,95,460,110,540,90},
    {10,110,100,100,190,110,280,110,370,95,460,110,540,90}}
  elseif inputs.segments~=4 then
   lines={{},{}}
   for index=0,inputs.segments do
    local x=10+530*index/inputs.segments;local y=index%2==0 and 95 or 12
    for row=1,2 do
     local points=lines[row];points[#points+1]=x;points[#points+1]=row==1 and y or 107-y
    end
   end
  end
  for i,points in ipairs(lines) do
   local group=scene:group{x=22+inputs.offset,y=18+(i-1)*120+inputs.offset,
      rotation=inputs.angle,scale_x=1.07,scale_y=.93}
   if inputs.kind=='zero-fills' then
    for index=#points-1,1,-2 do points[#points+1]=points[index];points[#points+1]=110 end
   elseif inputs.kind=='fills' then
    points[#points+1]=540;points[#points+1]=110
    points[#points+1]=10;points[#points+1]=110
   end
   group:path{data=M.geometry.polyline(points,inputs.kind=='fills' or inputs.kind=='zero-fills'),fill=inputs.kind=='lines' and 'transparent' or 'white',
     stroke=inputs.kind=='lines' and 'white' or 'transparent',
     stroke_width=2,stroke_cap='round',stroke_join='round'}
  end
 end
end}
