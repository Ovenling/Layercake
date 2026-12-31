local M,C=Layercake,Layercake.components
local names={'post_insights','video_retention','audience_breakdown','engagement_heatmap','posting_schedule'}
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b)assert(math.abs(a-b)<.001,tostring(a)..' ~= '..tostring(b))end
local calls=0
return M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 for _,name in ipairs(names)do
  assert(type(C[name])=='function','missing insight component: '..name)
  local c=C[name](scene,{});c.root:set{x=10000}
  assert(c.parts.content.type=='Clip' and c.add==c.root.add)
  for _,bad in ipairs{{width=0},{height=-1},{font_size=12.5},{accent='bad color'}}do
   local before=#scene.children
   assert(not pcall(function()C[name](scene,bad)end));assert(#scene.children==before,'bad insight input allocated nodes')
   assert(not pcall(function()c:set_state(bad)end))
  end
 end
 local post=C.post_insights(scene,{x=10000,preview=function(n,w,h)calls=calls+1;n:rectangle{width=w,height=h,fill='#73bbac'}end,
  metrics={{id='reach',label='Reach',value=123456,previous=0},{id='saves',label='Saves',value=0,previous=0}}})
 assert(calls==1 and post.parts.preview.root.type=='Clip','post preview callback')
 assert(get(post.parts.metrics.reach.value,'text')=='123,456','post count precision')
 assert(get(post.parts.metrics.reach.change,'text')=='New','zero baseline must not divide by zero')
 assert(get(post.parts.metrics.saves.change,'text')=='0%','zero comparison state')
 local fallback=C.post_insights(scene,{x=10000,accent='#ff0000'})
 assert(get(fallback.parts.preview_accent,'fill')=='#ffff0000','initial preview accent ignored')
 fallback:set_state{accent='#0000ff',border_color='#abcdef'}
 assert(get(fallback.parts.preview_accent,'fill')=='#ff0000ff' and get(fallback.parts.preview_strip,'fill')=='#ffabcdef','preview palette patch ignored')
 local retention=C.video_retention(scene,{x=10000,samples={{id='a',time=0,value=100},{id='b',time=10,value=50},{id='c',time=20,value=0}},playhead=5})
 assert(get(retention.parts.readout,'text')=='0:05 · 75%','retention must interpolate the selected timestamp')
 retention:set_state{playhead=20};assert(get(retention.parts.readout,'text')=='0:20 · 0%','retention endpoint')
 local before=get(retention.parts.curve,'data')
 assert(not pcall(function()retention:set_state{samples={{id='a',time=0},{id='b',time=0},{id='c',time=20}}}end),'non-increasing times accepted')
 assert(get(retention.parts.curve,'data')==before,'bad retention patch changed curve')
 local audience=C.audience_breakdown(scene,{x=10000,items={{id='a',label='New',value=0},{id='b',label='Returning',value=0}}})
 assert(get(audience.parts.total,'text')=='0' and get(audience.parts.items.a.percentage,'text')=='0%','zero audience totals')
 audience:set_state{items={{id='a',value=1},{id='b',value=3}},selected='a'}
 assert(get(audience.parts.items.a.percentage,'text')=='25%' and get(audience.parts.items.b.percentage,'text')=='75%','audience percentage math')
 local values={{0,4},{0,0},{3,1},{5,2},{0,0},{0,0},{0,0}}
 local heat=C.engagement_heatmap(scene,{x=10000,hours={8,20},values=values,selected_day=1,selected_hour=2})
 assert(get(heat.parts.readout,'text')=='Mon · 20:00 · 4 interactions','selected heatmap readout')
 local selectedFill=get(heat.parts.cells[1][2],'fill')
 assert(selectedFill~=get(heat.parts.cells[1][1],'fill'),'heatmap intensity is absent')
 values[1][2]=999
 assert(get(heat.parts.readout,'text')=='Mon · 20:00 · 4 interactions','caller mutation leaked into heatmap')
 local zero={{0},{0},{0},{0},{0},{0},{0}}
 local zeroHeat=C.engagement_heatmap(scene,{x=10000,hours={12},values=zero})
 assert(get(zeroHeat.parts.readout,'text'):find('0 interactions',1,true),'zero heatmap is invalid')
 local schedule=C.posting_schedule(scene,{x=10000,items={{id='a',date='Oct 22',time='09:00',channel='Video',title='New episode',status='queued'}}})
 assert(get(schedule.parts.items.a.status,'text')=='Queued','schedule status')
 local empty=C.posting_schedule(scene,{x=10000,items={}});assert(get(empty.parts.empty,'opacity')==1,'empty schedule')
 local emptyAudience=C.audience_breakdown(scene,{x=10000,items={}});assert(get(emptyAudience.parts.empty,'opacity')==1,'empty audience')
 for _,case in ipairs{{post,{metrics={{id='reach',value=-1},{id='saves'}}}},{post,{preview=false}},
  {retention,{playhead=21}},{audience,{selected='unknown'}},{heat,{selected_day=8}},
  {heat,{values={{1},{2},{3},{4},{5},{6},{7}}}},{heat,{hours={9,21}}},
  {schedule,{items={{id='a',status='invalid'}}}}}do assert(not pcall(function()case[1]:set_state(case[2])end),'invalid insight patch accepted')end
 for _,case in ipairs{{'post_insights',{metrics=false}},{'post_insights',{preview=false}},
  {'video_retention',{samples={{id='a',time=0},{id='b',time=0}}}},{'video_retention',{samples={}}},
  {'audience_breakdown',{items={{id='a',value=-1}}}},{'engagement_heatmap',{hours={12,8}}},
  {'engagement_heatmap',{values=false}},{'posting_schedule',{items={{id='a',title='\255'}}}}}do
  local before=#scene.children;assert(not pcall(function()C[case[1]](scene,case[2])end));assert(#scene.children==before,'invalid insight setup allocated nodes')
 end
 local d=M.state.derived
 retention:set_state{playhead=d(function(ctx)return ctx.time*2 end),reveal=d(function(ctx)return math.min(1,ctx.time/3)end)}
 audience:set_state{reveal=d(function(ctx)return math.min(1,ctx.time/3)end)}
 heat:set_state{selected_day=d(function(ctx)return math.floor(ctx.time)%7+1 end)}
 schedule:set_state{reveal=d(function(ctx)return math.min(1,ctx.time/2)end)}
end}
