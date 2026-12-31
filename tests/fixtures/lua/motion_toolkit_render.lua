local M = Layercake
local components = {}
local charts = {}

-- Commerce
do
  local function value(fn)return M.state.derived(function(ctx)return fn(ctx.time)end)end
  local function clamp(x)return math.max(0,math.min(1,x))end

  function components.price_tag(w, h)
    return{width=math.min(w,820),height=h,title='THE WEEKEND EDIT',currency='EUR',old_price_cents=2499,
     price_cents=value(function(t)return 1999-math.floor(500*clamp((t-1)/3))end),paper_color='#d6b97f',color='#25384b',
     tilt=value(function(t)return math.sin(t*1.4)*10 end),progress=value(function(t)return clamp(t/.8)end)}
  end

  function components.barcode(w, h)
    return{width=math.min(w,760),height=h,title='STUDIO GOODS / EAN-13',paper_color='#f5f0e4',color='#23343c',
     code=value(function(t)return t<3.5 and '400638133393' or '629104150021'end),
     progress=value(function(t)return clamp((t<3.5 and t or t-3.5)/1.5)end)}
  end

  function components.review_summary(w, h)
    return{width=math.min(w,900),height=h,title='Loved in the little moments',accent='#e0ba74',
     counts={3,7,value(function(t)return 12+math.floor(5*clamp(t/5))end),
      value(function(t)return 33+math.floor(40*clamp(t/5))end),value(function(t)return 93+math.floor(90*clamp(t/5))end)},
     progress=value(function(t)return clamp(t/1.8)end)}
  end
end

-- Communication
do
  local function authored(fn)return M.state.derived(function(ctx)return fn(ctx.time)end)end

  function components.call_screen(w, h)
    return{width=math.min(w,480),height=h,font_size=21,name='Nina Park',initials='NP',accent='#b6e2ba',
     state=authored(function(time)return time<1.3 and 'incoming' or time<2.2 and 'connecting' or time<6.2 and 'active' or 'ended'end),
     elapsed=authored(function(time)return math.max(0,math.min(4,time-2.2))end),
     speaker=authored(function(time)return time>=3.2 end),muted=authored(function(time)return time>=4.6 and time<5.8 end)}
  end
end

-- Charts
do
  local function clock(fn)return M.state.derived(function(ctx)return fn(ctx.time)end)end
  local function reveal(t)local p=math.max(0,math.min(1,(t-.15)/1.25));return p*p*(3-2*p)end
  local function value(base,amplitude,phase)return clock(function(t)return base+amplitude*math.sin(t*.85+phase)end)end

  function charts.radial_bar_chart(w, h)
    return{width=w,height=h,title='Launch readiness',min=0,max=100,sweep_angle=300,progress=clock(reveal),font_size=18,
     items={{id='design',label='Design',value=value(77,13,.2),color='#83dfbf'},
      {id='build',label='Build',value=value(63,17,1.4),color='#82b9ff'},
      {id='review',label='Review',value=value(49,21,2.7),color='#f2cb77'}}}
  end

  function charts.stacked_area_chart(w, h)
    local series={{id='product',label='Product',color='#83dfbf',values={}},{id='services',label='Services',color='#82b9ff',values={}},{id='support',label='Support',color='#f2cb77',values={}}}
    for i=1,8 do
     series[1].values[i]=value(19+i*5,4,i*.45)
     series[2].values[i]=value(13+i*3,3,i*.65+1)
     series[3].values[i]=value(7+i*1.5,2,i*.35+2)
    end
    return{width=w,height=h,title='Revenue mix',series=series,max=130,x_min=1,x_max=8,x_label='Quarter',y_label='Revenue · $k',progress=clock(reveal),font_size=18}
  end

  function charts.marimekko_chart(w, h)
    return{width=w,height=h,title='Demand by market and device',progress=clock(reveal),font_size=18,
     segments={{id='desktop',label='Desktop',color='#83dfbf'},{id='mobile',label='Mobile',color='#82b9ff'},{id='tablet',label='Tablet',color='#f2cb77'}},
     columns={{id='north',label='North',values={value(42,12,0),value(32,8,1),value(9,3,2)}},
      {id='south',label='South',values={value(28,6,2),value(46,15,0),value(15,4,1)}},
      {id='west',label='West',values={value(34,10,1),value(24,8,2),value(12,3,0)}},
      {id='east',label='East',values={value(21,7,2),value(36,9,1),value(10,3,0)}}}}
  end

  function charts.quadrant_chart(w, h)
    return{width=w,height=h,title='Initiative map',x_min=0,x_max=10,y_min=0,y_max=10,x_label='Effort',y_label='Impact',
     split_x=value(5,.5,0),split_y=value(5,.35,2),progress=clock(reveal),font_size=18,
     regions={{id='quick',label='Quick wins',color='#83dfbf'},{id='strategic',label='Strategic',color='#82b9ff'},
      {id='later',label='Later',color='#ef8f92'},{id='routine',label='Routine',color='#f2cb77'}},
     points={{id='search',label='Search',x=value(2.2,.55,1),y=value(7.8,.5,0)},
      {id='onboarding',label='Onboarding',x=value(7.5,.7,2),y=value(8.1,.65,1)},
      {id='export',label='Export',x=value(7.8,.6,0),y=value(2.4,.6,2)},
      {id='settings',label='Settings',x=value(2.8,.5,1),y=value(2.1,.5,0)}}}
  end
