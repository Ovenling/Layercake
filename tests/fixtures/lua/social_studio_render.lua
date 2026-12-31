local M = Layercake
local components = {}

-- Stories
do
  local function authored(fn)return M.state.derived(function(ctx)return fn(ctx.time)end)end
  local function clamp(value)return math.max(0,math.min(1,value))end

  function components.story_poll(w, h)
    return{width=math.min(w,720),height=h,font_size=22,accent='#a8d7c2',question='Which little idea should we make next?',
     reveal=authored(function(time)return clamp((time-.5)/3)end),selected=authored(function(time)return time<2 and '' or time<4 and 'desk' or 'notes'end),
     answers={{id='desk',label='A calmer desk',votes=authored(function(time)return 120+math.floor(time*13)end)},
      {id='notes',label='Better little notes',votes=authored(function(time)return 96+math.floor(time*22)end)},
      {id='timer',label='A gentler timer',votes=48}}}
  end

  function components.quiz_sticker(w, h)
    return{width=math.min(w,760),height=h,font_size=22,accent='#c6b6e7',question='What gives a good idea room to land?',correct='space',
     selected=authored(function(time)return time<1.8 and '' or time<4 and 'more' or 'space'end),
     reveal=authored(function(time)return clamp((time-2.1)/.9)end),
     explanation='A little space helps the useful part come through.',
     answers={{id='more',label='More details, everywhere'},{id='space',label='A little clarity and space'},{id='rush',label='Getting there as fast as possible'}}}
  end

  function components.question_sticker(w, h)
    return{width=math.min(w,740),height=h,font_size=24,accent='#e8bc95',prompt='What makes a tool feel thoughtful?',
     response=authored(function(time)return time<3.6 and 'It makes the next little step feel easy.' or 'And it leaves a little room for you.'end),
     author='Ana Petrović · Studio North',reveal=authored(function(time)return clamp((time-.8)/1.4)end)}
  end

  function components.emoji_slider(w, h)
    return{width=math.min(w,780),height=h,font_size=24,accent='#e9ce82',prompt='How satisfying is a tiny detail done well?',average=.62,
     value=authored(function(time)return math.floor((.18+.75*clamp(time/5))*1000+.5)/1000 end)}
  end

  function components.countdown_sticker(w, h)
    return{width=math.min(w,820),height=h,font_size=26,accent='#a8ccec',title='A new little chapter is almost here',
     active_label='Join us for the first look',expired_label='Let’s begin.',remaining_seconds=authored(function(time)return math.max(0,5-math.floor(time))end)}
  end
end

