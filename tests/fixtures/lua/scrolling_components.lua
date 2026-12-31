-- Catches measurement-free ticker repetition, clipped long text, endpoint drift,
-- ignored document selection/highlights, and state validation without rollback.
local M,C=Layercake,Layercake.components
local ticker,short,long,credits,docs
local function prop(n,key) return n:_property_value(key) end
local function near(a,b,message) assert(math.abs(a-b)<.001,message) end
local function mark(n,name) n:set{name=name};return n end
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=420,setup=function(scene)
  assert(type(C.ticker_strip)=='function','ticker_strip component is missing')
  assert(type(C.credits_roll)=='function','credits_roll component is missing')
  assert(type(C.document_pages)=='function','document_pages component is missing')
  local measured=M.text.measure_text('A short headline',{width=1000000,font_size=20,font_family='Sans Serif',font_weight=500,wrap='none'}).width+2+20+10+28
  local seamClock=M.state.derived(function(ctx) return ctx.time*measured/64 end)
  ticker=C.ticker_strip(scene,{width=240,height=46,font_size=20,gap=28,speed=64,time=seamClock,items={{id='news',text='A short headline',icon='sparkles'}}})
  mark(ticker.parts.copies[1].root,'ticker-first');mark(ticker.parts.copies[2].root,'ticker-second')
  mark(ticker.parts.copies[1].items.news.text,'ticker-text');mark(ticker.parts.clip,'ticker-clip')
  short=C.ticker_strip(scene,{y=50,width=240,height=32,font_size=16,gap=12,speed=30,items={{id='a',text='A'}}})
  mark(short.parts.copies[#short.parts.copies].root,'ticker-short-last')
  long=C.ticker_strip(scene,{y=86,width=240,height=32,font_size=16,speed=80,items={{id='long',text=string.rep('Long scrolling content ',12)}}})
  mark(long.parts.copies[1].items.long.text,'ticker-long-text')
  assert(not pcall(function() ticker:set_state{items={{id='unknown',text='bad'}}} end))
  assert(not pcall(function() ticker:set_state{items={[2]={id='news',text='sparse'}}} end))
  assert(not pcall(function() ticker:set_state{speed=-1} end))
  assert(not pcall(function() ticker:set_state{max_copies=1} end))
  assert(not pcall(function() ticker:set_state{gap=0,items={{id='news',icon='sparkles',text=string.rep('x',70000)}}} end))
  credits=C.credits_roll(scene,{x=300,width=300,height=140,start_time=1,duration=2,sections={
    {id='cast',title='CAST',logo={src='../presentation/wide.png',width=48,height=24},entries={{id='ada',role='Director',names={'Ada Lovelace','Grace Hopper'}}}},
    {id='thanks',title='THANK YOU',entries={{id='team',names={'The whole team'}}}}}})
  mark(credits.parts.content,'credits-content');mark(credits.parts.clip,'credits-clip')
  mark(credits.parts.sections.cast.logo,'credits-logo');mark(credits.parts.sections.cast.title,'credits-title');mark(credits.parts.sections.cast.entries.ada.names[1],'credits-name')
  assert(not pcall(function() credits:set_state{duration=0} end))
  assert(not pcall(function() credits:set_state{columns=9} end))
  assert(not pcall(function() credits:set_state{sections={{id='unknown',entries={}}}} end))
  local page=M.state(1);page:set{2,at=M.seconds(2)}
  local scroll=M.state(0);scroll:set{1,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
  local highlight=M.state('intro');highlight:set{'second',at=M.seconds(2)}
  docs=C.document_pages(scene,{x=300,y=180,width=300,height=160,padding=16,font_size=16,page=page,scroll=scroll,highlight=highlight,pages={
    {id='one',blocks={{id='heading',kind='heading',text='A readable heading'},
      {id='intro',text=string.rep('A long readable paragraph wraps naturally. ',16)}}},
    {id='two',blocks={{id='second',kind='heading',text='Second page'},{id='body',text='Selected pages keep their own retained text.'}}}}})
  mark(docs.parts.pages.one.root,'document-one');mark(docs.parts.pages.two.root,'document-two')
  mark(docs.parts.pages.one.content,'document-content');mark(docs.parts.pages.one.blocks.intro.text,'document-paragraph')
  mark(docs.parts.pages.one.blocks.intro.highlight,'document-highlight');mark(docs.parts.pages.two.blocks.second.highlight,'document-highlight-second')
  mark(docs.parts.clip,'document-clip')
  assert(not pcall(function() docs:set_state{page=3} end))
  assert(not pcall(function() docs:set_state{highlight='unknown'} end))
  assert(not pcall(function() docs:set_state{scroll=1.1} end))
  assert(not pcall(function() docs:set_state{padding=200} end))
  assert(not pcall(function() docs:set_state{pages={{id='one',blocks={{id='new',text='bad'}}}}} end))
end}

local render=demo.render
function demo.render(frame,inputs,composition)
  local tree=render(frame,inputs,composition)
  local time=frame/composition.fps
  local a,b=ticker.parts.copies[1].root,ticker.parts.copies[2].root
  near(prop(b,'x')-prop(a,'x'),prop(a,'width'),'ticker copies are not separated by measured content period')
  if time%1==0 then near(prop(a,'x'),0,'ticker jumps at a measured seam boundary') end
  assert(prop(ticker.parts.copies[1].items.news.text,'text')=='A short headline','invalid ticker state did not roll back')
  assert(prop(long.parts.copies[1].items.long.text,'width')>240,'long ticker text was truncated to viewport')
  local covered=0
  for _,copy in ipairs(short.parts.copies) do if prop(copy.root,'opacity')>0 then covered=math.max(covered,prop(copy.root,'x')+prop(copy.root,'width')) end end
  assert(covered>=240,'single short ticker item leaves the viewport empty')
  near(prop(credits.parts.sections.cast.logo,'width'),48,'credit logo width changed')
  near(prop(credits.parts.sections.cast.logo,'height'),24,'credit logo height changed')
  local content=credits.parts.content
  if time<=1 then near(prop(content,'y'),140,'credits ignored start_time') end
  if time>=3 then near(prop(content,'y'),-prop(content,'height'),'credits did not clear the viewport at duration endpoint') end
  if time==2 then near(prop(content,'y'),(140-prop(content,'height'))/2,'credits midpoint has wrong duration') end
  local one,two=docs.parts.pages.one,docs.parts.pages.two
  assert(prop(one.root,'opacity')==(time<2 and 1 or 0) and prop(two.root,'opacity')==(time<2 and 0 or 1),'document selected page is incorrect')
  assert(prop(one.blocks.intro.text,'text'):find('\n'),'document paragraph did not wrap')
  assert(prop(one.blocks.intro.text,'height')>prop(one.root,'height'),'long document content was shortened')
  near(prop(one.blocks.intro.highlight,'opacity'),time<2 and .2 or 0,'document first highlight is incorrect')
  near(prop(two.blocks.second.highlight,'opacity'),time>=2 and .2 or 0,'document second highlight is incorrect')
  if time==0 then near(prop(one.content,'y'),0,'document scroll did not rewind') end
  if time>=2 then near(prop(one.content,'y'),-(prop(one.content,'height')-prop(one.root,'height')),'document scroll did not reach its endpoint') end
  return tree
end
return demo