end

-- Animation
do
  local function clock(fn)return M.state.derived(function(ctx)return fn(ctx.time)end)end
  local function wave(t)return .5-.5*math.cos(t*1.15)end

  function components.bezier_editor(w, h)
    return{width=w,height=h,progress=clock(wave),points={{x=0,y=0},{x=.1,y=.92},{x=.8,y=.06},{x=1,y=1}},font_size=22}
  end

  function components.easing_graph(w, h)
    return{width=w,height=h,curve='out_back',progress=clock(wave),font_size=22}
  end
end

-- Graphics
do
  local function value(fn)return M.state.derived(function(ctx)return fn(ctx.time)end)end
  local function clamp(x)return math.max(0,math.min(1,x))end

  function components.burst_callout(w, h)
    return{width=math.min(w,650),height=h,spikes=16,inner_ratio=.82,title='MORE ROOM',value='25%',subtitle='for good ideas',
     fill='#d6af78',color='#253d4a',rotation=value(function(t)return 8*math.sin(t*.9)end),progress=value(function(t)return clamp(t/1.6)end)}
  end

  function components.speech_balloon(w, h)
    return{width=math.min(w,850),height=h,fill='#b83b596b',border_color='#8cbfcb',stroke_width=1.5,auto_font_size=true,
     tail_side=value(function(t)return ({'top','right','bottom','left'})[math.floor(t/2)%4+1]end),
     text=value(function(t)return t<3.6 and 'Good ideas deserve\na little breathing room.' or 'Give them a shape.\nThen let them move.'end),
     tail_position=value(function(t)return .3+.4*(.5+.5*math.sin(t*.8))end),progress=value(function(t)return clamp(t/1.6)end)}
  end

  function components.isometric_blocks(w, h)
    local blocks={};local colors={'#d7b783','#8bbfc7','#a7c2a1'}
    for row=1,3 do for column=1,4 do local index=(row-1)*4+column
     blocks[#blocks+1]={id='block'..index,row=row,column=column,label=string.char(64+index),color=colors[(row+column)%3+1],
      height=value(function(t)return .15+.70*(.5+.5*math.sin(t*.8+index*.45))end)}
    end end
    return{width=w,height=h,rows=3,columns=4,blocks=blocks,title='ONE GRID / TWELVE POSSIBILITIES',caption='NATIVE FACES · AUTHORED HEIGHTS',
     selected=value(function(t)return 'block'..(math.floor(t*.7)%12+1)end),progress=value(function(t)return clamp(t/1.5)end)}
  end
end

