
return function(M,H)
local P=require('layercake.motion_props_helpers')(M,H)
local pi,tau=math.pi,2*math.pi
local common={x=true,y=true,width=true,height=true,opacity=true,name=true,font_size=true,font_family=true,font_weight=true,
 at=true,duration=true,progress=true,background_color=true,border_color=true,text_color=true,muted_color=true,title=true}
local function fields(s,allowed,label)
 assert(type(s)=='table',(label or 'record')..' must be a table')
 for key in pairs(s)do assert(allowed[key],'unsupported '..(label or 'record')..' field: '..tostring(key))end
end
local function options(s,allowed)
 for key in pairs(s)do assert(common[key] or allowed[key],'unsupported signal option: '..tostring(key))end
end
local function text(s,t,value,x,y,w,h,color,scale,align,weight)
 return P.text(value,x,y,w,h,t,{font_family=s.font_family or t.font_family,
  font_size=math.max(8,math.floor((s.font_size or 16)*(scale or 1)+.5)),font_weight=weight or s.font_weight or 600,
  color=color,align=align or 'left'})
end
local function colors(s,t)
 return{background=P.color(s.background_color,t.surface),border=P.color(s.border_color,t.border),
  text=P.color(s.text_color,t.foreground),muted=P.color(s.muted_color,t.muted)}
end
local function panel(n,w,h)
 return n:rectangle{width=w,height=h,radius=math.min(w,h)*.035,stroke_width=1.2}
end
local function stroke(n,width)
 return n:path{fill='#00000000',stroke_width=width or 1.5,stroke_cap='round',stroke_join='round'}
end
local function connectPanel(p,bind)
 bind(p.panel,function(v)return{fill=v.colors.background,stroke=v.colors.border}end)
 bind(p.title,function(v)return v.title end)
end
local function circle(cx,cy,r)
 return ('M %.10g %.10g A %.10g %.10g 0 1 1 %.10g %.10g A %.10g %.10g 0 1 1 %.10g %.10g Z')
  :format(cx+r,cy,r,r,cx-r,cy,r,r,cx+r,cy)
end

local targetDefaults={{id='echo-1',x=.48,y=-.38,label='A-07',strength=.95},
 {id='echo-2',x=-.55,y=.18,label='B-12',strength=.8},{id='echo-3',x=.18,y=.68,label='C-03',strength=.65},
 {id='echo-4',x=-.21,y=-.72,label='D-21',strength=.9}}
local function targets(s)
 local a=P.records(s.targets,'targets',targetDefaults,0,24)
 for _,v in ipairs(a)do
  fields(v,{id=true,x=true,y=true,label=true,strength=true},'target')
  local x,y=P.number(v.x,'target x',nil,-1,1),P.number(v.y,'target y',nil,-1,1)
  assert(x*x+y*y<=1,'target must lie inside the unit radar circle')
  P.string(v.label,'target label',v.id);P.number(v.strength,'target strength',1,0,1)
 end;return a
end
local radarOptions={targets=true,rings=true,sweeps=true,start_angle=true,echo_decay=true,scan_width=true,target_size=true,
 scope_color=true,grid_color=true,sweep_color=true,target_color=true,show_labels=true}
