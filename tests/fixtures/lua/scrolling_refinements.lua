-- Catches optical ticker misalignment and missing/direction-unstable page curls.
local M,C=Layercake,Layercake.components
local aligned={}
local docs,automatic,instant,authored,manual,reading
local function get(n,k) return n:_property_value(k) end
local function near(a,b,message) assert(math.abs(a-b)<.001,message..': '..tostring(a)..' vs '..tostring(b)) end
local function name(n,k) n:set{name=k};return n end
local pages={
 {id='one',blocks={{id='one-title',kind='heading',text='The first chapter'},{id='one-body',text='A real page of editable text. The outgoing sheet curls away to reveal the next chapter.'}}},
 {id='two',blocks={{id='two-title',kind='heading',text='A fresh perspective'},{id='two-body',text='The next page stays readable under the curled sheet. Seek backward and the exact same turn appears again.'}}},
 {id='three',blocks={{id='three-title',kind='heading',text='The final notes'},{id='three-body',text='Forward and backward page changes share retained content and deterministic timing.'}}},
}
local demo=M.composition{width=720,height=440,fps=30,duration_in_frames=240,setup=function(scene)
 scene:rectangle{width=720,height=440,fill='#142133'}
 for i,a in ipairs{{'HAMBURG','DejaVu Sans',18},{'Agjypq','DejaVu Sans',30},{'HAMBURG','DejaVu Serif',24},
   {'Agjypq','DejaVu Serif',20},{'HAMBURG','DejaVu Sans Mono',28},{'Agjypq','DejaVu Sans Mono',16}} do
  local ticker=C.ticker_strip(scene,{x=10,y=10+(i-1)*62,width=330,height=52,font_family=a[2],font_size=a[3],speed=0,gap=80,
   background_color='#24364a',color='#ffffff',items={{id='sample',text=a[1],icon=i%2==0 and 'star' or nil}}})
  aligned[i]={ticker=ticker,text=a[1],family=a[2],font=a[3]}
  name(ticker.root,'alignment-'..i);name(ticker.parts.copies[1].items.sample.text,'alignment-text-'..i)
 end
 local page=M.state.derived(function(ctx)
  return ctx.time<1 and 1 or ctx.time<3 and 2 or ctx.time<4 and 1 or ctx.time<4.2 and 3 or 2
 end)
 docs=C.document_pages(scene,{x=360,y=10,width=340,height=390,padding=22,font_size=18,heading_size=28,
  pages=pages,page=page,page_transition='flip',flip_duration=.6,background_color='#f4ead7',paper_color='#e8dcc6',color='#203048',highlight='two-body'})
 name(docs.parts.pages.one.root,'flip-one');name(docs.parts.pages.two.root,'flip-two');name(docs.parts.pages.three.root,'flip-three')
 name(docs.parts.pages.one.blocks['one-title'].text,'flip-editable-heading')
 automatic=C.document_pages(scene,{x=1000,width=300,height=240,pages=pages,page_duration=2,page_transition='flip',flip_duration=.6})
 instant=C.document_pages(scene,{x=1400,width=300,height=240,pages=pages,page=page})
 reading=C.document_pages(scene,{x=2600,width=300,height=240,pages=pages,page_transition='flip',flip_duration=.6,
  page=M.state.derived(function(ctx)return ctx.time<1 and 1 or 2 end),scroll=M.state.derived(function(ctx)return ctx.time<1 and 1 or 0 end)})
 manual=C.document_pages(scene,{x=2200,width=300,height=240,pages=pages,page_transition='flip',flip={from=1,to=2,progress=.25}})
 authored=C.document_pages(scene,{x=1800,width=300,height=240,pages=pages,page_transition='flip',flip={from='three',to='one',start=1,duration=.6}})

end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition)
 local time=frame/composition.fps
 for _,a in ipairs(aligned) do
  local node=a.ticker.parts.copies[1].items.sample.text
  local shape=M.text.shapes(a.text,{font_size=a.font,font_family=a.family,font_weight=500})
  local m=M.text.measure_text(a.text,{width=100000,font_size=a.font,font_family=a.family,font_weight=500,wrap='none'})
  local lh=get(node,'line-height') or m.line_height
  local top=get(node,'vertical-align')=='center' and (get(node,'height')-lh)/2 or 0
  local visibleCenter=get(node,'y')+top+shape.ink_bounds.y+shape.ink_bounds.height/2
  near(visibleCenter,26,'ticker visible ink is not centered for '..a.family..' / '..a.text)
 end
 assert(not pcall(function() docs:set_state{flip_duration=0} end),'invalid flip duration accepted')
 assert(not pcall(function() docs:set_state{flip_corner='middle'} end),'invalid flip corner accepted')
 assert(not pcall(function() docs:set_state{curl_radius=0} end),'invalid curl radius accepted')
 assert(not pcall(function() docs:set_state{paper_color='invalid color'} end),'invalid paper color accepted')
 assert(not pcall(function() docs:set_state{flip_shadow=1.1} end),'invalid paper shadow accepted')
 assert(not pcall(function() docs:set_state{flip_thickness=.1} end),'invalid paper thickness accepted')
 assert(not pcall(function() docs:set_state{flip_translucency=-1} end),'invalid paper translucency accepted')
 assert(not pcall(function() docs:set_state{flip_easing='unknown'} end),'invalid flip easing accepted')
 assert(not pcall(function() docs:set_state{flip={from='missing',to=1,start=0}} end),'unknown authored flip page accepted')
 assert(get(docs.parts.pages.one.paper,'fill')=='#ffe8dcc6','page paper must use its authored material color')
 assert(docs.parts.surface and docs.parts.pages.one.capture,'page flip did not retain isolated page captures')
 for _,pair in ipairs{{docs,'flip'},{automatic,'automatic'},{authored,'authored'}} do
  for id,a in pairs(pair[1].parts.pages) do name(a.capture,pair[2]..'-capture-'..id) end
 end
 local function effect(c,id)
  for _,e in ipairs(get(c.parts.pages[id].capture,'effects') or {}) do if e.type=='scene-transition-pair' then return e end end
 end
 local manualEffect=assert(effect(manual,'two'),'explicit paper turn missing');near(manualEffect.progress,.25,'explicit flip progress must remain direct')
 assert(manualEffect.paper==true,'document turn must opt into paper material')
 near(manualEffect['paper-shadow'],.35,'default paper shadow')
 near(manualEffect['paper-thickness'],.002,'default paper thickness')
 near(manualEffect['paper-translucency'],.025,'default paper translucency')
 if time>=1 and time<1.6 then
  local a=reading.parts.pages.one;local overflow=get(a.content,'height')-get(a.root,'height')
  assert(overflow>0,'reading-position test needs overflowing content')
  near(get(a.content,'y'),-overflow,'turning sheet jumped to incoming scroll position')
 end
 if time==1 then
  assert(not effect(docs,'two'),'exact first endpoint should bypass the curl shader')
  near(get(docs.parts.pages.one.root,'opacity'),1,'forward first endpoint outgoing page')
  near(get(docs.parts.pages.two.root,'opacity'),0,'forward first endpoint incoming page')
 end
 if time==1.3 then local e=assert(effect(docs,'two'),'forward midpoint missing');near(e.progress,.5,'forward turn midpoint');assert(e.corner=='bottom_right');assert(e.paper and e['paper-color']=='#ffe8dcc6','curl backside lost authored paper color') end
 if time==3.3 then local e=assert(effect(docs,'one'),'backward midpoint missing');near(e.progress,.5,'backward turn midpoint');assert(e.corner=='bottom_left') end
 if time==2.3 then local e=assert(effect(automatic,'two'),'automatic midpoint missing');near(e.progress,.5,'automatic turn midpoint') end
 if time==4.3 then local e=assert(effect(docs,'two'),'rapid latest turn missing');near(e.progress,2/27,'rapid turn did not use newest boundary') end
 if time>=1.6 and time<3 then assert(not effect(docs,'two'),'completed turn retained curl effect') end
 assert(get(instant.parts.pages.one.root,'opacity')==(time<1 and 1 or time>=3 and time<4 and 1 or 0),'default instant selection changed')
 assert(get(docs.parts.pages.one.blocks['one-title'].text,'text')=='The first\nchapter' or get(docs.parts.pages.one.blocks['one-title'].text,'text')=='The first chapter','page text is not editable text')
 return tree
end
return demo
