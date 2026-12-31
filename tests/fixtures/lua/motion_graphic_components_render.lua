local M = Layercake
local components = {}

-- Typography
function components.text_on_path(w, h)
  local time=M.state.time()
  return {width=w,height=h,text='FOLLOW  •  THE  •  FLOW  •',preset='circle',radius=math.min(w,h)*.32,
   font_size=math.max(12,math.floor(math.min(w,h)*.095)),font_weight=700,
   offset=time*34,spacing=M.state.derived(function()return 1.5+1.5*math.sin(time:get()*1.25)end),
   normal_offset=0,color='#83dfbf',show_path=true,path_color='#34465a',path_width=1.5}
end

function components.word_cloud(w, h)
  local time=M.state.time()
  local labels={'Motion','Native','Shape','Flow','Ideas','Rhythm','Words','Stable','Curves','Clarity','Depth','Timing','Vector','Signal','Frames','Layers','Color','Space','Tempo','Design','Focus','Balance','Light','Scale'}
  local colors={'#83dfbf','#82b9ff','#f2cb77','#cfb0f4'}
  local words={}
  for i,value in ipairs(labels) do
   local ceiling=i<=4 and (105-i*5) or 20+(i*13)%45
   local base,amplitude,phase=ceiling*.90,ceiling*.10,(i-1)*.85
   words[i]={id=value:lower(),text=value,max_weight=ceiling,
    weight=M.state.derived(function()return base+amplitude*math.sin(time:get()*1.15+phase)end),color=colors[(i-1)%#colors+1]}
  end
  local scale=math.sqrt(w*h/(640*360))
  return {width=w,height=h,shape='cloud',words=words,min_font_size=math.max(10,math.floor(10*scale)),
   max_font_size=math.max(16,math.floor(56*scale)),padding=math.max(1.5,2*scale),max_weight=100,font_weight=700}
end

-- Scrolling
function components.credits_roll(w, h)
  return {width=math.min(w,600),height=h,start_time=.15,duration=6.7,font_size=math.max(12,math.floor(h*.046)),
   title_size=math.max(18,math.floor(h*.066)),columns=2,padding=24,role_width=w*.2,column_gap=18,
   section_spacing=38,entry_spacing=12,title_spacing=16,color='#e9f0f8',role_color='#90a6bd',
   sections={
    {id='film',title='A LITTLE MOMENT OF MOTION',entries={{id='studio',names={'OVENLING STUDIO'}}}},
    {id='creative',title='CREATIVE TEAM',entries={
     {id='direction',role='Direction',names={'Ada Rivera','Noor Ellis'}},
     {id='design',role='Design',names={'Mika Chen','Lou Morgan'}},
     {id='animation',role='Animation',names={'Jules Park','Sam Williams','Alex Bell','Robin Fox'}}}},
    {id='sound',title='SOUND & STORY',entries={{id='audio',role='Sound',names={'Casey Lane','Emery Reed'}},
     {id='story',role='Writing',names={'Taylor Hayes','Drew Jordan'}}}},
    {id='thanks',title='THANK YOU FOR WATCHING',entries={{id='audience',names={'Made with Layercake'}}}},
   }}
end

function components.ticker_strip(w, h)
  return {width=w,height=math.min(88,h),font_size=math.max(16,math.floor(h*.065)),speed=100,gap=52,icon_size=24,icon_gap=12,
   color='#f5f7fb',background_color='#202e40',items={
    {id='live',icon='radio',text='LIVE / STUDIO NOTES',color='#83dfbf'},
    {id='launch',icon='sparkles',text='NEW IDEAS IN MOTION'},
    {id='price',icon='trending-up',text='OVEN  128.40  +2.8%',color='#83dfbf'},
    {id='announcement',icon='megaphone',text='The next chapter starts with you'},
   }}
end

function components.document_pages(w, h)
  local page=M.state.derived(function(ctx) return ctx.time<3.5 and 1 or 2 end)
  local scroll=M.state.derived(function(ctx) return math.min(1,(ctx.time%3.5)/2.8) end)
  local highlight=M.state.derived(function(ctx) return ctx.time<3.5 and 'method' or 'closing' end)
  return {width=math.min(w,600),height=h,font_size=math.max(13,math.floor(h*.046)),heading_size=math.max(20,math.floor(h*.071)),
   padding=26,footer_height=20,block_spacing=18,page=page,scroll=scroll,highlight=highlight,page_transition='flip',flip_duration=.95,flip_shadow=.4,flip_thickness=.002,flip_translucency=.025,
   background_color='#243343',paper_color='#eee3cd',color='#2a3543',highlight_color='#4e947f',pages={
    {id='brief',blocks={
     {id='opening',kind='heading',text='A guide to moving ideas'},
     {id='intro',text='Every good story starts with a clear thought. A document can carry that thought through readable headings, generous paragraphs, and one carefully chosen emphasis.'},
     {id='method',text='Highlight what matters. Keep the reading width comfortable, let the text wrap naturally, and move only as quickly as the reader can follow.'},
     {id='details',text='Long passages remain complete. The viewport reveals more of the page as it scrolls, preserving every line instead of squeezing a paragraph into an unreadable box.'},
     {id='transition',text='When the first idea is complete, turn to the next page. The document keeps its structure while the presentation moves forward.'},
    }},
    {id='notes',blocks={
     {id='notes-heading',kind='heading',text='Room for the next chapter'},
     {id='notes-intro',text='Each page keeps its own text and layout. A gentle curl marks the change of page, and seeking backward returns to the same reading position.'},
     {id='notes-body',text='Use short headings to create rhythm. Give paragraphs breathing room. Choose highlights that help the audience find the sentence that carries the argument.'},
     {id='closing',text='The result is a document that belongs in a motion composition: readable, editable, and consistent at every moment.'},
     {id='signature',text='Layercake / field notes / October 2026'},
    }},
   }}
end

-- Mechanical
do
  local function clock(fn) return M.state.derived(function(ctx) return fn(ctx.time or 0) end) end
  local function clamp(x) return math.max(0,math.min(1,x)) end

  function components.split_flap_board(w, h)
    local words={'READY  007','TAKE   024','OVENLING  ','ON AIR  01'}
    local function phase(t) return t<3 and 1 or t<5 and 2 or 3 end
    return {x=w*.05,y=h*.24,width=w*.9,height=h*.48,columns=10,rows=1,
     font_family='DejaVu Sans Mono',font_weight=700,font_size=math.floor(math.min(w*.056,h*.19)),
     padding=10,gap=4,flap_thickness=3.2,shadow_strength=.72,perspective=720,cell_color='#242d3a',background_color='#111923',color='#fff2cb',hinge_color='#080e16',
     from=clock(function(t)return words[phase(t)]end),to=clock(function(t)return words[phase(t)+1]end),
     start=clock(function(t)local p=phase(t);return p==1 and .7 or p==2 and 3 or 5 end),duration=.6,stagger=.035,
     caption='STUDIO 03   /   REAL LETTERS · INDEPENDENT FLAPS'}
  end

  function components.exploded_view(w, h)
    local s=math.min(w/640,h/360)
    local function r(n,x,y,ww,hh,fill,radius) return n:rectangle{x=x*s,y=y*s,width=ww*s,height=hh*s,fill=fill,radius=(radius or 0)*s} end
    local function p(n,data,fill,stroke) return n:path{data=data,fill=fill,stroke=stroke,stroke_width=1.4,scale=s} end
    local function circle(n,x,y,d,fill) return n:ellipse{x=x*s,y=y*s,width=d*s,height=d*s,fill=fill} end
    local assembled={x=196*s,y=104*s,rotation=0}
    return {width=640*s,height=360*s,caption='FIELD RECORDER   /   FOUR AUTHORED PARTS',label_width=146*s,label_height=24*s,font_size=math.max(9,math.floor(12*s)),
     progress=clock(function(t) if t<.7 then return 0 elseif t<2.1 then return clamp((t-.7)/1.4) elseif t<4.6 then return 1 else return 1-clamp((t-4.6)/1.5) end end),
     parts={
      {id='chassis',width=164*s,height=108*s,assembled=assembled,exploded={x=120*s,y=208*s,rotation=-5},label='01  Aluminum chassis',label_x=451*s,label_y=253*s,content=function(n)
        p(n,'M 14 0 L 150 0 Q 164 0 164 14 L 164 94 Q 164 108 150 108 L 14 108 Q 0 108 0 94 L 0 14 Q 0 0 14 0 Z','#738499','#a3b2c4')
        p(n,'M 17 10 L 147 10 Q 154 10 154 17 L 154 91 Q 154 98 147 98 L 17 98 Q 10 98 10 91 L 10 17 Q 10 10 17 10 Z','#243243')
        for _,x in ipairs{8,152} do for _,y in ipairs{8,96} do circle(n,x,y,4,'#c3cfdb') end end
        for j=1,5 do r(n,47+j*10,101,5,3,'#111923',1) end
       end},
      {id='logic',width=152*s,height=94*s,assembled={x=202*s,y=111*s},exploded={x=177*s,y=138*s,rotation=-5},label='02  Logic + radio',label_x=451*s,label_y=183*s,content=function(n)
        p(n,'M 0 8 L 8 0 L 142 0 L 152 10 L 152 83 L 141 94 L 10 94 L 0 84 Z','#1b6f64','#7dc5a0')
        for j=1,8 do local x=14+j*13;p(n,('M %d 8 L %d 25 L %d 38 M %d 86 L %d 70 L %d 58'):format(x,x,x+7,x,x,x-5),'#00000000','#5b9c76') end
        r(n,55,28,43,40,'#182b36',4);r(n,61,34,31,28,'#283b48',2)
        for j=1,7 do r(n,51,28+j*4,4,2,'#dbbe73');r(n,98,28+j*4,4,2,'#dbbe73') end
        r(n,112,12,27,17,'#b9c6d2',3);circle(n,16,51,17,'#cab170')
       end},
      {id='power',width=104*s,height=56*s,assembled={x=225*s,y=133*s},exploded={x=233*s,y=87*s,rotation=-5},label='03  Rechargeable cell',label_x=451*s,label_y=116*s,content=function(n)
        r(n,0,0,100,56,'#d6a45d',6);r(n,5,5,90,46,'#e4bc78',3);r(n,100,17,4,22,'#b0becd',1)
        r(n,12,13,40,3,'#805c30',1);r(n,12,21,28,3,'#805c30',1)
        p(n,'M 76 12 L 65 29 L 74 29 L 66 44 L 86 24 L 76 24 Z','#936832')
       end},
      {id='face',width=164*s,height=108*s,assembled=assembled,exploded={x=275*s,y=12*s,rotation=-5},label='04  Display + controls',label_x=451*s,label_y=40*s,content=function(n)
        p(n,'M 14 0 L 150 0 Q 164 0 164 14 L 164 94 Q 164 108 150 108 L 14 108 Q 0 108 0 94 L 0 14 Q 0 0 14 0 Z','#263a50','#7594ae')
        r(n,12,13,90,64,'#101d2b',7);r(n,18,19,78,52,'#1c484b',4)
        for j=1,12 do local hh=8+(j*17%30);r(n,20+j*5,45-hh/2,2,hh,'#9dddc5',1) end
        circle(n,116,22,33,'#101d2b');circle(n,121,27,23,'#c0cbd6');r(n,132,29,2,7,'#526577',1)
        circle(n,119,68,12,'#ed8c76');circle(n,140,68,12,'#6a8197')
        for j=1,7 do r(n,18+j*10,88,6,3,'#728da4',1) end
       end},
     }}
  end
end

return require('component_render') {
  components=components,
  frames=210, default='text_on_path',
}