-- Formats
do
  local function authored(fn)return M.state.derived(function(ctx)return fn(ctx.time)end)end
  local function clamp(v)return math.max(0,math.min(1,v))end
  local function artwork(background,accent)
   return function(n,w,h)
    n:rectangle{width=w,height=h,fill=background}
    n:ellipse{x=w*.12,y=h*.12,width=w*.74,height=w*.74,fill=accent,
     scale=authored(function(time)return 1+.09*math.sin(time*1.7)end)}
    n:path{data=('M %g %g L %g %g L %g %g L %g %g Z'):format(-w*.1,h*.75,w*1.1,h*.38,w*1.1,h*1.1,-w*.1,h*1.1),fill='#33495e'}
    n.add:number_display{x=w*.16,y=h*.34,width=w*.68,height=h*.22,font_size=math.max(12,math.floor(math.min(w,h)*.16)),
     value=authored(function(time)return 12+math.floor(time*7)end),suffix=' ideas',color='#f8ecd8'}
   end
  end

  function components.link_preview(w, h)
    return{width=math.min(w,720),height=h,font_size=20,domain='fieldnotes.ovenling.dev',title='Small tools, useful ideas',
     excerpt='A field guide to making the useful details clear. Native content stays editable inside its clipped thumbnail.',
     thumbnail=artwork('#496b76','#b8d9bf'),accent='#b8d9bf',loading=authored(function(time)return time<2.2 end),
     reveal=authored(function(time)return clamp((time+.3)/2.5)end)}
  end

  function components.reshare_card(w, h)
    return{width=math.min(w,760),height=h,font_size=20,author='Studio North',commentary='This is the detail that made the whole idea click.',
     quoted_author='Ana Petrović · @ana',quoted_text='The best tools leave you with a clear next step. A little space and a useful detail go a long way.',
     context=authored(function(time)return time<2.5 and 'Adding a little context…' or 'Shared with the studio' end),media=artwork('#5c5577','#d0bce5'),accent='#d0bce5',
     reveal=authored(function(time)return clamp((time+.4)/2.6)end)}
  end

  function components.thread_post(w, h)
    return{width=math.min(w,780),height=h,font_size=20,title='Three small steps',accent='#b4d6ee',
     posts={{id='notice',author='Studio North · 1/3',text='Notice the small thing that keeps getting in the way.'},
      {id='shape',author='Studio North · 2/3',text='Give one useful solution enough space to be understood.'},
      {id='share',author='Studio North · 3/3',text='Share what helped, and leave a clear next step.'}},
     reveal=authored(function(time)return clamp((time+.4)/3.6)end),
     active=authored(function(time)return time<2.2 and 'notice' or time<4.1 and 'shape' or 'share'end)}
  end

  function components.short_video(w, h)
    return{width=math.min(w,h*9/16),height=h,font_size=18,creator='@studionorth',content=artwork('#4b6c65','#e3c98f'),accent='#e3c98f',
     caption=authored(function(time)return time<3 and 'A small idea taking shape.' or 'Make the useful detail clear.'end),
     likes=authored(function(time)return 1234+math.floor(time*13)end),comments=42,shares=17,duration=7,
     time=authored(function(time)return math.min(7,time)end),reveal=authored(function(time)return clamp((time+.4)/1.5)end)}
  end
end

-- Discovery
do
  local d=M.state.derived
  local function phase(ctx)return math.max(0,math.min(1,ctx.time/2.4))end
  local function cover(color,kind)
   return function(n,w,h)
    n:rectangle{width=w,height=h,fill=color}
    if kind==1 then
     n:rectangle{x=w*.23,y=h*.18,width=w*.54,height=h*.64,radius=5,fill='#f0d8aa',rotation=-8,anchor_x=w*.27,anchor_y=h*.32}
     n:path{data=('M %g %g L %g %g L %g %g'):format(w*.30,h*.62,w*.48,h*.36,w*.73,h*.57),fill='#00000000',stroke='#495d6a',stroke_width=3,stroke_join='round'}
    elseif kind==2 then
     n:ellipse{x=w*.22,y=h*.20,width=w*.56,height=h*.56,fill='#ebbc7e'}
     n:rectangle{x=0,y=h*.65,width=w,height=h*.4,fill='#3e6b7a'}
    else
     for i=1,3 do n:rectangle{x=w*.23,y=h*(.24+i*.14),width=w*(.52-i*.05),height=h*.05,fill='#e6e2ce',radius=2}end
    end
   end
  end

  function components.story_highlights(w, h)
    return{width=math.min(w,900),height=math.min(h,280),font_size=20,
     selected=d(function(ctx)return({'work','places','notes','studio'})[math.floor(ctx.time/1.5)%4+1]end),progress=d(function(ctx)return (ctx.time%1.5)/1.5 end),
     items={{id='work',label='Recent work',cover=cover('#476376',1)},{id='places',label='Places',cover=cover('#755b72',2)},
      {id='notes',label='Field notes',seen=true,cover=cover('#61785c',3)},{id='studio',label='Studio',seen=true,cover=cover('#886b4e',1)}}}
  end

  function components.mention_chip(w, h)
    return{width=math.min(w,570),height=120,font_size=25,name='Ana Petrović',handle='@anacreates',verified=true,
     selected=d(function(ctx)return math.floor(ctx.time/1.5)%2==1 end),avatar=cover('#6a7e8d',2)}
  end

  function components.hashtag_board(w, h)
    return{width=w,height=h,font_size=20,selected=d(function(ctx)return({'motion','learn','create'})[math.floor(ctx.time/1.5)%3+1]end),
     items={{id='motion',tag='#MotionDesign',category='Design',posts=d(function(ctx)return math.floor(15820+phase(ctx)*2420)end),growth=24.8},
      {id='learn',tag='#LearnInPublic',category='Learning',posts=d(function(ctx)return math.floor(6500+phase(ctx)*1130)end),growth=12.4},
      {id='create',tag='#CreateEveryDay',category='Creative',posts=4380,growth=-3.2}}}
  end

  function components.creator_list(w, h)
    return{width=w,height=h,font_size=19,selected=d(function(ctx)return({'alex','sam','ana'})[math.floor(ctx.time/1.5)%3+1]end),
     items={{id='alex',name='Alex Morgan',handle='@alexmakes',bio='Design, motion, and useful little things.',followers=12400,
      follow_state=d(function(ctx)return ctx.time<2 and 'not_following' or 'following'end)},
      {id='sam',name='Sam Rivera',handle='@samdraws',bio='Sketching ideas into stories.',followers=8200,follow_state='following'},
      {id='ana',name='Ana Petrović',handle='@anacreates',bio='Learning something new every week.',followers=5600,follow_state='requested'}}}
  end

  function components.social_link_hub(w, h)
    return{width=math.min(w,760),height=h,font_size=19,name='Alex Morgan',handle='@alexmakes',bio='Make something useful. Share what you learn.',
     selected=d(function(ctx)return({'work','learn','notes'})[math.floor(ctx.time/1.5)%3+1]end),
     links={{id='work',label='Selected work',url='alex.example/work'},{id='learn',label='Tutorials and resources',url='alex.example/learn'},
      {id='notes',label='Weekly creative notes',url='alex.example/notes'}}}
  end
