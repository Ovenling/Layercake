local M,C=Layercake,Layercake.components
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b)assert(math.abs(a-b)<.001,tostring(a)..' ~= '..tostring(b))end
local function reject(fn,message)assert(not pcall(fn),message)end
local poll,quiz,question,slider,countdown
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 for _,name in ipairs{'story_poll','quiz_sticker','question_sticker','emoji_slider','countdown_sticker'}do
  assert(type(C[name])=='function','missing story interaction: '..name)
  local c=C[name](scene,{x=10000});assert(c.root.type=='Group' and c.parts.content.type=='Clip' and c.add.story_poll,'missing native contract')
  local before=#scene.children
  for _,bad in ipairs{{width=1},{height=1},{font_size=7},{font_size=12.5},{font_family=false},{accent='bad'},{name='\255'},{name=string.rep('x',65537)},{color='#xyz'}}do
   reject(function()C[name](scene,bad)end,'invalid setup accepted: '..name)
   assert(#scene.children==before,'invalid setup allocated retained nodes')
   reject(function()c:set_state(bad)end,'invalid patch accepted: '..name)
  end
 end
 local answers={{id='a',label='Make',votes=3},{id='b',label='Share',votes=1}}
 poll=C.story_poll(scene,{width=520,height=340,answers=answers,selected='a'})
 answers[1].id='mutated';answers[1].votes=999
 assert(get(poll.parts.answers.a.votes,'text')=='3','caller mutation escaped state snapshot')
 near(get(poll.parts.answers.a.fill,'width')/get(poll.parts.answers.a.track,'width'),.75)
 assert(get(poll.parts.answers.a.percent,'text')=='75.0%')
 local old=get(poll.parts.total,'text')
 for _,patch in ipairs{{answers=false},{answers={{id='changed'},{id='b'}}},{selected='absent'},{reveal=2},
  {answers={{id='a',votes=-1},{id='b',votes=1}}},{answers={{id='a',votes=1.5},{id='b',votes=1}}},{answers={{id='a',votes=1000000000001},{id='b'}}}}do
  reject(function()poll:set_state(patch)end,'invalid poll patch accepted');assert(get(poll.parts.total,'text')==old,'poll patch was not atomic')
 end
 poll:set_state{answers={{id='a',label='Make',votes=0},{id='b',label='Share',votes=0}}}
 near(get(poll.parts.answers.a.fill,'width'),0);assert(get(poll.parts.total,'text')=='0 votes')
 quiz=C.quiz_sticker(scene,{x=10000,answers={{id='a',label='One'},{id='b',label='Two'}},selected='a',correct='b',reveal=0,explanation='Two is correct.'})
 assert(get(quiz.parts.result,'opacity')==0)
 quiz:set_state{reveal=1};assert(get(quiz.parts.result_label,'text')=='Try again · correct answer B')
 local fill=get(quiz.parts.answers.b.background,'fill');reject(function()quiz:set_state{correct='missing',explanation='changed'}end,'quiz accepted missing answer')
 assert(get(quiz.parts.answers.b.background,'fill')==fill,'invalid quiz patch changed result')
 quiz:set_state{selected='b'};assert(get(quiz.parts.result_label,'text')=='Correct answer')
 question=C.question_sticker(scene,{x=10000,prompt='What inspires you?',response='Small useful things.',author='Ana Petrović',reveal=0})
 near(get(question.parts.response_panel,'opacity'),0);question:set_state{reveal=1};near(get(question.parts.response_panel,'opacity'),1)
 assert(get(question.parts.response,'text')=='Small useful things.')
 question:set_state{name='response-card'};assert(get(question.root,'layer-id')=='response-card','name patch after omitted initial name was ignored')
 local named=C.question_sticker(scene,{x=10000,name='before'})
 named:set_state{name='after'};assert(get(named.root,'layer-id')=='after','name patch was ignored')
 slider=C.emoji_slider(scene,{x=10000,value=.237,average=.5})
 assert(slider.parts.face.type=='Group' and get(slider.parts.value,'text')=='23.7%','slider must show its rounded percentage and retain a native face')
 assert(get(slider.parts.average_label,'text')=='Community average 50%')
 slider:set_state{value=.1234567890123456,average=.9999999}
 assert(get(slider.parts.value,'text')=='12.35%' and get(slider.parts.average_label,'text')=='Community average 100%','slider must round percentages to at most two decimal places')
 slider:set_state{value=0};assert(get(slider.parts.value,'text')=='0%')
 slider:set_state{value=1};assert(get(slider.parts.value,'text')=='100%')
 local sx=get(slider.parts.face,'x');reject(function()slider:set_state{value=1.01,prompt='changed'}end,'slider range accepted')
 near(get(slider.parts.face,'x'),sx);slider:set_state{average=false};near(get(slider.parts.average,'opacity'),0)
 countdown=C.countdown_sticker(scene,{x=10000,remaining_seconds=90061})
 for key,value in pairs{days='01',hours='01',minutes='01',seconds='01'}do assert(get(countdown.parts.units[key].value,'text')==value,'countdown split failed')end
 countdown:set_state{remaining_seconds=86400};assert(get(countdown.parts.units.days.value,'text')=='01' and get(countdown.parts.units.hours.value,'text')=='00')
 countdown:set_state{remaining_seconds=0};assert(get(countdown.parts.status,'text')=='It’s time!')
 reject(function()countdown:set_state{remaining_seconds=-1,title='changed'}end,'negative countdown accepted')
 reject(function()countdown:set_state{remaining_seconds=.5}end,'fractional countdown accepted')
 for _,name in ipairs{'story_poll','quiz_sticker'}do local before=#scene.children
  for _,answersBad in ipairs{false,{},{{id='a'}},{{id='a'},{id='a'}},{{id='a'},{id='b'},extra=true}}do
   reject(function()C[name](scene,{answers=answersBad})end,'malformed answer collection accepted');assert(#scene.children==before)
  end
 end
 local wide=C.story_poll(scene,{x=10000,width=1000,answers={{id='a',label=string.rep('丁寧な道具 ',100),votes=1000000000000},{id='b',label='Другая идея',votes=0}}})
 assert(get(wide.parts.answers.a.votes,'text')=='1,000,000,000,000','large vote count was shortened')
 assert(get(wide.parts.answers.a.label,'font_size')>=8,'Unicode label became unreadable')
 local beforeExact=#scene.children
 reject(function()C.story_poll(scene,{width=280,font_size=128,answers={{id='a',votes=1000000000000},{id='b',votes=1}}})end,'impossible numeric readout must reject')
 assert(#scene.children==beforeExact,'impossible exact readout allocated nodes')
 local patch={answers={{id='a',label='Make',votes=8},{id='b',label='Share',votes=2}}}
 poll:set_state(patch);patch.answers[1].votes=999
 assert(get(poll.parts.answers.a.votes,'text')=='8','caller patch mutation escaped snapshot')
 countdown:set_state{remaining_seconds=59};assert(get(countdown.parts.units.minutes.value,'text')=='00' and get(countdown.parts.units.seconds.value,'text')=='59')
 countdown:set_state{remaining_seconds=60};assert(get(countdown.parts.units.minutes.value,'text')=='01' and get(countdown.parts.units.seconds.value,'text')=='00')
 poll:set_state{reveal=M.state.derived(function(ctx)return math.min(1,ctx.time/3)end),answers={
  {id='a',label='Make',votes=M.state.derived(function(ctx)return math.floor(ctx.time*3)end)},{id='b',label='Share',votes=2}}}
 slider:set_state{value=M.state.derived(function(ctx)return(ctx.time%5)/5 end)}
 countdown:set_state{remaining_seconds=M.state.derived(function(ctx)return math.max(0,61-math.floor(ctx.time))end)}
 question:set_state{name=M.state.derived(function(ctx)return ctx.time<2 and 'early-response' or 'late-response'end)}
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition)
 assert(get(question.root,'layer-id')==(frame<60 and 'early-response' or 'late-response'),'derived component name did not sample composition time')
 return tree
end
return demo
