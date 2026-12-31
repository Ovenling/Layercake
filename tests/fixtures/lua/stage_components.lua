local M=Layercake
local C=M.components.with_theme{font_family='DejaVu Sans',background='#101c2a'}
local function prop(n,k)return n:_property_value(k)end
local function near(a,b)return math.abs(a-b)<.001 end
local calendar,animated={},{ }
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 for _,name in ipairs{'film_countdown','award_rosette','flip_calendar'}do assert(type(C[name])=='function',name..' stage component missing')end
 local film=C.film_countdown(scene,{x=800,value=5,progress=0})
 assert(prop(film.parts.number,'text')=='5' and prop(film.parts.wipe,'data')=='','film leader needs readable count and zero wipe')
 film:set_state{value=3,progress=.5};assert(prop(film.parts.number,'text')=='3' and prop(film.parts.wipe,'data')~='','film wipe must grow')
 local award=C.award_rosette(scene,{x=800,progress=0,label='1ST'})
 assert(prop(award.parts.medal,'opacity')==0,'rosette starts hidden')
 award:set_state{progress=1};assert(prop(award.parts.medal,'scale')==1 and prop(award.parts.label,'text')=='1ST','rosette reveal endpoint')
 assert(not pcall(function()award:set_state{pleats=7}end))
 calendar=C.flip_calendar(scene,{width=280,height=300,from_day=21,to_day=22,month='OCTOBER',progress=0})
 local p=calendar.parts
 assert(p.day.type=='Path' and p.old_day.type=='Path','both calendar dates must use identical shaped ink geometry instead of different text line boxes')
 local body=p.body.props
 local size=math.floor(body.height*.62)
 for _,record in ipairs{{node=p.day,value='22'},{node=p.old_day,value='21'}}do
  local shape=M.text.shapes(record.value,{font_family='DejaVu Sans',font_size=size,font_weight=700})
  local ink=shape.ink_bounds
  assert(near(prop(record.node,'x')+ink.x+ink.width/2,body.x+body.width/2),'calendar date ink must center horizontally')
  assert(near(prop(record.node,'y')+ink.y+ink.height/2,body.y+body.height/2),'calendar date ink must center vertically in the paper region')
  assert(near(prop(record.node,'data'):length(),shape.path:length()),'old and new dates must use the same font size and weight')
 end
 local order={};for i,node in ipairs(p.clip.children)do order[node]=i end
 assert(order[p.page]>order[p.header] and order[p.page]>order[p.month] and order[p.page]>order[p.rings[2]],'turning leaf must render in front of header and rings')
 local settled=prop(p.face,'data'):length();calendar:set_state{progress=.35}
 assert(prop(p.face,'data'):length()~=settled,'calendar leaf must project about its hinge')
 calendar:set_state{progress=.8};assert(prop(p.page,'y')<0,'turned leaf must detach and depart upward rather than remain behind header')
 calendar:set_state{progress=1};assert(prop(p.page,'opacity')==0 and prop(p.shade,'opacity')==0,'completed calendar leaves no blank page or shadow')
 local target=prop(p.day,'data'):length()
 for _,patch in ipairs{{from_day=32},{to_day=0},{progress=0/0},{progress=1.1},{width=900}}do
  assert(not pcall(function()calendar:set_state(patch)end),'invalid calendar state must fail')
  assert(prop(p.page,'opacity')==0 and near(prop(p.day,'data'):length(),target),'invalid calendar patch must roll back')
 end
 calendar:set_state{progress=0};assert(prop(p.page,'y')==0 and prop(p.page,'opacity')==1,'calendar must reverse to exact attached state')
 calendar:set_state{from_day=1,to_day=31,progress=0}
 for _,record in ipairs{{node=p.day,value='31'},{node=p.old_day,value='1'}}do
  local shape=M.text.shapes(record.value,{font_family='DejaVu Sans',font_size=size,font_weight=700});local ink=shape.ink_bounds
  assert(near(prop(record.node,'x')+ink.x+ink.width/2,body.x+body.width/2) and near(prop(record.node,'y')+ink.y+ink.height/2,body.y+body.height/2),'single and double digit ink must remain centered after date patches')
 end
 for _,c in ipairs{film,award}do assert(not pcall(function()c:set_state{width=999}end),'layout is fixed')end
 for _,args in ipairs{{name='film_countdown',duration=0},{name='flip_calendar',from_day=32},{name='award_rosette',pleats=2}}do
  local before=#scene.children;assert(not pcall(function()C[args.name](scene,args)end));assert(#scene.children==before,'invalid constructor must not leave stray nodes')
 end
 local progress=M.state.derived(function(ctx)return math.max(0,math.min(1,ctx.time/4))end)
 for _,name in ipairs{'film_countdown','award_rosette','flip_calendar'}do animated[#animated+1]=C[name](scene,{x=M.state.time()*2+1000,y=0,opacity=.75,progress=progress})end
end}
local original=demo.render
function demo.render(frame,props,format)
 local tree=original(frame,props,format);local time=frame/(format.fps or 30)
 for _,c in ipairs(animated)do assert(near(c.root.props.x,1000+time*2) and c.root.props.opacity==.75,'stage root remains reactive')end
 return tree
end
return demo
