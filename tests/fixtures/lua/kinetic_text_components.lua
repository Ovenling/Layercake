local M,C=Layercake --[[@as Layercake.FixtureApi]],Layercake.components
local function prop(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b,message)assert(type(a)=='number' and math.abs(a-b)<1e-4,message or tostring(a)..' ~= '..tostring(b))end
local function reject(scene,fn,message)local count=#scene.children;local ok=pcall(fn);assert(not ok,message);assert(#scene.children==count,message..' leaked a native root')end
local function geometry(node)
 local data=prop(node,'data');local b=data:bounds();return{b.x,b.y,b.width,b.height,data:length(),prop(node,'x'),prop(node,'scale_x')}
end
local function equal(a,b)for i=1,#a do near(a[i],b[i],'seeded substitutions must be identical')end end
local function find(node,name)if node.props and node.props['layer-id']==name then return node end;for _,child in ipairs(node.children or{})do local v=find(child,name);if v then return v end end end
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 assert(type(C.typewriter_text)=='function','missing typewriter_text builder')
 local reviewFailures={}
 local function review(name,fn)local ok,err=pcall(fn);if not ok then reviewFailures[#reviewFailures+1]=name..': '..tostring(err)end end
 review('required Arabic ligature',function()
  local font={font_family='DejaVu Sans',font_size=72,font_weight=500}
  local ligature=M.text.shapes('لا',font);local whole=ligature.path:bounds()
  assert(ligature.font_family=='DejaVu Sans' and #ligature.glyphs==2,'Arabic qualification requires the supporting DejaVu Sans font and two graphemes')
  assert(ligature.width<M.text.shapes('ل',font).width+M.text.shapes('ا',font).width,'Arabic fixture must exercise required Lam-Alef shaping')
  for _,g in ipairs(ligature.glyphs)do
   local ink=g.path:bounds();local left,right=g.x+ink.x,g.x+ink.x+ink.width
   assert(left>=g.x-1e-6 and right<=g.x+g.width+1e-6,('split ligature ink [%.6f,%.6f] escaped logical cell [%.6f,%.6f]'):format(left,right,g.x,g.x+g.width))
   assert(ink.width>0 and ink.width<whole.width,'each split required ligature must own a proper nonempty part')
  end
  local writer=C.typewriter_text(scene,{text='لا',font_family=font.font_family,font_size=72,font_weight=500,progress=0,blink=false,x=700})
  assert(#writer.parts.glyphs==2)
  for _,part in ipairs(writer.parts.glyphs)do near(prop(part.root,'opacity'),0,'progress zero must paint no Arabic glyph')end
  writer:set_state{progress=.5};near(prop(writer.parts.glyphs[1].root,'opacity'),1);near(prop(writer.parts.glyphs[2].root,'opacity'),0)
  local first=writer.parts.glyphs[1].root;assert(prop(first,'data'):bounds().width<whole.width,'half reveal must not paint the whole required ligature')
  near(prop(writer.parts.caret,'x'),ligature.glyphs[1].cursor_end)
  writer:set_state{progress=1}
  assert(type(writer.parts.lines[1].full)=='table','completed Arabic lines need a retained original outline to avoid split AA seams')
  near(prop(writer.parts.lines[1].full,'opacity'),1)
  for _,part in ipairs(writer.parts.glyphs)do near(prop(part.root,'opacity'),0,'completed whole-line paint must not duplicate grapheme paint')end
  local paths={};for i,part in ipairs(writer.parts.glyphs)do paths[i]=prop(part.root,'data'):transformed{x=prop(part.root,'x'),y=prop(part.root,'y')}end
  local joined=paths[1]:united(paths[2]);local outside=paths[1]:subtracted(paths[1]:subtracted(paths[2]))
  near(outside:length(),0,'settled split-ligature parts must not overlap')
  local samples=0
  for row=0,31 do for column=0,31 do
   local x,y=whole.x+(column+.5)*whole.width/32,whole.y+(row+.5)*whole.height/32
   local original=ligature.path:contains_rect(x,y,.001,.001)
   assert(joined:contains_rect(x,y,.001,.001)==original,'settled grapheme union must reproduce the complete original Arabic ligature')
   if original then samples=samples+1 end
  end end
  assert(samples>100,'Arabic union qualification must sample meaningful filled ink')
  for _,text in ipairs{'XلاY','لا لا'}do
   local shape=M.text.shapes(text,font);local combined=M.path()
   for _,g in ipairs(shape.glyphs)do combined=combined:united(g.path:transformed{x=g.x})end
   local b=shape.path:bounds()
   for row=0,31 do for column=0,31 do
    local x,y=b.x+(column+.5)*b.width/32,b.y+(row+.5)*b.height/32
    assert(combined:contains_rect(x,y,.001,.001)==shape.path:contains_rect(x,y,.001,.001),'RTL split bounds must reconstruct Arabic at nonzero positions and beside Latin text')
   end end
  end
 end)
 local paints={
  {'typewriter_text','color'}, {'typewriter_text','caret_color'},
  {'scramble_text','color'}, {'scramble_text','scramble_color'},
  {'text_highlighter','color'}, {'text_highlighter','highlight_color'},
  {'text_highlighter','range'}, {'text_cylinder','color'}, {'text_cylinder','line'},
 }
 for _,paint in ipairs(paints)do
  local name,key=paint[1],paint[2]
  local function opts(value)
   local o={x=700,text='AB'}
   if name=='text_highlighter' then o.ranges={{id='mark',from=1,to=2,color=key=='range' and value or key~='highlight_color' and '#4488cc' or nil}}end
   if name=='text_cylinder' then o.lines={{id='line',text='AB',color=key=='line' and value or key~='color' and '#4488cc' or nil}}end
   if name=='scramble_text' and key=='scramble_color' then o.progress=0 end
   if key~='range' and key~='line' then o[key]=value end;return o
  end
  review(name..' '..key..' constructor color',function()reject(scene,function()C[name](scene,opts('not-a-color'))end,'invalid nonempty color must fail before attachment')end)
  review(name..' '..key..' patch rollback',function()
   local c=C[name](scene,opts('#4488cc'));local part=key=='caret_color' and c.parts.caret or key=='range' and c.parts.ranges[1].band or key=='highlight_color' and c.parts.ranges[1].band or c.parts.glyphs[1].root
   if key=='color' and name~='text_cylinder' then part=c.parts.lines[1].full end
   assert(prop(part,'opacity')>0,'color rollback must qualify the currently visible paint')
   local before=prop(part,'fill');local handle=part
   local patch=opts('not-a-color');patch.x=nil;patch.text=nil
   reject(scene,function()c:set_state(patch)end,'invalid color patch must reject')
   assert(part==handle and prop(part,'fill')==before,'rejected color patch must preserve actual paint and retained handles')
   local good=opts('#bb7733');good.x=nil;good.text=nil;c:set_state(good)
   assert(prop(part,'fill')==M.text._math_color('#bb7733'),'accepted colors must publish canonical native paint')
  end)
 end
 for _,themeKey in ipairs{'foreground','accent','info','success'}do
  review('invalid theme '..themeKey,function()
   local themed=C.with_theme{[themeKey]='not-a-color'}
   reject(scene,function()themed[themeKey=='foreground' and 'typewriter_text' or 'text_cylinder'](scene,{x=700})end,'invalid default theme color must fail before attachment')
  end)
 end
 assert(#reviewFailures==0,table.concat(reviewFailures,'; '))
 local font={font_size=30,font_weight=500,font_family='DejaVu Sans'}
 local shaped=M.text.shapes('Aé',font);local second=M.text.shapes('B👩‍👩‍👦',font)
 local writer=C.typewriter_text(scene,{text='Aé\nB👩‍👩‍👦',width=300,height=160,padding=10,font_size=30,font_weight=500,font_family=font.font_family,line_height=50,progress=2/5,blink=false,x=700})
 assert(#writer.parts.glyphs==5,'combining accents, emoji ZWJ and newlines need logical grapheme slots')
 assert(#writer.parts.lines==2,'authored newline must create a second shaped line')
 near(prop(writer.parts.caret,'x'),shaped.glyphs[2].cursor_end,'caret must use actual cursor advance')
 near(prop(writer.parts.caret,'y'),0)
 writer:set_state{progress=3/5};near(prop(writer.parts.caret,'x'),second.glyphs[1].cursor_start);near(prop(writer.parts.caret,'y'),50,'newline caret must move onto the next line')
 writer:set_state{progress=4/5};near(prop(writer.parts.caret,'x'),second.glyphs[1].cursor_end)
 local handle=writer.parts.glyphs[1].root;local previous=prop(writer.parts.caret,'x')
 reject(scene,function()writer:set_state{progress=2}end,'invalid progress patch');near(prop(writer.parts.caret,'x'),previous)
 reject(scene,function()writer:set_state{text='replacement'}end,'fixed shaped text');assert(handle==writer.parts.glyphs[1].root)
 local rtlShape=M.text.shapes('אב',font)
 assert(rtlShape.glyphs[1].cursor_start>rtlShape.glyphs[1].cursor_end,'native RTL fixture must exercise decreasing cursor positions')
 local rtl=C.typewriter_text(scene,{text='אב',font_size=30,font_weight=500,font_family=font.font_family,progress=0,blink=false,x=700})
 near(prop(rtl.parts.caret,'x'),rtlShape.glyphs[1].cursor_start,'RTL initial caret belongs at logical start')
 rtl:set_state{progress=.5};near(prop(rtl.parts.caret,'x'),rtlShape.glyphs[1].cursor_end,'RTL caret must move left after first grapheme')
 local wrapped=C.typewriter_text(scene,{text='AA BB',font_size=30,font_family='DejaVu Sans Mono',width=95,height=160,padding=10,line_height=44,x=700})
 assert(#wrapped.parts.lines==2 and #wrapped.parts.glyphs==5,'soft wrap must preserve spaces and logical indices')
 local sc={text='CODE',font_size=36,font_family='DejaVu Sans Mono',seed='fixture',rate=12,progress=0,x=700}
 local a=C.scramble_text(scene,sc);local b=C.scramble_text(scene,sc)
 for i=1,4 do b.parts.glyphs[i].root:set{name='kinetic-scramble-b-'..i}end
 local twin=C.scramble_text(scene,sc);for i=1,4 do twin.parts.glyphs[i].root:set{name='kinetic-scramble-a-'..i}end
 for i=1,4 do equal(geometry(a.parts.glyphs[i].root),geometry(b.parts.glyphs[i].root))end
 local empty=C.typewriter_text(scene,{text='',x=700});assert(#empty.parts.glyphs==0,'empty strings must not invent glyphs')
 local scrolling=C.typewriter_text(scene,{text='A\nB\nC',height=70,padding=10,font_size=30,line_height=50,blink=false,x=700})
 assert(prop(scrolling.parts.content,'y')<0,'caret must scroll into an overflowing viewport')
 assert(prop(scrolling.parts.caret,'y')+prop(scrolling.parts.content,'y')>=0 and prop(scrolling.parts.caret,'y')+prop(scrolling.parts.content,'y')+prop(scrolling.parts.caret,'height')<=50+1e-5,'automatic scrolling must preserve the whole caret')
 local final=M.text.shapes('CODE',{font_size=36,font_family=sc.font_family,font_weight=500})
 a:set_state{progress=1};near(prop(a.parts.lines[1].full,'opacity'),1,'settled scramble must use the whole native line');for i=1,4 do near(prop(a.parts.glyphs[i].root,'data'):length(),final.glyphs[i].path:length(),'settled paths must equal shaped target glyphs')end
 reject(scene,function()a:set_state{seed={}}end,'invalid scramble seed')
 local high=C.text_highlighter(scene,{text='AB\nCD',font_size=30,font_family='DejaVu Sans Mono',font_weight=500,line_height=50,padding=10,ranges={{id='mark',from=2,to=4,progress=.5}},x=700})
 near(prop(high.parts.lines[1].full,'opacity'),1,'highlighter text must paint original full-line outlines')
 local band=high.parts.by_id.mark.band;local bound=prop(band,'data'):bounds()
 assert(bound.height<50 and bound.width>0,'half of equal B/newline/C advances must highlight only B')
 high:set_state{ranges={{id='mark',from=2,to=4,progress=1}}};assert(prop(band,'data'):bounds().height>50,'full range must cross both authored lines')
 local order={};for i,n in ipairs(high.parts.content.children)do order[n]=i end
 assert(order[high.parts.bands]<order[high.parts.text],'native marker layer must paint behind all glyphs')
 high:set_state{ranges={{id='mark',from=2,to=4,progress=0}}};near(prop(band,'data'):length(),0)
 reject(scene,function()high:set_state{ranges={{id='mark',from=0,to=4}}}end,'invalid range patch');near(prop(band,'data'):length(),0)
 local cyl=C.text_cylinder(scene,{width=300,height=200,padding=10,font_size=40,min_font_size=12,radius=80,perspective=400,repeat_count=1,lines={{id='one',text='A'}},rotation=0,x=700})
 local glyph=cyl.parts.by_id['one:1:1'].root
 near(prop(glyph,'scale_x'),1.25);near(prop(glyph,'scale_y'),1.25);near(prop(glyph,'z_index'),80)
 cyl:set_state{rotation=60};near(prop(glyph,'scale_x'),.5*400/360);near(prop(glyph,'scale_y'),400/360);near(prop(glyph,'z_index'),40)
 cyl:set_state{rotation=180};near(prop(glyph,'opacity'),0,'back faces must be hidden')
 cyl:set_state{rotation=360};near(prop(glyph,'scale_x'),1.25)
 local markedCylinder=C.text_cylinder(scene,{width=260,height=90,padding=10,font_size=48,min_font_size=8,radius=65,perspective=260,repeat_count=1,gap=0,lines={{id='marks',text='Â̇̈́'}},x=700})
 for _,rotation in ipairs{0,30,60,90,120,180,240,300,360}do
  markedCylinder:set_state{rotation=rotation}
  for _,part in ipairs(markedCylinder.parts.glyphs)do local n=part.root
   if prop(n,'opacity')>0 then
    local b=prop(n,'data'):bounds();local x,y,sx,sy=prop(n,'x'),prop(n,'y'),prop(n,'scale_x'),prop(n,'scale_y')
    assert(x+b.x*sx>=10-1e-5 and x+(b.x+b.width)*sx<=250+1e-5 and y+b.y*sy>=10-1e-5 and y+(b.y+b.height)*sy<=80+1e-5,'full combining-mark ink must fit the cylinder at every front-facing angle')
   end
  end
 end
 reject(scene,function()cyl:set_state{lines={{id='one',text='B'}}}end,'cylinder text topology');near(prop(glyph,'scale_x'),1.25)
 for _,fn in ipairs{
  function()C.typewriter_text(scene,{progress=-1})end,
  function()C.typewriter_text(scene,{font_size=2.5})end,
  function()C.typewriter_text(scene,{height=20,font_size=40})end,
  function()C.typewriter_text(scene,{text='bad',wrap='unknown'})end,
  function()C.scramble_text(scene,{alphabet=''})end,
  function()C.scramble_text(scene,{rate=-1})end,
  function()C.text_highlighter(scene,{text='A',ranges={{id='x',from=1,to=2}}})end,
  function()C.text_highlighter(scene,{text='A',ranges={{id='x',from=1,to=1},{id='x',from=1,to=1}}})end,
  function()C.text_cylinder(scene,{perspective=1})end,
  function()C.text_cylinder(scene,{lines={{id='a',text='A\nB'}}})end,
 }do reject(scene,fn,'invalid kinetic typography constructor')end
 -- Reactive root transform/fade must remain ordinary native wrapper behavior.
 local clock=M.state.derived(function(ctx)return math.min(1,ctx.time/7)end)
 local arabic=C.typewriter_text(scene,{name='kinetic-arabic-ligature',text='لا',font_family='DejaVu Sans',font_size=72,font_weight=500,width=120,height=140,padding=16,x=170,y=200,progress=clock,blink=false})
 for i,g in ipairs(arabic.parts.glyphs)do g.root:set{name='kinetic-arabic-'..i}end
 arabic.parts.lines[1].full:set{name='kinetic-arabic-full'}
 local moving=C.typewriter_text(scene,{name='kinetic-moving',text='SEEK',width=300,height=120,font_size=40,padding=10,progress=clock,blink=false,x=M.state.time()*10,opacity=.5+M.state.time()*.05})
 for i,g in ipairs(moving.parts.glyphs)do g.root:set{name='kinetic-reveal-'..i}end
 moving.parts.caret:set{name='kinetic-caret'};moving.parts.lines[1].full:set{name='kinetic-reveal-full'}
 local rotating=C.text_cylinder(scene,{x=310,width=320,height=240,font_size=40,radius=90,perspective=450,repeat_count=1,lines={{id='rotor',text='A'}},rotation=M.state.time()*60})
 rotating.parts.by_id['rotor:1:1'].root:set{name='kinetic-rotor'}
 for _,name in ipairs{'typewriter_text','scramble_text','text_highlighter','text_cylinder'}do C[name](scene,{x=700})end
end}
local render=demo.render
function demo.render(frame,props,format)
 local tree=render(frame,props,format);local time=frame/(format.fps or 30)
 local wrapper=find(tree,'kinetic-moving').props;near(wrapper.x,time*10);near(wrapper.opacity,.5+time*.05)
 for i=1,4 do
  local a,b=find(tree,'kinetic-scramble-a-'..i).props,find(tree,'kinetic-scramble-b-'..i).props
  near(a.data:length(),b.data:length(),'same-seed scrambles must match at every requested time')
  for j=0,8 do local p,q=a.data:sample(j/8),b.data:sample(j/8);near(p.x,q.x);near(p.y,q.y)end
  near(a.x,b.x);near(a.y,b.y);near(a['scale-x'],b['scale-x'])
 end
 local count=math.floor(math.min(1,time/7)*4+1e-9)
 for i=1,4 do near(find(tree,'kinetic-reveal-'..i).props.opacity,i<=count and count<4 and 1 or 0,'reveals must depend on absolute requested time')end
 near(find(tree,'kinetic-reveal-full').props.opacity,count==4 and 1 or 0,'completed reveal must paint its original line once')
 local arabicCount=math.floor(math.min(1,time/7)*2+1e-9)
 for i=1,2 do near(find(tree,'kinetic-arabic-'..i).props.opacity,i<=arabicCount and arabicCount<2 and 1 or 0,'required Arabic ligature reveal must follow logical progress')end
 near(find(tree,'kinetic-arabic-full').props.opacity,arabicCount==2 and 1 or 0,'completed Arabic line must use its retained unsplit outline')
 local rotor=find(tree,'kinetic-rotor').props;local cosine=math.cos(math.rad(time*60))
 near(rotor['scale-x'],math.max(0,cosine)*450/(450-90*cosine));near(rotor.opacity,cosine<=1e-6 and 0 or .3+.7*cosine)
 return tree
end
return demo
