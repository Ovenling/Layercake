
return function(M,H)
local named,finite,size,rect,root=H.named,H.finite,H.size,H.rect,H.root
local function asset(value,label)
  assert(type(value)=='string' and value:find('%S'),label..' must be an image source')
  return value
end
local function nonnegative(value,label,fallback)
  local n=finite(value,label,fallback)
  assert(n>=0,label..' must be non-negative');return n
end
named('icon',function(parent,o,t)
  local w,h=size(o,'width',24),size(o,'height',o.width or 24)
  local symbol=o.symbol or o.name or 'dot'
  assert(type(symbol)=='string','Lucide icon name must be a string')
  local data,filled=M._lucide_path(symbol)
  local thickness=size(o,'stroke_width',2)
  local n=root(parent,o,w,h)
  local canvas=n:group{width=24,height=24,scale_x=w/24,scale_y=h/24}
  local color=o.color or t.foreground
  local path=canvas:path{data=data,stroke=color,stroke_width=thickness,
    stroke_cap='round',stroke_join='round'}
  local fill=filled and canvas:path{data=filled,fill=color} or nil
  return {root=n,parts={icon=n,path=path,fill=fill},symbol=symbol}
end)
named('qr_code',function(parent,o,t)
  local d=size(o,'width',220)
  local quiet=nonnegative(o.quiet_zone,'quiet_zone',4)
  local shape=o.cell_shape or (o.cell_image and 'image') or (o.cell_path and 'path') or 'square'
  assert(shape=='square' or shape=='rounded' or shape=='circle' or shape=='diamond' or
    shape=='triangle' or shape=='hexagon' or shape=='star' or shape=='image' or shape=='path','unknown QR cell_shape: '..tostring(shape))
  local gap=size(o,'cell_gap',0)
  local rounding=o.cell_rounding~=nil and size(o,'cell_rounding',0) or nil
  local rounded=shape=='rounded' or (rounding and rounding>0)
  local mode=o.rounding_mode or (rounded and gap==0 and 'continuous' or 'cell')
  assert(mode=='cell' or mode=='continuous','QR rounding_mode must be cell or continuous')
  assert(mode~='continuous' or gap==0,'continuous QR rounding requires cell_gap=0')
  local cellStroke=size(o,'cell_border_width',0)
  local outlineWidth=shape~='image' and o.cell_border_color and cellStroke or 0
  local border=size(o,'border_width',0)
  local borderRadius=size(o,'border_radius',0)
  local centerSize=size(o,'center_size',d*.10)
  local centerPadding=size(o,'center_padding',1)
  local centerRadius=size(o,'center_radius',0)
  assert(centerSize+centerPadding*2<=d or o.center_image==nil,
    'QR center image and padding must fit inside its width')
  if o.center_image then asset(o.center_image,'QR center_image') end
  if shape=='image' then asset(o.cell_image,'QR cell_image') end
  if shape=='path' then
    assert(type(o.cell_path)=='string' and o.cell_path:find('%S'),'QR cell_path must be SVG path data')
  end
  local view=o.cell_viewbox or {x=0,y=0,width=1,height=1}
  assert(type(view)=='table','QR cell_viewbox must be a table')
  local vx,vy=finite(view.x,'cell_viewbox x',0),finite(view.y,'cell_viewbox y',0)
  local vw,vh=finite(view.width,'cell_viewbox width',1),finite(view.height,'cell_viewbox height',1)
  assert(vw>0 and vh>0,'QR cell_viewbox dimensions must be positive')
  local value=o.value or o.url or 'https://example.com'
  assert(o.error_correction==nil or type(o.error_correction)=='string','QR error_correction must be L, M, Q, or H')
  local level=o.error_correction or (o.center_image and 'H' or 'L')
  assert(level=='L' or level=='M' or level=='Q' or level=='H','QR error_correction must be L, M, Q, or H')
  local matrix=M._qr_matrix(value,level)
  local pixel=d/(matrix.size+quiet*2)
  local clear
  if o.center_image then
    assert(d>0,'QR with a center image must have positive width')
    for attempt=1,40 do
      pixel=d/(matrix.size+quiet*2)
      local radius=rounding or (shape=='rounded' and pixel*.18 or 0)
      local connected=mode=='continuous' and (shape=='square' or shape=='rounded')
      -- A quadratic corner fillet extends r/4 diagonally into the empty area.
      local margin=(connected and math.min(radius,pixel/2)/4 or 0)+outlineWidth/2
      local modules=math.ceil((centerSize+centerPadding*2+margin*2)/pixel)
      if modules%2==0 then modules=modules+1 end
      assert(modules<=matrix.size,'QR center clearance must fit inside its symbol')
      local first=(matrix.size-modules)/2
      local safe=true
      for y=first+1,first+modules do
        if matrix.functions[y]:sub(first+1,first+modules):find('1',1,true) then safe=false;break end
      end
      if safe then
        clear={module_x=first,module_y=first,modules=modules,
          x=(first+quiet)*pixel,y=(first+quiet)*pixel,width=modules*pixel,height=modules*pixel}
        break
      end
      assert(matrix.version<40,'QR center clearance overlaps control patterns; reduce center_size or center_padding')
      matrix=M._qr_matrix(value,level,matrix.version+1)
    end
    assert(clear,'QR center clearance overlaps control patterns')
  end
  local pathOptions={cell_shape=shape,cell_gap=gap,
    cell_rounding=rounding,rounding_mode=mode,error_correction=level,version=matrix.version,
    clear_x=clear and clear.module_x or 0,clear_y=clear and clear.module_y or 0,
    clear_width=clear and clear.modules or 0,clear_height=clear and clear.modules or 0,
    protect_x=clear and (d-centerSize)/2-centerPadding or 0,
    protect_y=clear and (d-centerSize)/2-centerPadding or 0,
    protect_width=clear and centerSize+centerPadding*2 or 0,
    protect_height=clear and centerSize+centerPadding*2 or 0,
    cell_path=o.cell_path,view_x=vx,view_y=vy,view_width=vw,view_height=vh}
  local data=M._qr_path(value,d,quiet,pathOptions)
  local n=root(parent,o,d,d)
  local color=o.foreground or o.color or '#000000'
  local background=o.background or '#ffffff'
  local surface=rect(n,0,0,d,d,background,borderRadius,
    {stroke=o.border_color,stroke_width=border})
  local parts={surface=surface,modules={},cells={}}
  if o.center_image then
    parts.center_surface=rect(n,clear.x,clear.y,clear.width,clear.height,
      o.center_background or background,centerRadius)
  end
  local path=n:path{data=data,fill=color,
    stroke=not clear and o.cell_border_color or nil,stroke_width=clear and 0 or cellStroke}
  parts.path=path;parts.modules[1]=path
  if clear and outlineWidth>0 then
    pathOptions.outline_width=outlineWidth
    parts.cell_border=n:path{data=M._qr_path(value,d,quiet,pathOptions),fill=o.cell_border_color}
    parts.modules[#parts.modules+1]=parts.cell_border
  end
  if shape=='image' then
    local cellSize=math.max(0,pixel-gap)
    for y,row in ipairs(matrix.cells) do for x=1,matrix.size do
      local hidden=clear and x-1>=clear.module_x and x-1<clear.module_x+clear.modules and
        y-1>=clear.module_y and y-1<clear.module_y+clear.modules
      if row:sub(x,x)=='1' and not hidden then
        local cell=n:image{src=o.cell_image,x=(x-1+quiet)*pixel+gap/2,
          y=(y-1+quiet)*pixel+gap/2,width=cellSize,height=cellSize,fit='contain'}
        parts.cells[#parts.cells+1]=cell;parts.modules[#parts.modules+1]=cell
      end
    end end
  end
  if o.center_image then
    local a=(d-centerSize)/2
    parts.center_image=n:image{src=o.center_image,x=a,y=a,width=centerSize,height=centerSize,fit='contain'}
  end
  return {root=n,parts=parts,error_correction=level,version=matrix.version,
    module_size=pixel,center_bounds=clear}
end)
end
