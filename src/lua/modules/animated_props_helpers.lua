
return function(M,H)
local P=require('layercake.motion_props_helpers')(M,H)
local A=setmetatable({},{__index=P})
local common={x=true,y=true,width=true,height=true,opacity=true,name=true,font_size=true,font_family=true,font_weight=true,at=true,duration=true,progress=true}
function A.options(s,allowed,name)
 for k in pairs(s)do assert(common[k] or allowed[k],'unsupported '..name..' option: '..tostring(k))end
end
function A.fields(s,allowed,name)
 assert(type(s)=='table',name..' must be a record')
 for k in pairs(s)do assert(allowed[k],name..' has an unknown field: '..tostring(k))end
end
function A.choice(v,key,default,values)v=P.string(v,key,default);assert(values[v],key..' is invalid');return v end
function A.seed(s)return P.integer(s.seed,'seed',17,0,2147483646)end
function A.shade(c,f)
 local rgb={};for i=4,8,2 do rgb[#rgb+1]=math.floor(P.clamp(tonumber(c:sub(i,i+1),16)*f,0,255)+.5)end
 return ('#%s%02x%02x%02x'):format(c:sub(2,3),table.unpack(rgb))
end
function A.noise(seed,time,frequency,salt)
 local q=time*frequency;local i=math.floor(q);local u=P.smooth(q-i)
 return (P.random(seed,i*31+salt)*(1-u)+P.random(seed,(i+1)*31+salt)*u)*2-1
end
function A.snap(elapsed,boundaries,s,ctx)
 local scale=math.max(math.abs(ctx.time or 0),math.abs(ctx.global_time or 0),math.abs(s.at or .5),math.abs(elapsed))
 local best,distance
 for _,at in ipairs(boundaries)do
  local d=math.abs(elapsed-at);local tolerance=8*2^-52*math.max(scale,math.abs(at))
  if d<=tolerance and (not distance or d<distance)then best,distance=at,d end
 end
 return best or elapsed
end
function A.schedule(records,key,defaults,duration,fields,minCount,maxCount)
 local values=P.records(records,key,defaults,minCount or 1,maxCount or 16);local last=-1
 for i,v in ipairs(values)do
  A.fields(v,fields,key..' entry');local at=P.number(v.at,key..' at',nil,0,duration)
  assert(at>last,key..' times must be strictly increasing');last=at
 end;return values
end
function A.node_path(n)return n:path{fill='#00000000',stroke_width=0,stroke_cap='round',stroke_join='round'}end
function A.bind(parts,bind,keys,select)
 for _,key in ipairs(keys)do bind(parts[key],function(v)return(select and select(v)or v)[key]end)end
end
function A.arc(cx,cy,r,a,b)
 local x,y=cx+r*math.cos(a),cy+r*math.sin(a);local xx,yy=cx+r*math.cos(b),cy+r*math.sin(b)
 return ('M %.9g %.9g A %.9g %.9g 0 %d 1 %.9g %.9g'):format(x,y,r,r,b-a>math.pi and 1 or 0,xx,yy)
end
function A.text_cache(t)
 local cache,order={},{}
 return function(s,value,x,y,w,h,color,px,align)
  value=P.string(value,'text');local family=s.font_family or t.font_family;local weight=s.font_weight or 600
  local font=math.max(1,math.floor(px or s.font_size or 16));align=align or 'center'
  local key=table.concat({value,family,weight,font,w,h,align},'\1');local fitted=cache[key]
  if not fitted then
   local f=M.text.fit_text(value,{width=w,height=h,font_family=family,font_weight=weight,min_font_size=1,max_font_size=font,wrap='none',max_lines=1})
   fitted={text=f.text,width=w,height=h,font_size=f.font_size,font_family=family,font_weight=weight,text_align=align,vertical_align='center',wrap='none'}
   if #order>=128 then cache[table.remove(order,1)]=nil end;cache[key]=fitted;order[#order+1]=key
  end
  local out={};for k,v in pairs(fitted)do out[k]=v end;out.x,out.y,out.color=x,y,color;return out
 end
end
-- Roll back the newly attached component root if construction fails.
function A.build(parent,...)
 local actual=parent.root or parent;local count=#actual.children
 local result=table.pack(pcall(P.build,parent,...))
 if not result[1]then for i=#actual.children,count+1,-1 do actual.children[i]=nil end;error(result[2],0)end
 return table.unpack(result,2,result.n)
end
return A
end
