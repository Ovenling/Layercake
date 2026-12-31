
return function(M,H)
local P = require('layercake.motion_props_helpers')(M,H)
local common = {x=true,y=true,width=true,height=true,opacity=true,name=true,speed=true,phase=true}
local tau = 2*math.pi

local function options(s, allowed, name)
  for key in pairs(s) do
    assert(common[key] or allowed[key], 'unsupported '..name..' option: '..tostring(key))
  end
end

local function motion(s, ctx, defaultSpeed)
  local speed = P.number(s.speed,'speed',defaultSpeed,-8,8)
  return (ctx.time or 0)*speed, P.number(s.phase,'phase',0,0,1)
end

local function perspective(s, w, h)
  return w*P.number(s.vanishing_x,'vanishing_x',.5,.15,.85), h*P.number(s.horizon,'horizon',.54,.15,.85)
end

local function random(seed, index)
  -- Scramble adjacent indices so neighboring windows do not repeat a linear pattern.
  return P.random(seed,index*index+index*31)
end

local function palette(value, defaults)
  local colors = {}
  for i, color in ipairs(P.array(value == nil and defaults or value,'palette',1,8)) do
    colors[i] = P.color(color)
  end
  return colors
end

local function positions(value, defaults, name, minimum, maximum, capacity)
  local result, seen = {}, {}
  for i, entry in ipairs(P.array(value == nil and defaults or value,name,1,capacity)) do
    local p = P.number(entry,name..' position',nil,minimum,maximum)
    assert(not seen[p],name..' positions must be distinct')
    result[i], seen[p] = p, true
  end
  return result
end

local function build(parent, o, theme, view, create, connect, fixed)
  return P.build(parent,o,theme,1100,470,1,1,view,create,connect,fixed)
end

local function bindNodes(bind, nodes, view)
  for i, node in ipairs(nodes) do bind(node,function(v) return view(v)[i] end) end
end

local function quad(a,b,c,d)
  return P.path({a,b,c,d},true)
end

local cityOptions = {vanishing_x=true,horizon=true,buildings=true,rows=true,columns=true,seed=true,
  palette=true,facade_color=true,side_color=true}
local cityPalette = {'#ff4799','#9d55ff','#ff9358','#8ed8ff','#ffd9be'}