end

-- Live
do
  local function authored(fn)return M.state.derived(function(ctx)return fn(ctx.time)end)end
  local function clamp(x)return math.max(0,math.min(1,x))end
  local function avatar(bg,fg)
   return function(n,w,h)
    n:rectangle{width=w,height=h,fill=bg}
    n:ellipse{x=w*.23,y=h*.12,width=w*.54,height=h*.54,fill=fg}
    n:ellipse{x=-w*.12,y=h*.68,width=w*1.24,height=h*.90,fill=fg}
    n:path{data=('M %g %g L %g %g L %g %g Z'):format(w*.66,h*.1,w*.96,h*.24,w*.78,h*.40),fill='#f4ead1'}
   end
  end

  function components.subscriber_alert(w, h)
    return{width=math.min(w,820),height=math.min(h,280),font_size=22,supporter='Ana Petrović',tier='Studio member',
     months=authored(function(time)return time<3 and 12 or 13 end),message='A whole year of useful little ideas.',avatar=avatar('#57657d','#cbbde2'),accent='#d2bee8',
     progress=authored(function(time)return clamp((time+.3)/5.5)end)}
  end

  function components.donation_alert(w, h)
    return{width=math.min(w,800),height=math.min(h,300),font_size=22,donor='Mira · @miramakes',currency='EUR',decimals=2,
     amount=authored(function(time)return time<3.5 and 25.5 or 50.75 end),message='For the next useful little tool. Keep making things that help!',accent='#e8c898',
     progress=authored(function(time)return clamp((time+.5)/4.8)end)}
  end

  function components.raid_alert(w, h)
    return{width=math.min(w,820),height=math.min(h,280),font_size=22,creator='@studionorth',
     viewers=authored(function(time)return 124+math.floor(clamp(time/5)*36)end),message='Welcome, friends. There is room for everyone.',avatar=avatar('#416e77','#b5d7cf'),accent='#b5d7cf',
     progress=authored(function(time)return clamp((time+.4)/5)end)}
  end

  function components.stream_goal(w, h)
    return{width=math.min(w,850),height=math.min(h,300),font_size=22,label='A better community workshop',unit='members helping build the next chapter',target=100,
     current=authored(function(time)return math.floor(clamp(time/5.2)*120)end),milestones={{id='first',value=25,label='First tools'},{id='half',value=50,label='Shared bench'},{id='done',value=100,label='Doors open'}},
     accent='#b5d7b0',progress=1}
  end

  function components.pinned_comment(w, h)
    return{width=math.min(w,820),height=math.min(h,320),font_size=22,pin_id='studio-note',author='Lena · @lenamakes',avatar=avatar('#785b69','#e1b7c4'),accent='#e1b7c4',
     message='The little details make this feel like a place to come back to. Thank you for sharing the process.',
     reactions=authored(function(time)return 12+math.floor(time*3)end),liked=authored(function(time)return time>=2.7 end),
     progress=authored(function(time)return clamp((time+.6)/4.3)end)}
  end
