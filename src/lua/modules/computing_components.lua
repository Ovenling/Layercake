
return function(M,H)
local R=H.R
local named,finite,size,rect,label,root,component=H.named,H.finite,H.size,H.rect,H.label,H.root,H.component
local function dense(a,k,limit)
 assert(type(a)=='table',k..' must be a dense array');local count=0
 for i in pairs(a) do assert(type(i)=='number' and i%1==0 and i>=1,k..' must be a dense array');count=count+1 end
 assert(count==#a and count<=(limit or 128),k..' exceeds capacity or is sparse');return a
end
local function fixed(s,o,w,h,extra)
 assert((s.width==nil or s.width==w) and (s.height==nil or s.height==h),'layout dimensions are fixed')
 for _,k in ipairs(extra or {}) do assert(s[k]==o[k],k..' is fixed at construction') end
end
local function exact(a,b,k) assert(#a==#b,k..' count is fixed');for i,v in ipairs(a) do assert(v.id==b[i].id,k..' IDs and order are fixed') end end
local function str(v,k,d) if v==nil then return d or '' end;assert(type(v)=='string',k..' must be a string');return v end
local function domain(s) local lo,hi=finite(s.min,'min',0),finite(s.max,'max',10);assert(hi>lo,'max must exceed min');finite(hi-lo,'domain span');return lo,hi end
local function bound(v,k,lo,hi,d) v=finite(v,k,d);assert(v>=lo and v<=hi,k..' is outside layout bounds');return v end
named('flame_graph',function(parent,o,t)
 local function flatten(s)
 local lo,hi=domain(s);local out,seen={},{}
 local function visit(list,depth,parent,start,finish)
 dense(list,'spans',128);if #list==0 then return end
 assert(depth<=24,'flame_graph exceeds depth 24')
 local previous=start
 for _,a in ipairs(list) do
 assert(type(a)=='table' and type(a.id)=='string' and a.id~='' and not seen[a.id],'spans require globally unique nonempty string IDs');seen[a.id]=true
 local at=bound(a.start,'span start',start,finish);local duration=finite(a.duration,'span duration');local spanEnd=finite(at+duration,'span end');assert(duration>0 and spanEnd<=finish,'span duration must fit its parent and domain')
 assert(at>=previous,'sibling spans must be ordered without overlap');previous=spanEnd
 out[#out+1]={id=a.id,label=str(a.label,'span label',a.id),start=at,duration=duration,depth=depth,parent=parent};assert(#out<=128,'flame_graph exceeds 128 spans')
 visit(a.children or {},depth+1,a.id,at,spanEnd)
 end end
 visit(s.spans or {},1,false,lo,hi);assert(#out>0,'spans cannot be empty');return out,lo,hi
 end
 local initial=flatten(R.resolve(o));local depth=1;for _,a in ipairs(initial) do depth=math.max(depth,a.depth) end
 local w,h=size(o,'width',720),size(o,'height',depth*42+28);assert(w>=180 and h>=depth*25+24,'flame_graph is too small')
 local n=root(parent,o,w,h);local parts={spans={},by_id={}};local row=(h-24)/depth;local palette={t.accent,t.info,t.warning,t.success,t.error}
 for i,a in ipairs(initial) do local p={body=rect(n,0,0,1,row-3,palette[(a.depth-1)%#palette+1],3),label=label(n,'',0,0,1,row-3,t,11,t.background)};parts.spans[i]=p;parts.by_id[a.id]=p end
 parts.domain=label(n,'',0,h-23,w,22,t,10,t.muted)
 local c,bind=component(n,parts,o,function(s)
 fixed(s,o,w,h);local spans,lo,hi=flatten(s);exact(spans,initial,'spans');local found=s.selected_id==nil;local out={}
 for i,a in ipairs(spans) do assert(a.parent==initial[i].parent and a.depth==initial[i].depth,'span hierarchy is fixed');if a.id==s.selected_id then found=true end
 out[i]={x=(a.start-lo)/(hi-lo)*w,y=(a.depth-1)*row,width=a.duration/(hi-lo)*w,label=a.label,fill=a.id==s.selected_id and t.foreground or palette[(a.depth-1)%#palette+1]}
 end;assert(found,'selected_id must name a declared span');out.domain=('%g — %g'):format(lo,hi);return out
 end)
 for i,p in ipairs(parts.spans) do bind(p.body,function(v)return{x=v[i].x,y=v[i].y,width=v[i].width,fill=v[i].fill}end)
 bind(p.label,function(v)return{x=v[i].x+5,y=v[i].y,width=math.max(0,v[i].width-10),text=v[i].width>=28 and v[i].label or ''}end) end
 bind(parts.domain,function(v)return{text=v.domain}end);return c
end)
end