H.named('neon_city',function(parent,o,theme)
  return build(parent,o,theme,function(s,ctx,w,h,initial)
    options(s,cityOptions,'neon_city')
    local colors = palette(s.palette,cityPalette)
    assert(#colors == #(initial.palette or cityPalette),'palette count is fixed')
    local count = P.integer(s.buildings,'buildings',6,1,9)
    local rows = P.integer(s.rows,'rows',7,1,10)
    local columns = P.integer(s.columns,'columns',3,1,7)
    local seed = P.integer(s.seed,'seed',17,0,1000000)
    local facade = P.color(s.facade_color,'#24122e')
    local sidePaint = P.color(s.side_color,'#140c22')
    local cx, cy = perspective(s,w,h)
    local travel, phase = motion(s,ctx,.29)
    local step = (travel+phase)*count+.36
    local buildings = {}

    for side = 1, 2 do
      local direction = side == 1 and -1 or 1
      local streetX = direction*(w*.64+math.abs(cx-w*.5))
      for slot = 1, count do
        -- Keep the retained layers ordered far to near as a building advances into the next slot.
        local identity = (side-1)*count+(slot-1-math.floor(step))%count+1
        local depth = (slot-1+step%1)/count
        local from, to = depth+.05/count, depth+.83/count
        local wallHeight = h*(.82+.66*random(seed,identity*3))
        local relief = direction*w*(.035+.065*random(seed,identity*3+1))
        local fade = P.clamp(depth*count*2.2)
        local function point(z, level, inset)
          local scale = .005+1.085*z^2.32
          return {cx+(streetX+(inset or 0))*scale,cy+(h*.62-wallHeight*level)*scale}
        end

        local bins = {}
        for i = 1, #colors do bins[i] = {} end
        for row = 1, rows do
          local bottom = .13+.73*(row-1)/rows
          local top = bottom+.45/rows
          for column = 1, columns do
            local cell = identity*97+row*7+column
            if row == 1 and column == 1 or random(seed,cell) > .22 then
              local left = from+(to-from)*(.08+.88*(column-1)/columns)
              local right = left+(to-from)*.56/columns
              local color = 1+math.floor(random(seed+521,cell)*#colors)
              local bin = bins[color]
              bin[#bin+1] = quad(point(left,top),point(right,top),point(right,bottom),point(left,bottom))
            end
          end
        end

        local windows = {}
        for i, color in ipairs(colors) do
          windows[i] = {data=table.concat(bins[i],' '),fill=color,opacity=fade*(.38+.56*P.clamp(to))}
        end
        buildings[#buildings+1] = {
          face={data=quad(point(from,1),point(to,1),point(to,0),point(from,0)),fill=facade,opacity=fade},
          side={data=quad(point(to,1),point(to,1,relief),point(to,0,relief),point(to,0)),fill=sidePaint,opacity=fade},
          windows=windows,
        }
      end
    end
    return {buildings=buildings}
  end,function(n,_,_,initial)
    local buildings = {}
    for i = 1, 2*(initial.buildings or 6) do
      local b = {side=n:path{},face=n:path{},windows={}}
      for j = 1, #(initial.palette or cityPalette) do b.windows[j] = n:path{} end
      buildings[i] = b
    end
    return {buildings=buildings}
  end,function(p,bind)
    for i, b in ipairs(p.buildings) do
      bind(b.side,function(v) return v.buildings[i].side end)
      bind(b.face,function(v) return v.buildings[i].face end)
      bindNodes(bind,b.windows,function(v) return v.buildings[i].windows end)
    end
  end,{'buildings'})
end)

local laneOptions = {vanishing_x=true,horizon=true,lanes=true,dashes=true,road_width=true,
  dash_length=true,dash_width=true,color=true}
local laneDefaults = {-.78,-.24,.24,.78}

H.named('lane_flow',function(parent,o,theme)
  return build(parent,o,theme,function(s,ctx,w,h,initial)
    options(s,laneOptions,'lane_flow')
    local centers = positions(s.lanes,laneDefaults,'lanes',-1,1,8)
    assert(#centers == #(initial.lanes or laneDefaults),'lane count is fixed')
    local count = P.integer(s.dashes,'dashes',8,2,16)
    local spread = w*.5*P.number(s.road_width,'road_width',.93,.05,1.5)
    local dashLength = P.number(s.dash_length,'dash_length',.47,.05,.95)/count
    local halfWidth = w*.5*P.number(s.dash_width,'dash_width',.009,.001,.08)
    local color = P.color(s.color,'#ffe5ec')
    local cx, cy = perspective(s,w,h)
    local travel, phase = motion(s,ctx,.38)
    local lanes = {}
    for i, center in ipairs(centers) do
      local dashes = {}
      for j = 1, count do
        local z = (travel+phase+(j-1)/count)%1
        local far, near = 1.10*z^2.4, 1.10*(z+dashLength)^2.4
        local farX, nearX = cx+center*spread*far, cx+center*spread*near
        local farY, nearY = cy+(h-cy)*far, cy+(h-cy)*near
        local a, b = halfWidth*math.max(.015,far), halfWidth*math.max(.015,near)
        dashes[j] = {data=quad({farX-a,farY},{farX+a,farY},{nearX+b,nearY},{nearX-b,nearY}),
          fill=color,opacity=P.clamp(z*12)*(.39+.59*P.clamp(far*1.7))}
      end
      lanes[i] = dashes
    end
    return {lanes=lanes}
  end,function(n,_,_,initial)
    local lanes = {}
    for i = 1, #(initial.lanes or laneDefaults) do
      local dashes = {}
      for j = 1, (initial.dashes or 8) do dashes[j] = n:path{} end
      lanes[i] = {dashes=dashes}
    end
    return {lanes=lanes}
  end,function(p,bind)
    for i, lane in ipairs(p.lanes) do bindNodes(bind,lane.dashes,function(v) return v.lanes[i] end) end
  end,{'dashes'})
end)

local ribbonOptions = {count=true,vanishing_x=true,horizon=true,length=true,thickness=true,slope=true,
  seed=true,palette=true,highlight_color=true}
local ribbonPalette = {'#ff388b','#ff713e','#ffbd6e','#ff226b','#e645ab'}

H.named('speed_ribbons',function(parent,o,theme)
  return build(parent,o,theme,function(s,ctx,w,h)
    options(s,ribbonOptions,'speed_ribbons')
    local count = P.integer(s.count,'count',14,1,32)
    local length = w*P.number(s.length,'length',.32,.05,.9)
    local thickness = h*P.number(s.thickness,'thickness',.045,.004,.18)
    local slope = P.number(s.slope,'slope',.16,-.75,.75)
    local seed = P.integer(s.seed,'seed',29,0,1000000)
    local colors = palette(s.palette,ribbonPalette)
    local highlight = P.color(s.highlight_color,'#ffd1cd')
    local cx, cy = perspective(s,w,h)
    local travel, phase = motion(s,ctx,.95)
    local ribbons = {}

    for i = 1, count do
      local direction = i%2 == 1 and -1 or 1
      local reach = direction < 0 and cx or w-cx
      local depth = .24+.76*random(seed,i*7)
      local progress = (travel*(.57+depth*.88)+phase+(i-1)/count)%1
      local span = length*(.52+depth*.65)*(.68+.45*progress)
      local width = math.min(span*.46,thickness*(.35+.90*depth)*(.66+.51*progress))
      local head = (reach+1.30*span)*progress-span*.25
      local tail = head-span
      local y = h*(.12+.76*(i-.5)/count+.12*(random(seed,i*7+1)-.5))
      local tilt = (y-cy)*slope*1.7/reach
      local fade = P.clamp(progress*9)*P.clamp((1-progress)*7)*(.54+.46*depth)
      local color = colors[1+(i-1)%#colors]

      local function band(a,b,girth,offset)
        local function point(d,dy) return {cx+direction*d,y+tilt*d+dy+offset} end
        local shoulder = b-math.min(girth*.86,(b-a)*.3)
        local mid = a+(b-a)*.42
        return P.path({point(a,0),point(mid,-girth*.34),point(shoulder,-girth*.5),point(b,0),
          point(shoulder,girth*.5),point(mid,girth*.32)},true)
      end

      ribbons[i] = {
        halo={data=band(tail-span*.045,head+width*.4,width*1.85,0),fill=color,opacity=fade*.17},
        body={data=band(tail,head,width,0),fill=color,opacity=fade*.92},
        core={data=band(tail+span*.32,head-width*.14,width*.24,-width*.11),fill=highlight,opacity=fade*.60},
      }
    end
    return {ribbons=ribbons}
  end,function(n,_,_,initial)
    local ribbons = {}
    for i = 1, (initial.count or 14) do ribbons[i] = {halo=n:path{},body=n:path{},core=n:path{}} end
    return {ribbons=ribbons}
  end,function(p,bind)
    for i, r in ipairs(p.ribbons) do
      for _, key in ipairs{'halo','body','core'} do bind(r[key],function(v) return v.ribbons[i][key] end) end
    end
  end,{'count'})
end)

local reflectionOptions = {vanishing_x=true,horizon=true,lights=true,segments=true,shimmer=true,seed=true}
local lightFields = {x=true,y=true,width=true,length=true,color=true,intensity=true}
local lightDefaults = {
  {x=.12,y=.56,width=.067,length=.43,color='#ff388e',intensity=.88},
  {x=.30,y=.55,width=.041,length=.31,color='#bc52ff',intensity=.63},
  {x=.51,y=.55,width=.026,length=.24,color='#ff5165',intensity=.55},
  {x=.69,y=.56,width=.054,length=.41,color='#ff974d',intensity=.94},
  {x=.86,y=.59,width=.051,length=.36,color='#fb3ba9',intensity=.76},
}

H.named('road_reflections',function(parent,o,theme)
  return build(parent,o,theme,function(s,ctx,w,h,initial)
    options(s,reflectionOptions,'road_reflections')
    local lights = P.array(s.lights == nil and lightDefaults or s.lights,'lights',1,10)
    assert(#lights == #(initial.lights or lightDefaults),'light count is fixed')
    local count = P.integer(s.segments,'segments',12,3,24)
    local shimmer = P.number(s.shimmer,'shimmer',.68,0,1)
    local seed = P.integer(s.seed,'seed',41,0,1000000)
    local cx, cy = perspective(s,w,h)
    local travel, phase = motion(s,ctx,.85)
    local reflections = {}

    for i, light in ipairs(lights) do
      assert(type(light) == 'table','light must be a table')
      for key in pairs(light) do assert(lightFields[key],'unsupported light field: '..tostring(key)) end
      local x = w*P.number(light.x,'light x',nil,0,1)
      local y = math.max(cy,h*P.number(light.y,'light y',cy/h,0,1))
      local width = w*P.number(light.width,'light width',.05,.003,.25)
      local length = math.min(h-y,h*P.number(light.length,'light length',.36,.01,.85))
      local intensity = P.number(light.intensity,'light intensity',1,0,1)
      local color = P.color(light.color,'#ff629f')
      local rate = .70+.65*random(seed,i*5)
      local offset = phase+random(seed,i*5+1)
      local angle = tau*(travel*rate+offset)
      local fineAngle = tau*(travel*rate*1.59+offset)
      local glints, glow = {}, {}

      for j = 1, count do
        local u = (j-1)/count
        local wave = math.sin(angle-tau*u*2.6)
        local smallWave = math.sin(fineAngle+j*1.46)
        local endU = u+(.67+.20*wave*shimmer)/count
        local a, b = y+length*u, y+length*endU
        local ripple = width*shimmer*(.27*wave+.19*smallWave)
        local x0 = x+(x-cx)*.27*u+ripple
        local x1 = x+(x-cx)*.27*endU+ripple+width*.11*shimmer*smallWave
        local half = width*(.23+.39*u)*(.83+.17*wave*shimmer)
        local function segment(scale)
          return quad({x0-half*scale,a},{x0+half*scale,a},{x1+half*scale*.86,b},{x1-half*scale*.86,b})
        end
        glints[j] = {data=segment(1),fill=color,
          opacity=intensity*(.83-.56*u)*(1-.28*shimmer+.27*shimmer*wave)}
        glow[j] = segment(1.72)
      end
      reflections[i] = {glow={data=table.concat(glow,' '),fill=color,opacity=intensity*.15},segments=glints}
    end
    return {reflections=reflections}
  end,function(n,_,_,initial)
    local reflections = {}
    for i = 1, #(initial.lights or lightDefaults) do
      local r = {glow=n:path{},segments={}}
      for j = 1, (initial.segments or 12) do r.segments[j] = n:path{} end
      reflections[i] = r
    end
    return {reflections=reflections}
  end,function(p,bind)
    for i, r in ipairs(p.reflections) do
      bind(r.glow,function(v) return v.reflections[i].glow end)
      bindNodes(bind,r.segments,function(v) return v.reflections[i].segments end)
    end
  end,{'segments'})
end)

local overheadOptions = {rows=true,dashes=true,dash_length=true,thickness=true,color=true}
local rowDefaults = {.29,.71}

H.named('overhead_lanes',function(parent,o,theme)
  return build(parent,o,theme,function(s,ctx,w,h,initial)
    options(s,overheadOptions,'overhead_lanes')
    local centers = positions(s.rows,rowDefaults,'rows',0,1,6)
    assert(#centers == #(initial.rows or rowDefaults),'row count is fixed')
    local count = P.integer(s.dashes,'dashes',6,2,16)
    local stride = w/count
    local length = stride*P.number(s.dash_length,'dash_length',.55,.05,.95)
    local thickness = h*P.number(s.thickness,'thickness',.023,.002,.20)
    local color = P.color(s.color,'#ffe0ef')
    local travel, phase = motion(s,ctx,.61)
    local rows = {}

    for i, center in ipairs(centers) do
      local dashes = {}
      local y = h*center-thickness*.5
      for j = 1, count+1 do
        -- The extra dash wraps one stride outside the viewport, keeping every visible dash full length.
        local offset = ((j-1+(i-1)*.41)/(count+1)-phase-travel)%1
        dashes[j] = {x=(offset*(count+1)-1)*stride,y=y,width=length,height=thickness,
          radius=math.min(length,thickness)*.08,fill=color}
      end
      rows[i] = dashes
    end
    return {rows=rows}
  end,function(n,_,_,initial)
    local rows = {}
    for i = 1, #(initial.rows or rowDefaults) do
      local dashes = {}
      for j = 1, (initial.dashes or 6)+1 do dashes[j] = n:rectangle{} end
      rows[i] = {dashes=dashes}
    end
    return {rows=rows}
  end,function(p,bind)
    for i, row in ipairs(p.rows) do bindNodes(bind,row.dashes,function(v) return v.rows[i] end) end
  end,{'dashes'})
end)

local signOptions = {count=true,planes=true,horizon=true,seed=true,palette=true,panel_color=true}
local signPalette = {'#ff529d','#7e9dff','#df60f5','#ff9350','#ff547e'}

local function signsInPlane(count,planes,plane)
  return count//planes+(plane <= count%planes and 1 or 0)
end

H.named('sign_parallax',function(parent,o,theme)
  return build(parent,o,theme,function(s,ctx,w,h)
    options(s,signOptions,'sign_parallax')
    local count = P.integer(s.count,'count',9,1,18)
    local planes = P.integer(s.planes,'planes',3,1,5)
    assert(count >= planes,'count must be at least planes')
    local horizon = P.number(s.horizon,'horizon',.56,.15,.85)
    local seed = P.integer(s.seed,'seed',53,0,1000000)
    local colors = palette(s.palette,signPalette)
    local panel = P.color(s.panel_color,'#25122e')
    local travel, phase = motion(s,ctx,.30)
    local signs = {}

    for plane = 1, planes do
      local depth = planes == 1 and .7 or (plane-1)/(planes-1)
      local slots = signsInPlane(count,planes,plane)
      for slot = 1, slots do
        local i = #signs+1
        local height = h*(.29+.44*depth)*(.86+.26*random(seed,i*9))
        local width = height*(.24+.10*random(seed,i*9+1))
        local y = h*(horizon+.25*depth+.14*(random(seed,i*9+2)-.5))-height
        local gap = (random(seed,i*9+3)-.5)*.14
        local progress = (travel*(.32+.68*depth)+phase+(slot-1)/slots+plane*.13+gap)%1
        local pad = width*.10
        local x = (1-progress)*(w+1.5*width)-1.25*width
        local color = colors[1+(i-1)%#colors]
        local stripePaths = {}
        for stripe = 1, 6 do
          local baseline = height*(.19+.106*(stripe-1))
          local rise, weight = width*.49, height*.046
          stripePaths[stripe] = quad({width*.14,baseline+rise},{width*.86,baseline},
            {width*.86,baseline+weight},{width*.14,baseline+rise+weight})
        end

        signs[i] = {
          root={x=x,y=y,width=width,height=height,opacity=.58+.40*depth},
          halo={x=-pad,y=-pad,width=width+2*pad,height=height+2*pad,radius=pad,fill=color,opacity=.19},
          panel={width=width,height=height,radius=width*.045,fill=panel},
          stripes={data=table.concat(stripePaths,' '),fill=color,opacity=.91},
          edge={width=width,height=height,radius=width*.045,stroke=color,stroke_width=height*.014,opacity=.89},
        }
      end
    end
    return {signs=signs}
  end,function(n,_,_,initial)
    local signs = {}
    local count, planes = initial.count or 9, initial.planes or 3
    for plane = 1, planes do
      for _ = 1, signsInPlane(count,planes,plane) do
        local root = n:group{}
        signs[#signs+1] = {root=root,plane=plane,halo=root:rectangle{},panel=root:rectangle{},
          stripes=root:path{},edge=root:rectangle{fill='#00000000'}}
      end
    end
    return {signs=signs}
  end,function(p,bind)
    for i, sign in ipairs(p.signs) do
      for _, key in ipairs{'root','halo','panel','stripes','edge'} do
        bind(sign[key],function(v) return v.signs[i][key] end)
      end
    end
  end,{'count','planes'})
end)
end