end

-- Insights
do
  local d=M.state.derived
  local function progress(ctx)return math.max(0,math.min(1,ctx.time/2.4))end

  function components.post_insights(w, h)
    return{width=w,height=h,font_size=21,caption='Design in motion',period='Last 7 days',
     metrics={{id='reach',label='Reach',value=d(function(ctx)return math.floor(22100+6300*progress(ctx))end),previous=22100},
      {id='impressions',label='Impressions',value=d(function(ctx)return math.floor(36400+4800*progress(ctx))end),previous=36400},
      {id='saves',label='Saves',value=d(function(ctx)return math.floor(620+222*progress(ctx))end),previous=620},
      {id='shares',label='Shares',value=d(function(ctx)return math.floor(280+38*progress(ctx))end),previous=280}},
     preview=function(n,pw,ph)
      n:rectangle{width=pw,height=ph,fill='#405770'}
      n:ellipse{x=pw*.1,y=ph*.12,width=pw*.8,height=pw*.8,fill='#dfbc80'}
      n:rectangle{x=-pw*.1,y=ph*.62,width=pw*1.2,height=ph*.5,rotation=-12,fill='#89c6b9'}
      n.add:number_display{x=0,y=ph*.25,width=pw,height=ph*.25,value=42,font_size=48,color='#203446',text_align='center'}
     end}
  end

  function components.video_retention(w, h)
    return{width=w,height=h,font_size=21,title='How long viewers stay',reveal=d(function(ctx)return math.min(1,ctx.time/1.8)end),
     playhead=d(function(ctx)return math.min(60,ctx.time*10)end),samples={{id='start',time=0,value=100},
      {id='hook',time=5,value=89},{id='intro',time=12,value=78},{id='idea',time=22,value=75},
      {id='detail',time=35,value=65},{id='result',time=48,value=62},{id='end',time=60,value=56}}}
  end

  function components.audience_breakdown(w, h)
    return{width=w,height=h,font_size=21,title='Who is watching',reveal=d(progress),
     selected=d(function(ctx)return ctx.time<2.4 and '' or({'young','core','mid','older'})[math.floor((ctx.time-2.4)/1.1)%4+1]end),
     items={{id='young',label='18–24 years',value=2400},{id='core',label='25–34 years',value=4800},
      {id='mid',label='35–44 years',value=1900},{id='older',label='45+ years',value=900}}}
  end

  function components.engagement_heatmap(w, h)
    return{width=w,height=h,font_size=20,reveal=d(function(ctx)return math.min(1,ctx.time/1.2)end),
     selected_day=d(function(ctx)return math.floor(ctx.time*.9)%7+1 end),
     selected_hour=d(function(ctx)return math.floor(ctx.time*.7)%6+1 end)}
  end

  function components.posting_schedule(w, h)
    return{width=w,height=h,font_size=21,title='This week’s publishing plan',timezone='Europe / Belgrade',
     selected=d(function(ctx)return({'morning','midday','evening'})[math.floor(ctx.time/1.7)%3+1]end),
     items={{id='morning',date='Oct 22',time='09:00',channel='Short video',title='A useful design tip',status='published'},
      {id='midday',date='Oct 22',time='13:30',channel='Carousel',title='The process, step by step',status=d(function(ctx)return ctx.time<3 and 'queued' or 'published'end)},
      {id='evening',date='Oct 23',time='18:00',channel='Story',title='Behind the scenes',status='draft'}}}
  end
end

return require('component_render') {
  components=components,
  frames=240, default='story_poll',
}
