
return function(M,H)
local P=require('layercake.motion_props_helpers')(M,H)
local common={x=true,y=true,width=true,height=true,opacity=true,name=true,font_size=true,font_family=true,font_weight=true,at=true,duration=true,progress=true}
local function opts(s,a)for k in pairs(s)do assert(common[k] or a[k],'unsupported workshop flow option: '..tostring(k))end end
local function txt(s,t,v,x,y,w,h,color)return P.text(v,x,y,w,h,t,{font_size=s.font_size or 14,font_family=s.font_family,font_weight=s.font_weight,color=color or t.foreground,align='center'})end
local function path(n)return n:path{fill='#00000000',stroke_cap='round',stroke_join='round'}end
local function bindkeys(p,b,keys,select)for _,k in ipairs(keys)do b(p[k],function(v)return (select and select(v) or v)[k]end)end end
local function color(s,k,d)return P.color(s[k],d)end
local tallyOptions={count=true,capacity=true,columns=true,stroke_width=true,mark_color=true,background_color=true,show_label=true,label=true}
H.named('tally_marks',function(parent,o,t)
 return P.build(parent,o,t,640,400,240,180,function(s,ctx,w,h)
  opts(s,tallyOptions)
  local cap=P.integer(s.capacity,'capacity',40,1,100);local count=P.integer(s.count,'count',23,0,cap)
  local cols=P.integer(s.columns,'columns',math.min(4,math.ceil(cap/5)),1,10);local groups=math.ceil(cap/5)
  assert(cols<=groups,'columns exceeds group count')
  local rows=math.ceil(groups/cols);local cw=(w-32)/cols;local ch=(h-68)/rows
  assert(cw>=36 and ch>=26,'capacity does not fit canvas')
  local sw=P.number(s.stroke_width,'stroke_width',math.max(1.5,math.min(cw,ch)*.045),.5,math.min(cw,ch)*.16)
  local show=P.boolean(s.show_label,'show_label',true);local ink=color(s,'mark_color',t.accent)
  local total=count*P.progress(s,ctx,6,.5);local v={marks={},background={x=0,y=0,width=w,height=h,fill=color(s,'background_color',t.background)},label=txt(s,t,P.string(s.label,'label','TALLY')..'  '..math.floor(total)..' / '..count,16,h-44,w-32,32)}
  v.label.opacity=show and 1 or 0
  for i=1,cap do
   local g=math.floor((i-1)/5);local j=(i-1)%5;local x=16+(g%cols)*cw+cw*.20;local y=12+math.floor(g/cols)*ch+ch*.16
   local dx,dy=cw*.12,ch*.66;local x1,y1,x2,y2=x+j*dx,y,x+j*dx-dx*.12,y+dy
   if j==4 then x1,y1,x2,y2=x-dx*.4,y+dy*.82,x+dx*3.4,y+dy*.12 end
   local p=P.clamp(total-(i-1));v.marks[i]={data=P.path{{x1,y1},{x1+(x2-x1)*p,y1+(y2-y1)*p}},stroke=ink,stroke_width=sw,opacity=p>0 and 1 or 0}
  end;return v
 end,function(n,w,h,s)local p={background=n:rectangle{},marks={},label=P.label(n,t)};for i=1,(s.capacity or 40)do p.marks[i]=path(n)end;return p end,
 function(p,b)bindkeys(p,b,{'background','label'});for i,n in ipairs(p.marks)do b(n,function(v)return v.marks[i]end)end end,{'capacity','columns'})
end)
end
