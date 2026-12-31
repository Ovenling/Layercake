
return function(M,H)
local R=H.R
local named,finite,size,rect,label,line,root,component=H.named,H.finite,H.size,H.rect,H.label,H.line,H.root,H.component
local function dense(a,k,limit)
 assert(type(a)=='table',k..' must be a dense array');local count=0
 for i in pairs(a) do assert(type(i)=='number' and i%1==0 and i>=1,k..' must be a dense array');count=count+1 end
 assert(count==#a and count<=(limit or 32),k..' exceeds capacity or is sparse');return a
end
local function records(a,k,limit)
 local out,seen={},{};for i,v in ipairs(dense(a,k,limit)) do
 assert(type(v)=='table' and type(v.id)=='string' and v.id~='' and not seen[v.id],k..' require unique nonempty string IDs')
 seen[v.id]=true;out[i]=v end;return out
end
local function fixed(s,o,w,h,extra)
 assert((s.width==nil or s.width==w) and (s.height==nil or s.height==h),'layout dimensions are fixed')
 for _,k in ipairs(extra or {}) do assert(s[k]==o[k],k..' is fixed at construction') end
end
local function exact(a,initial,k)
 assert(#a==#initial,k..' count is fixed');for i,v in ipairs(a) do assert(v.id==initial[i].id,k..' IDs and order are fixed') end
end
local function str(v,k,d) if v==nil then return d or '' end;assert(type(v)=='string',k..' must be a string');return v end
local function num(v,k,d) return finite(v,k,d) end
local function pos(v,k,d) v=num(v,k,d);assert(v>=0,k..' must be nonnegative');return v end
local function card(parent,o,w,h,t) local n=root(parent,o,w,h);local bg=rect(n,0,0,w,h,o.background_color or t.surface,14);return n,bg end
named('metric_card',function(parent,o,t)
 local w,h=size(o,'width',320),size(o,'height',190);assert(w>=160 and h>=144,'metric_card requires at least 160 by 144 pixels')
 local n,bg=card(parent,o,w,h,t);local parts={background=bg}
 parts.title=label(n,'',18,12,w-36,26,t,14,t.muted)
 parts.value=label(n,'',18,43,w-36,52,t,34,t.foreground)
 parts.delta=label(n,'',18,95,w-36,24,t,14,t.success)
 parts.trend=n:path{stroke=t.accent,stroke_width=3,stroke_join='round',stroke_cap='round'}
 local maxPoints=o.max_points or 64;assert(type(maxPoints)=='number' and maxPoints%1==0 and maxPoints>=2 and maxPoints<=256,'max_points must be 2 to 256')
 local c,bind=component(n,parts,o,function(s)
 fixed(s,o,w,h,{'max_points'});local value=num(s.value,'value',0);local delta=num(s.delta,'delta',0)
 local points=dense(s.trend or {},'trend',maxPoints);local lo,hi=math.huge,-math.huge
 for _,v in ipairs(points) do v=num(v,'trend point');lo=math.min(lo,v);hi=math.max(hi,v) end
 if #points>0 then finite(hi-lo,'trend span') end
 local path={};for i,v in ipairs(points) do path[i]=(i==1 and 'M %g %g' or 'L %g %g'):format(18+(i-1)*(w-36)/math.max(1,#points-1),h-15-(v-lo)/math.max(1,hi-lo)*math.max(1,h-144)) end
 return {title=str(s.title,'title','Metric'),value=H.format(value,s),delta=(delta>0 and '+' or '')..H.format(delta,{decimals=s.delta_decimals or 1})..str(s.delta_suffix,'delta_suffix','%'),positive=delta>=0,path=table.concat(path,' ')}
 end)
 bind(parts.title,function(v)return{text=v.title}end);bind(parts.value,function(v)return{text=v.value}end)
 bind(parts.delta,function(v)return{text=v.delta,color=v.positive and t.success or t.error}end)
 bind(parts.trend,function(v)return{data=v.path}end);return c
end)
named('poll_results',function(parent,o,t)
 local function display(value)
  local function trim(v) return v:gsub('(%..-)0+$','%1'):gsub('%.$','') end
  if value>=1e6 then
   local mantissa,exponent=('%.2e'):format(value):match('^(.-)(e[+-]%d+)$')
   return trim(mantissa)..exponent
  end
  return trim(('%.2f'):format(value))
 end
 local initial=records(R.resolve(o.options or {}),'options',12);assert(#initial>0,'options cannot be empty')
 local w,h=size(o,'width',480),size(o,'height',#initial*64+12);assert(w>=180 and h/#initial>=40,'poll_results is too small')
 local n=root(parent,o,w,h);local parts={options={},by_id={}};local row=h/#initial
 for i,a in ipairs(initial) do local y=(i-1)*row;local p={}
 p.selection=rect(n,0,y,w,row-6,t.surface,8);p.track=rect(n,12,y+row-19,w-24,7,t.surface_alt,3)
 p.bar=rect(n,12,y+row-19,0,7,t.accent,3);p.label=label(n,'',12,y+2,w*.65,26,t,14,t.foreground);p.value=label(n,'',w*.65,y+2,w*.35-12,26,t,13,t.muted,{text_align='right'})
 parts.options[i]=p;parts.by_id[a.id]=p end
 local c,bind=component(n,parts,o,function(s)
 fixed(s,o,w,h);local a=records(s.options or {},'options',12);exact(a,initial,'options');local maxVote=0;local selected=s.selected==nil
 for _,v in ipairs(a) do maxVote=math.max(maxVote,pos(v.votes,'votes',0));if v.id==s.selected then selected=true end end
 local scaledTotal=0;if maxVote>0 then for _,v in ipairs(a) do scaledTotal=scaledTotal+pos(v.votes,'votes',0)/maxVote end end
 assert(selected,'selected must name a declared option');local out={}
 for i,v in ipairs(a) do local votes=pos(v.votes,'votes',0);local p=scaledTotal>0 and (votes/maxVote)/scaledTotal or 0
 out[i]={label=str(v.label,'option label',v.id),percent=p,votes=votes,selected=v.id==s.selected} end;return out
 end)
 for i,p in ipairs(parts.options) do
 bind(p.bar,function(v)return{width=(w-24)*v[i].percent}end);bind(p.label,function(v)return{text=v[i].label}end)
 bind(p.value,function(v)return{text=display(v[i].votes)..' · '..display(v[i].percent*100)..'%'}end)
 bind(p.selection,function(v)return{fill=v[i].selected and t.surface_alt or t.surface}end)
 end;return c
end)
named('scoreboard',function(parent,o,t)
 local initial=records(R.resolve(o.teams or {}),'teams',2);assert(#initial==2,'scoreboard requires two teams')
 local w,h=size(o,'width',560),size(o,'height',220);assert(w>=240 and h>=150,'scoreboard is too small')
 local n,bg=card(parent,o,w,h,t);local parts={background=bg,teams={},by_id={}}
 for i,a in ipairs(initial) do local x=(i-1)*w/2;local p={label=label(n,'',x+10,18,w/2-20,30,t,16,t.muted,{text_align='center'}),score=label(n,'',x+10,54,w/2-20,h-115,t,52,t.foreground,{text_align='center'})};parts.teams[i]=p;parts.by_id[a.id]=p end
 line(n,w/2,25,w/2,h-60,t.surface_alt,2);parts.period=label(n,'',14,h-49,w*.65,30,t,12,t.muted);parts.clock=label(n,'',w*.65,h-49,w*.35-14,30,t,20,t.accent,{text_align='right'})
 local c,bind=component(n,parts,o,function(s)
 fixed(s,o,w,h);local teams=records(s.teams or {},'teams',2);exact(teams,initial,'teams');local out={teams={}}
 for i,a in ipairs(teams) do local score=pos(a.score,'score',0);assert(score%1==0,'scores must be integers');out.teams[i]={label=str(a.label,'team label',a.id),score=tostring(score)} end
 local clock=pos(s.clock,'clock',0);assert(clock<360000,'clock exceeds 100 hours');clock=math.floor(clock)
 out.clock=('%02d:%02d'):format(math.floor(clock/60),clock%60);out.period=str(s.period,'period','PERIOD 1');return out
 end)
 for i,p in ipairs(parts.teams) do bind(p.label,function(v)return{text=v.teams[i].label}end);bind(p.score,function(v)return{text=v.teams[i].score}end) end
 bind(parts.period,function(v)return{text=v.period}end);bind(parts.clock,function(v)return{text=v.clock}end);return c
end)
end