-- Social
do
  local function authored(fn)return M.state.derived(function(ctx)return fn(ctx.time)end)end
  local function clamp(v)return math.max(0,math.min(1,v))end
  local function studio_avatar(n,w,h)
   n:ellipse{width=w,height=h,fill='#e4bc87'}
   n:text{width=w,height=h,text='SN',font_family='DejaVu Sans',font_size=math.floor(math.min(w,h)*.33),font_weight=700,color='#23384a',text_align='center',vertical_align='center'}
  end
  local function story_art(background,accent,kind)
   return function(n,w,h)
    n:rectangle{width=w,height=h,fill=background}
    n:ellipse{x=w*.65,y=h*.04,width=w*.7,height=w*.7,fill='#18ffffff'}
    if kind=='idea' then
     local d=math.min(w,h)*.38
     n:ellipse{x=(w-d)/2,y=h*.30,width=d,height=d,fill=accent}
     n:rectangle{x=w*.43,y=h*.61,width=w*.14,height=h*.045,fill='#f2e4cc',radius=4}
     n:path{data=('M %g %g L %g %g M %g %g L %g %g'):format(w*.27,h*.35,w*.20,h*.30,w*.73,h*.35,w*.80,h*.30),stroke=accent,stroke_width=4,stroke_cap='round'}
    elseif kind=='draft' then
     n:rectangle{x=w*.24,y=h*.29,width=w*.52,height=h*.37,fill='#f2e4cc',radius=9}
     for i=1,4 do n:rectangle{x=w*.30,y=h*(.35+i*.05),width=w*(i==4 and .24 or .38),height=3,fill=background,radius=1.5}end
    else
     n:path{data=('M %g %g L %g %g L %g %g L %g %g Z'):format(w*.19,h*.36,w*.81,h*.36,w*.81,h*.65,w*.19,h*.65),fill=accent}
     n:path{data=('M %g %g L %g %g L %g %g'):format(w*.19,h*.36,w*.5,h*.53,w*.81,h*.36),stroke=background,stroke_width=4,fill='#00000000',stroke_join='round'}
    end
   end
  end

  function components.social_profile(w, h)
    return{width=math.min(w,700),height=h,font_size=20,name='Studio North',handle='@studionorth',
     bio='Small ideas. Useful tools. Thoughtful details worth sharing.',avatar=studio_avatar,accent='#e1bb85',
     follow_state=authored(function(time)return time<2.5 and 'not_following' or time<4.8 and 'requested' or 'following'end),
     reveal=authored(function(time)return clamp((time+.4)/2.5)end),
     stats={{id='followers',label='Followers',value=authored(function(time)return 12100+math.floor(time*36)end)},
      {id='following',label='Following',value=86},{id='posts',label='Posts',value=142}}}
  end

  function components.story_sequence(w, h)
    return{width=math.min(w,470),height=h,font_size=20,author='Studio North',handle='@studionorth',initials='SN',accent='#e1bb85',
     time=authored(function(time)return time end),stories={
      {id='idea',duration=2.1,caption='Start with a useful idea.',content=story_art('#385b70','#e4bc87','idea')},
      {id='draft',duration=2.2,caption='Give the thought a little shape.',content=story_art('#5d4f71','#c6ace5','draft')},
      {id='share',duration=2.7,caption='Share the part that helps.',content=story_art('#476b61','#9bd4b5','share')},
     }}
  end

  function components.comment_thread(w, h)
    return{width=math.min(w,780),height=h,font_size=20,title='A useful conversation',accent='#b4d6ee',
     reveal=authored(function(time)return clamp((time+.2)/3)end),
     selected=authored(function(time)return time<2.3 and 'nina' or time<4.6 and 'sam' or 'ana'end),
     comments={{id='nina',author='Nina Park',text='The useful part is how clearly the idea comes through.',
       reactions=authored(function(time)return 12+math.floor(time*2)end),liked=true},
      {id='sam',parent='nina',author='Sam Rivera',text='A little space gives the details room to breathe.',reactions=7,
       liked=authored(function(time)return time>3.4 end)},
      {id='ana',parent='sam',author='Ana Petrović',text='That makes the next step feel obvious.',reactions=4}}}
  end

  function components.reaction_burst(w, h)
    return{width=math.min(w,820),height=h,count=28,size=32,seed=2026,spread=.92,duration=2.8,
     time=authored(function(time)return(time+.65)%2.8 end),icons={'heart','star','like','smile'},
     colors={'#e892a9','#e7c578','#92c1eb','#a9d9b6'},accent='#c7bfdc'}
  end
end

return require('component_render') {
  components=components, charts=charts,
  frames=240, default='price_tag',
}
