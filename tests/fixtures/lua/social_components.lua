local M,C=Layercake,Layercake.components
local names={'social_profile','story_sequence','comment_thread','reaction_burst'}
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b)assert(math.abs(a-b)<.001,tostring(a)..' is not '..tostring(b))end
local function fitted(n)
 local m=M.text.measure_text(get(n,'text'),{width=100000,font_family=get(n,'font_family'),font_size=get(n,'font_size'),font_weight=get(n,'font_weight'),wrap='none'})
 assert(m.width<=get(n,'width')+.02 and m.height<=get(n,'height')+.02,'social text escaped its measured box')
 assert(get(n,'font_size')%1==0,'social text font size must be integral')
end
local profile,stories,comments,reactions,branch,nested,callbacks
callbacks=0
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 for _,name in ipairs(names)do
  assert(type(C[name])=='function','missing social component: '..name)
  local c=C[name](scene,{});c.root:set{x=10000}
  assert(c.root.type=='Group' and c.parts.content.type=='Clip','social defaults must construct native content')
  local before=#scene.children
  for _,bad in ipairs{{width=-1},{height=0},{font_size=12.5},{accent='invalid color'},{font_family=false}}do
   assert(not pcall(function()C[name](scene,bad)end),name..' accepted invalid options')
   assert(#scene.children==before,'invalid social options allocated native nodes')
   assert(not pcall(function()c:set_state(bad)end),name..' accepted invalid patch')
  end
 end
 local authored=M.state.derived(function(ctx)return ctx.time end)
 local function callback(n,w,h)
  callbacks=callbacks+1;assert(n.add.charts and n.add.diagrams,'social content callback has no bound constructors')
  n:rectangle{x=-20,y=-20,width=w+40,height=h+40,fill='#476982'}
  nested=n.add:number_display{width=w,height=math.min(h,40),value=authored,font_size=16}
 end
 profile=C.social_profile(scene,{x=1000,width=600,height=360,name='Ana Petrović',cover=callback,avatar=callback,
  stats={{id='followers',label='Followers',value=1200},{id='posts',label='Posts',value=42}}})
 assert(get(profile.parts.stats.followers.value,'text')=='1,200','profile count must preserve the exact integer')
 profile:set_state{follow_state='following'}
 assert(get(profile.parts.follow_label,'text')=='Following','follow state did not update')
 for _,patch in ipairs{{follow_state='liked'},{stats={{id='changed'}}},{cover=7},{stats={{id='followers',value=-1},{id='posts'}}}}do
  assert(not pcall(function()profile:set_state(patch)end),'invalid profile patch accepted')
  assert(get(profile.parts.follow_label,'text')=='Following','profile patch did not roll back')
 end
 stories=C.story_sequence(scene,{x=2000,width=600,height=340,time=0,stories={
  {id='one',duration=2,caption='First story',content=callback},
  {id='two',duration=3,caption='Second story'}, {id='three',duration=1,caption='Final story'},
 }})
 local function story_state(time,one,two,three,fill1,fill2,fill3)
  stories:set_state{time=time}
  near(get(stories.parts.stories.one.root,'opacity'),one);near(get(stories.parts.stories.two.root,'opacity'),two);near(get(stories.parts.stories.three.root,'opacity'),three)
  near(get(stories.parts.segments.one.fill,'width'),fill1);near(get(stories.parts.segments.two.fill,'width'),fill2);near(get(stories.parts.segments.three.fill,'width'),fill3)
 end
 local segment=556/3
 story_state(0,1,0,0,0,0,0)
 story_state(2,0,1,0,segment,0,0)
 assert(get(stories.parts.caption,'text')=='Second story','exact boundary must select the following story')
 story_state(5,0,0,1,segment,segment,0)
 story_state(6,0,0,1,segment,segment,segment)
 stories:set_state{loop=true};story_state(6,1,0,0,0,0,0)
 story_state(-1,1,0,0,0,0,0)
 stories:set_state{loop=false,time=authored}
 assert(callbacks==3,'social callbacks must run once even for inactive stories')
 assert(profile.parts.cover_content.root.type=='Clip' and profile.parts.avatar_content.root.type=='Clip','profile media must be clipped')
 assert(profile.parts.cover_mask and profile.parts.cover_mask.type=='Mask' and profile.parts.cover_mask.children[1]==profile.parts.cover_content.root,
  'cover content must respect the rounded card mask')
 near(get(profile.parts.cover_mask,'radius'),16)
 near(get(profile.parts.cover_content.root,'width'),596);near(get(profile.parts.cover_content.root,'height'),108)
 assert(stories.parts.stories.one.root.type=='Clip','story content must be clipped')
 for _,patch in ipairs{{stories={{id='one',duration=0},{id='two',duration=3},{id='three',duration=1}}},
  {stories={{id='one',duration=2,content=function()end},{id='two',duration=3},{id='three',duration=1}}},{loop=1}}do
  assert(not pcall(function()stories:set_state(patch)end),'invalid story patch accepted')
 end
 local fractional=C.story_sequence(scene,{x=9000,width=400,height=300,time=0,stories={
  {id='one',duration=2.1,caption='ONE'},{id='two',duration=2.2,caption='TWO'},{id='three',duration=2.7,caption='THREE'},
 }})
 for _,case in ipairs{{4.3-1e-6,'TWO'},{4.3,'THREE'},{4.3+1e-6,'THREE'},
  {2.1-1e-6,'ONE'},{2.1,'TWO'},{2.1+1e-6,'TWO'}}do
  fractional:set_state{time=case[1]};assert(get(fractional.parts.caption,'text')==case[2],'fractional story boundary selected the wrong panel')
 end
 fractional:set_state{time=4.3}
 assert(get(fractional.parts.segments.two.fill,'width')==get(fractional.parts.segments.two.track,'width'),
  'completed fractional story segment must be exactly full')
 assert(get(fractional.parts.segments.three.fill,'width')==0,'new fractional story segment must be exactly empty')
 local fractionalLoop=C.story_sequence(scene,{x=9000,width=400,height=300,loop=true,time=0,stories={
  {id='one',duration=.1,caption='ONE'},{id='two',duration=.2,caption='TWO'},
 }})
 for _,case in ipairs{{.3-1e-6,'TWO'},{.3,'ONE'},{.3+1e-6,'ONE'},{.6,'ONE'},{.6-1e-6,'TWO'}}do
  fractionalLoop:set_state{time=case[1]};assert(get(fractionalLoop.parts.caption,'text')==case[2],'fractional loop boundary did not wrap correctly')
 end
 fractionalLoop:set_state{time=.3}
 assert(get(fractionalLoop.parts.segments.one.fill,'width')==0 and get(fractionalLoop.parts.segments.two.fill,'width')==0,
  'fractional loop boundary must reset every segment exactly')
 local distantLoop=C.story_sequence(scene,{x=9000,width=400,height=300,loop=true,time=0,stories={
  {id='one',duration=.001,caption='ONE'},{id='two',duration=.001,caption='TWO'},
 }})
 for _,case in ipairs{{999999999-1e-5,'TWO'},{999999999,'ONE'},{999999999+1e-5,'ONE'},
  {999999999+.0005,'ONE'},{999999999+.001,'TWO'},{999999999+.0015,'TWO'}}do
  distantLoop:set_state{time=case[1]};assert(get(distantLoop.parts.caption,'text')==case[2],'large story time lost a short interval')
 end
 comments=C.comment_thread(scene,{x=3000,width=400,height=360,comments={
  {id='reply',parent='root',author='Sam',text='A useful second thought.',reactions=2},
  {id='root',author='Ana',text='Keep the useful idea.',reactions=12},
  {id='leaf',parent='reply',author='Jo',text='A clear next step.',reactions=1},
 }})
 near(get(comments.parts.comments.root.root,'x'),16)
 near(get(comments.parts.comments.reply.root,'x'),48)
 near(get(comments.parts.comments.leaf.root,'x'),80)
 assert(get(comments.parts.comments.root.root,'y')<get(comments.parts.comments.reply.root,'y'),'replies must follow their parent even when input order differs')
 assert(get(comments.parts.comments.reply.root,'y')<get(comments.parts.comments.leaf.root,'y'),'nested reply order is incorrect')
 assert(get(comments.parts.comments.root.reactions,'text')=='12','reaction count did not preserve the integer')
 -- A comment is identity, body, then one reaction footer; the original split
 -- reaction column placed its heart beside the author and count beside the body.
 for _,id in ipairs{'root','reply','leaf'}do
  local q=comments.parts.comments[id]
  assert((get(q.heart,'y')or 0)>=get(q.text,'y')+get(q.text,'height')+4,
   'comment heart must follow the body in a reaction footer')
  near(get(q.heart,'y')+get(q.heart,'height')/2,get(q.reactions,'y')+get(q.reactions,'height')/2)
  assert(get(q.reactions,'x')>=get(q.heart,'x')+get(q.heart,'width')+4 and
   get(q.reactions,'x')<=get(q.heart,'x')+get(q.heart,'width')+10,
   'comment heart and exact count must read as one action')
  assert(get(q.author,'y')+get(q.author,'height')+4<=get(q.text,'y'),'comment identity overlaps body')
 end
 local rowBefore=get(comments.parts.comments.root.root,'height')
 local textBefore=get(comments.parts.comments.root.text,'text')
 assert(not pcall(function()comments:set_state{comments={
  {id='reply',parent='root',text=string.rep('Long thought ',40)},
  {id='root',text=string.rep('Long thought ',40)},
  {id='leaf',parent='reply',text=string.rep('Long thought ',40)},
 }}end),'an overflowing comment patch must reject')
 assert(get(comments.parts.comments.root.text,'text')==textBefore and get(comments.parts.comments.root.root,'height')==rowBefore,
  'overflowing comment patch partially mutated the retained layout')
 local beforeTight=#scene.children
 assert(not pcall(function()C.comment_thread(scene,{width=300,height=288,font_size=20,comments={
  {id='a',author='Alexandra Constantinopoulos'},{id='b'},{id='c'},{id='d'},
 }})end),'four cramped comments must reject instead of shrinking every row')
 assert(#scene.children==beforeTight,'insufficient comment space attached native content')
 local exact=comments.parts.comments.root
 local selectedColor=get(exact.background,'fill');comments:set_state{selected='root'}
 assert(get(exact.background,'fill')~=selectedColor and get(exact.background,'stroke')~='#00000000','selected comment must have an explicit outline and fill')
 local countBefore=get(exact.reactions,'text')
 assert(not pcall(function()comments:set_state{comments={
  {id='reply',parent='root'},{id='root',reactions=1000000000001},{id='leaf',parent='reply'},
 }}end),'out of range reaction patch accepted')
 assert(get(exact.reactions,'text')==countBefore,'invalid reaction patch mutated the footer')
 -- A sibling reply must connect to its actual parent, across intervening descendants.
 branch=C.comment_thread(scene,{x=9000,width=500,height=600,font_size=20,comments={
  {id='a',author='Root',text='Short.'},{id='b',parent='a',author='Reply',text='A slightly longer reply that wraps in a narrow column to use two readable lines.'},
  {id='c',parent='b',author='Nested',text='Short.'},{id='d',parent='a',author='Sibling',text='Short.'},
 }})
 local rows=branch.parts.comments
 assert(get(rows.b.root,'height')>get(rows.a.root,'height'),'comment rows must reflect measured body height')
 for _,pair in ipairs{{'a','b'},{'b','c'},{'a','d'}}do
  local parent,child=rows[pair[1]],rows[pair[2]]
  local values={};for num in get(child.guide,'data'):gmatch('[%-]?%d+%.?%d*')do values[#values+1]=tonumber(num)end
  near(get(child.root,'x')+values[1],get(parent.root,'x')+get(parent.avatar_background,'width')/2)
  near(get(child.root,'y')+values[2],get(parent.root,'y')+get(parent.avatar_background,'y')+get(parent.avatar_background,'height'))
  near(values[4],get(child.avatar_background,'y')+get(child.avatar_background,'height')/2)
  assert(get(parent.root,'y')+get(parent.root,'height')+10<=get(child.root,'y'),'comment rows overlap')
 end
 local beforeRootHeight=get(rows.a.root,'height')
 branch:set_state{comments={
  {id='a',author='Root',text=M.state.derived(function(ctx)return ctx.time<1 and 'Short.' or 'A longer parent comment uses two measured lines, moving all of its replies and connectors together.'end)},
  {id='b',parent='a',author='Reply',text='A slightly longer reply that wraps in a narrow column to use two readable lines.'},
  {id='c',parent='b',author='Nested',text='Short.'},{id='d',parent='a',author='Sibling',text='Short.'},
 }}
 assert(get(rows.a.root,'height')==beforeRootHeight,'reactive comment initial geometry changed unexpectedly')
 local beforeWidth=#scene.children
 assert(not pcall(function()C.comment_thread(scene,{width=300,height=4096,font_size=40,comments={
  {id='a'},{id='b',parent='a'},{id='c',parent='b'},{id='d',parent='c'},
 }})end),'unreadable nested comment widths must reject')
 assert(#scene.children==beforeWidth,'insufficient nested width allocated a root')
 reactions=C.reaction_burst(scene,{x=4000,width=400,height=300,count=1,size=24,seed=7,progress=.5})
 near(get(reactions.parts.reactions[1].root,'y'),48)
 near(get(reactions.parts.reactions[1].root,'opacity'),1)
 reactions:set_state{progress=0};assert(get(reactions.parts.reactions[1].root,'opacity')==0,'reaction start must be exactly invisible')
 reactions:set_state{progress=1};assert(get(reactions.parts.reactions[1].root,'opacity')==0,'reaction endpoint must be exactly invisible')
 reactions:set_state{progress=M.state.derived(function(ctx)return math.max(0,math.min(1,ctx.time/3))end)}
 local bounded=C.reaction_burst(scene,{x=9000,width=180,height=180,size=45,count=4,seed=7,icons={'heart','star','like','smile'}})
 assert(get(bounded.parts.emitter,'y')+get(bounded.parts.emitter,'height')+.75<=180,
  'maximum-size emitter stroke escaped the canvas')
 for _,progress in ipairs{.1,.25,.5,.75,.9}do
  bounded:set_state{progress=progress}
  for _,part in ipairs(bounded.parts.reactions)do
   if get(part.root,'opacity')>0 then
    local angle=get(part.root,'rotation')*math.pi/180
    -- The 24-unit native icon paths, including stroke, fit the padded -2..26 square.
    local extent=45*14/24*get(part.root,'scale')*(math.abs(math.cos(angle))+math.abs(math.sin(angle)))
    local x,y=get(part.root,'x')+22.5,get(part.root,'y')+22.5
    assert(x-extent>=-.001 and x+extent<=180.001 and y-extent>=-.001 and y+extent<=180.001,
     'max-size live reaction clipped against the small canvas')
   end
  end
 end
 for _,patch in ipairs{{count=2},{seed=9},{size=28},{icons={'unknown'}},{progress=2},{duration=0},{colors={'bad color'}}}do
  assert(not pcall(function()reactions:set_state(patch)end),'invalid reaction patch accepted')
 end
 local before=#scene.children
 for _,case in ipairs{
  {'social_profile',{cover=false}}, {'social_profile',{stats=false}}, {'story_sequence',{stories=false}}, {'story_sequence',{stories={}}},
  {'story_sequence',{stories={{id='a',duration=1,content=4}}}},
  {'comment_thread',{comments={{id='a',parent='b'},{id='b',parent='a'}}}},
  {'comment_thread',{comments={{id='a',parent='missing'}}}}, {'comment_thread',{comments=false}},
  {'comment_thread',{comments={{id='a'},{id='b',parent='a'},{id='c',parent='b'},{id='d',parent='c'},{id='e',parent='d'}}}},
  {'reaction_burst',{count=65}}, {'reaction_burst',{icons={'unsupported'}}}, {'reaction_burst',{icons=false}}, {'reaction_burst',{colors=false}},
 }do
  assert(not pcall(function()C[case[1]](scene,case[2])end),'invalid social structure accepted')
  assert(#scene.children==before,'invalid social structure allocated native nodes')
 end
 for _,case in ipairs{{comments,{selected='missing'}},{comments,{comments={{id='reply',parent='root'},{id='root',parent='leaf'},{id='leaf',parent='reply'}}}},
  }do
  assert(not pcall(function()case[1]:set_state(case[2])end),'invalid social patch accepted')
 end
 local options={x=9000,width=300,height=240,count=3,icons={'heart','star'}}
 local fixed=C.reaction_burst(scene,options);options.count=4;options.icons[1]='like'
 assert(not pcall(function()fixed:set_state{count=4}end),'caller mutation bypassed reaction count')
 assert(not pcall(function()fixed:set_state{icons=options.icons}end),'caller mutation bypassed reaction icons')
 fixed:set_state{progress=.5}
 local long=string.rep('Long name ',12)..'日本語 Кириллица'
 local smallProfile=C.social_profile(scene,{x=9000,width=280,height=280,name=long,bio=long})
 local smallStory=C.story_sequence(scene,{x=9000,width=240,height=240,author=long,stories={{id='a',duration=1,caption=long}}})
 local smallComment=C.comment_thread(scene,{x=9000,width=300,height=240,comments={{id='a',author=long,text=long,reactions=1000000000}}})
 fitted(smallProfile.parts.name);fitted(smallProfile.parts.bio);fitted(smallStory.parts.author);fitted(smallStory.parts.caption)
 fitted(smallComment.parts.comments.a.author);fitted(smallComment.parts.comments.a.text);fitted(smallComment.parts.comments.a.reactions)
 for _,bad in ipairs{'\255',string.rep('x',65537)}do
  before=#scene.children
  assert(not pcall(function()C.social_profile(scene,{name=bad})end),'native-invalid social text accepted')
  assert(#scene.children==before,'invalid social text allocated a root')
  assert(not pcall(function()profile:set_state{name=bad}end),'native-invalid social text patch accepted')
  assert(get(profile.parts.name,'text')=='Ana Petrović','invalid social text patch did not roll back')
 end
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition)
 assert(callbacks==3,'social callback ran again during playback')
 assert(get(nested.parts.value,'text')==tostring(math.floor(frame/30+.5)),'story child time must remain authored composition time')
 local time=frame/30
 local rows=branch.parts.comments
 assert(get(rows.a.text,'font_size')==17,'comment body shrank instead of keeping authored typography')
 assert(get(rows.a.root,'height')<(time<1 and 100 or 200),'comment body height is invalid')
 for _,pair in ipairs{{'a','b'},{'b','c'},{'a','d'}}do
  local parent,child=rows[pair[1]],rows[pair[2]]
  local values={};for num in get(child.guide,'data'):gmatch('[%-]?%d+%.?%d*')do values[#values+1]=tonumber(num)end
  near(get(child.root,'y')+values[2],get(parent.root,'y')+get(parent.avatar_background,'y')+get(parent.avatar_background,'height'))
  assert(get(parent.root,'y')+get(parent.root,'height')+10<=get(child.root,'y'),'reactive comment hierarchy overlaps')
 end
 if time<2 then near(get(stories.parts.stories.one.root,'opacity'),1)
 elseif time<5 then near(get(stories.parts.stories.two.root,'opacity'),1)
 else near(get(stories.parts.stories.three.root,'opacity'),1)end
 return tree
end
return demo