local function radarGeometry(w,h)return w*.5,h*.54,math.min(w*.42,h*.365)end
H.named('radar_scope',function(parent,o,t)
 local c=P.build(parent,o,t,600,440,280,240,function(s,ctx,w,h,initial)
  options(s,radarOptions);local records=targets(s);P.same_records(records,targets(initial),'targets')
  local rings=P.integer(s.rings,'rings',4,2,8);local elapsed,duration=P.elapsed(s,ctx,6,.5);local p=elapsed/duration
  local turns=P.number(s.sweeps,'sweeps',2,.1,12);local start=P.number(s.start_angle,'start_angle',-90,-3600,3600)*pi/180
  local decay=P.number(s.echo_decay,'echo_decay',1.8,.01,30);local width=P.number(s.scan_width,'scan_width',38,5,90)*pi/180
  local size=P.number(s.target_size,'target_size',4,1,12);local show=P.boolean(s.show_labels,'show_labels',true)
  local cx,cy,r=radarGeometry(w,h);local a=start+tau*turns*p
  local v={colors=colors(s,t),scope=P.color(s.scope_color,'#091e21'),grid=P.color(s.grid_color,'#2d665d'),
   beam=P.color(s.sweep_color,'#7fefbd'),target=P.color(s.target_color,'#baffd5'),rings={},trail={},targets={}}
  v.title=text(s,t,P.string(s.title,'title','RADAR / SHORT RANGE'),w*.055,h*.035,w*.75,h*.07,v.colors.text,.8)
  v.readout=text(s,t,('%03d°  ·  %d RETURNS'):format(math.floor(((a*180/pi)%360)+.5)%360,#records),w*.08,h*.925,w*.84,h*.045,v.colors.muted,.68,'center')
  v.sweep={data=P.path{{cx,cy},{cx+math.cos(a)*r,cy+math.sin(a)*r}},stroke=v.beam,opacity=.92}
  for i=1,rings do local radius=r*i/rings;v.rings[i]={data=circle(cx,cy,radius),stroke=v.grid,opacity=i==rings and .9 or .48}end
  for i=1,12 do
   local from=a-width*i/12;local to=from+width/12+.0005
   v.trail[i]={data=P.path({{cx,cy},{cx+r*math.cos(from),cy+r*math.sin(from)},{cx+r*math.cos(to),cy+r*math.sin(to)}},true),fill=v.beam,opacity=.17*(1-(i-1)/12)^1.6}
  end
  for i,record in ipairs(records)do
   local x,y=cx+record.x*r,cy+record.y*r;local phase=((math.atan(record.y,record.x)-start)%tau)/tau
   local travel=turns*p;local since=travel>=phase and (travel-phase)%1 or nil
   local alpha=since and math.exp(-(since*duration/turns)/decay)*P.number(record.strength,'target strength',1,0,1) or 0
   if p==0 then alpha=0 end
   local glow=size*(2.8+(1-alpha)*1.3)
   local label=text(s,t,P.string(record.label,'target label',record.id),P.clamp(x+size*2,w*.03,w*.79),P.clamp(y-14,h*.12,h*.84),w*.18,20,v.target,.7)
   label.opacity=show and math.min(1,alpha*1.8) or 0
   v.targets[i]={blip={x=x-size,y=y-size,width=size*2,height=size*2,fill=v.target,opacity=alpha},
    halo={x=x-glow,y=y-glow,width=glow*2,height=glow*2,fill=v.target,opacity=alpha*.11},label=label}
  end
  return v
 end,function(n,w,h,initial)
  local cx,cy,r=radarGeometry(w,h);local p={panel=panel(n,w,h),title=P.label(n,t),rings={},trail={},targets={}}
  p.scope=n:ellipse{x=cx-r,y=cy-r,width=r*2,height=r*2}
  p.crosshair=stroke(n,1);p.crosshair:set{data=P.path{{cx-r,cy},{cx+r,cy}}..' '..P.path{{cx,cy-r},{cx,cy+r}}}
  for i=1,P.integer(initial.rings,'rings',4,2,8)do p.rings[i]=stroke(n,1.2)end
  for i=1,12 do p.trail[i]=n:path{}end;p.sweep=stroke(n,1.7)
  for i,record in ipairs(targets(initial))do p.targets[i]={id=record.id,halo=n:ellipse{},blip=n:ellipse{},label=P.label(n,t)}end
  p.readout=P.label(n,t);return p
 end,function(p,bind)
  connectPanel(p,bind);bind(p.scope,function(v)return{fill=v.scope}end)
  bind(p.crosshair,function(v)return{stroke=v.grid,opacity=.35}end)
  for i,node in ipairs(p.rings)do bind(node,function(v)return v.rings[i]end)end
  for i,node in ipairs(p.trail)do bind(node,function(v)return v.trail[i]end)end
  bind(p.sweep,function(v)return v.sweep end);bind(p.readout,function(v)return v.readout end)
  for i,target in ipairs(p.targets)do for _,key in ipairs{'halo','blip','label'}do bind(target[key],function(v)return v.targets[i][key]end)end end
 end,{'rings'})
 local cx,cy,r=radarGeometry(c.layout.width,c.layout.height);c.layout.scope={x=cx,y=cy,radius=r};c.layout.target_count=#c.parts.targets
 c.parts.by_id={};for _,target in ipairs(c.parts.targets)do c.parts.by_id[target.id]=target end;return c
end)

local laneDefaults={{id='main',label='main',color='#83dfbf'},{id='feature',label='feature',color='#a995ef'},{id='release',label='release',color='#f2cb77'}}
local commitDefaults={{id='a1c2e3',lane='main',label='Initial commit'},
 {id='b2d3f4',lane='feature',parents={'a1c2e3'},label='Add feature'},
 {id='c3e4a5',lane='main',parents={'a1c2e3'},label='Refine core'},
 {id='d4f5b6',lane='feature',parents={'b2d3f4'},label='Polish details'},
 {id='e5a6c7',lane='main',parents={'c3e4a5','d4f5b6'},label='Merge feature'},
 {id='f6b7d8',lane='release',parents={'e5a6c7'},label='Release v1.0'}}
local function gitData(s)
 local lanes=P.records(s.lanes,'lanes',laneDefaults,1,5);local laneIds={}
 for i,lane in ipairs(lanes)do fields(lane,{id=true,label=true,color=true},'lane');P.string(lane.label,'lane label',lane.id)
  if lane.color~=nil then P.color(lane.color)end;laneIds[lane.id]=i end
 local commits=P.records(s.commits,'commits',commitDefaults,0,16);local seen={};local edges={}
 for i,commit in ipairs(commits)do
  fields(commit,{id=true,lane=true,parents=true,label=true,color=true},'commit')
  assert(laneIds[commit.lane],'commit lane must name an authored lane');P.string(commit.label,'commit label',commit.id)
  if commit.color~=nil then P.color(commit.color)end
  local parents=P.array(commit.parents==nil and {} or commit.parents,'commit parents',0,4);local unique={}
  for _,id in ipairs(parents)do
   P.string(id,'parent ID');assert(seen[id],'commit parents must name earlier commits')
   assert(not unique[id],'duplicate parent edge');unique[id]=true;edges[#edges+1]={from=seen[id],to=i}
  end;seen[commit.id]=i
 end;return lanes,commits,edges,laneIds
end
local gitOptions={lanes=true,commits=true,node_radius=true,line_width=true,show_ids=true,lane_color=true,lane_spacing=true}
local function gitPositions(w,h,lanes,commits,laneIds,spacing)
 local out={};for i,c in ipairs(commits)do out[i]={x=w*.09+(laneIds[c.lane]-1)*spacing,
  y=h*.88-(i-1)*h*.65/math.max(1,#commits-1)}end;return out
end
H.named('git_graph',function(parent,o,t)
 local laneSpacing
 local c=P.build(parent,o,t,720,460,360,260,function(s,ctx,w,h,initial)
  options(s,gitOptions);local lanes,commits,edges,laneIds=gitData(s);local oldLanes,oldCommits,oldEdges=gitData(initial)
  P.same_records(lanes,oldLanes,'lanes');P.same_records(commits,oldCommits,'commits');assert(#edges==#oldEdges,'Git edges are fixed')
  for i,commit in ipairs(commits)do
   assert(commit.lane==oldCommits[i].lane,'commit lanes are fixed')
   local a,b=commit.parents or {},oldCommits[i].parents or {};assert(#a==#b,'commit parents are fixed')
   for j,id in ipairs(a)do assert(id==b[j],'commit parents are fixed')end
  end
  assert(#commits<2 or h*.65/(#commits-1)>=18,'too many commit rows for this height')
  local p=P.progress(s,ctx,5.8,.5);local radius=P.number(s.node_radius,'node_radius',6,3,10)
  local lineWidth=P.number(s.line_width,'line_width',2.4,1,6);local show=P.boolean(s.show_ids,'show_ids',true)
  local spacing=P.number(s.lane_spacing,'lane_spacing',24,24,96);laneSpacing=spacing
  local labelX=w*.09+(#lanes-1)*spacing+24
  assert(labelX<=w*.60,'lane_spacing leaves too little room for commit labels')
  local pos=gitPositions(w,h,lanes,commits,laneIds,spacing)
  local v={colors=colors(s,t),commits={},edges={},lanes={}};local fallback=P.color(s.lane_color,t.accent)
  v.title=text(s,t,P.string(s.title,'title','COMMIT HISTORY'),w*.055,h*.035,w*.85,h*.065,v.colors.text,.85)
  local stride=h*.65/math.max(1,#commits-1);local row=math.min(38,stride*.9)
  local reveal,heads={},{}
  for i,commit in ipairs(commits)do
   reveal[i]=P.smooth((p*math.max(1,#commits)-(i-1))/.8)
   if reveal[i]>0 then heads[laneIds[commit.lane]]=i end
  end
  local badgeHeight=math.min(26,row*.9);local badgeLimit=math.min(132,(w*.95-labelX)*.4)
  for i,lane in ipairs(lanes)do
   local x=w*.09+(i-1)*spacing;local color=P.color(lane.color,fallback)
   local head=heads[i];local at=head and pos[head] or {y=h*.88};local q=head and reveal[head] or 0
   local label=text(s,t,P.string(lane.label,'lane label',lane.id),labelX+7,at.y-badgeHeight/2+1,
    badgeLimit-14,badgeHeight-2,color,.66,'center')
   local measured=M.text.measure_text(label.text,{width=100000,font_size=label.font_size,
    font_family=label.font_family,font_weight=label.font_weight,wrap='none'})
   local badgeWidth=math.min(badgeLimit,math.max(28,math.ceil(measured.width)+14))
   label.width=badgeWidth-14;label.opacity=q
   v.lanes[i]={line={data=P.path{{x,h*.21},{x,h*.91}},stroke=color,opacity=.12},
    badge={x=labelX,y=at.y-badgeHeight/2,width=badgeWidth,height=badgeHeight,radius=badgeHeight*.25,
     fill=v.colors.background,stroke=color,stroke_width=1,opacity=q},label=label}
  end
  for i,commit in ipairs(commits)do
   local lane=laneIds[commit.lane];local q=reveal[i];local at=pos[i];local color=P.color(commit.color,P.color(lanes[lane].color,fallback))
   local x=labelX+(heads[lane]==i and v.lanes[lane].badge.width+8 or 0)
   local ids=show and stride>=36
   local label=text(s,t,P.string(commit.label,'commit label',commit.id),x,at.y-row*(ids and .58 or .5),w*.95-x,row*(ids and .58 or 1),v.colors.text,.9)
   label.opacity=q
   local id=text(s,t,commit.id,x,at.y+row*.04,w*.95-x,row*.40,v.colors.muted,.58);id.opacity=ids and q or 0
   v.commits[i]={dot={x=at.x-radius,y=at.y-radius,width=radius*2,height=radius*2,fill=color,opacity=q},
    core={x=at.x-radius*.43,y=at.y-radius*.43,width=radius*.86,height=radius*.86,fill=v.colors.background,opacity=q},label=label,id=id}
  end
  for i,edge in ipairs(edges)do
   local a,b=pos[edge.from],pos[edge.to];local middle=(a.y+b.y)/2
   local data=('M %.10g %.10g C %.10g %.10g %.10g %.10g %.10g %.10g'):format(a.x,a.y,a.x,middle,b.x,middle,b.x,b.y)
   local lane=lanes[laneIds[commits[edge.to].lane]]
   v.edges[i]={data=data,stroke=P.color(lane.color,fallback),stroke_width=lineWidth,trim_end=P.smooth((p*math.max(1,#commits)-(edge.to-1))/.8),opacity=.8}
  end
  return v
 end,function(n,w,h,initial)
  local lanes,commits,edges=gitData(initial);local p={panel=panel(n,w,h),title=P.label(n,t),lanes={},commits={},edges={},by_id={}}
  for i=1,#lanes do p.lanes[i]={line=stroke(n,1),badge=n:rectangle{},label=P.label(n,t)}end
  for i=1,#edges do p.edges[i]=stroke(n)end
  for i,commit in ipairs(commits)do
   local node={dot=n:ellipse{},core=n:ellipse{},label=P.label(n,t),id=P.label(n,t)};p.commits[i]=node;p.by_id[commit.id]=node
  end;return p
 end,function(p,bind)
  connectPanel(p,bind)
  for i,lane in ipairs(p.lanes)do for _,key in ipairs{'line','badge','label'}do bind(lane[key],function(v)return v.lanes[i][key]end)end end
  for i,node in ipairs(p.edges)do bind(node,function(v)return v.edges[i]end)end
  for i,commit in ipairs(p.commits)do for _,key in ipairs{'dot','core','label','id'}do bind(commit[key],function(v)return v.commits[i][key]end)end end
 end,{'lane_spacing'})
 c.layout.lane_spacing=laneSpacing
 c.layout.commit_count=#c.parts.commits;c.layout.lane_count=#c.parts.lanes;c.layout.edge_count=#c.parts.edges;return c
end)

end
