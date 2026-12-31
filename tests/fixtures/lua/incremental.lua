local lc=Layercake
local mode
local nested=lc.composition{incremental=true,inputs={mode=lc.inputs.string{default='basic'},ordinary=lc.inputs.boolean{default=false}},setup=function(scene,inputs)
 mode=inputs.mode
 local group=scene:group{name='same'}
 if mode=='particles' then
  local options={seed='pool',rate=30,lifetime=.07,capacity=2,colors={'red','blue'},
    x=10,y=20,speed=120,direction=15,spin=180,end_scale=.2,fade_in=0,fade_out=0}
  local first=group:particle_emitter(options)
  local second=group:particle_emitter(options)
  assert(first~=second and first.children[1]~=second.children[1])
  local seq=scene:sequence{start=2/60,duration=10/60}
  seq:particle_emitter{rate=1,duration=.01,lifetime=.1,capacity=1,fade_in=0,fade_out=0}
  return function(ctx)
   first:show(ctx.frame~=12)
   second:set{x=ctx.frame*2}
  end
 end
 if mode=='manual-particles' then
  local emitter=lc.particles.particle_emitter{seed='manual',rate=60,lifetime=.03,
    capacity=1,colors={'red','blue','green'},spin=90,fade_in=0,fade_out=0}
  local slot=group:group{}
  slot:ellipse{width=8,height=8}
  return function(ctx) emitter:update(ctx.time,{slot}) end
 end
 local count=(mode=='stable' or mode=='burst') and 3334 or 4
 for i=1,count do group:text{text='ff',x=i,y=12,width=20,height=20,id='same',font_size=13,font_family='IBM Plex Mono',font_weight=500,font_style='normal',letter_spacing=0,wrap='none',color='#ece8e1',opacity=0} end
 if mode=='reactive' then group.children[1]:set{y=lc.state.derived(function(ctx)return ctx.frame*2 end)} end
 if mode=='scalar' then group.children[1]:set{
  color=lc.state.derived(function(ctx)return ctx.frame<1 and '#112233' or '#ff0000' end),
  opacity=lc.state.derived(function(ctx)return ctx.frame<1 and .2 or .9 end)} end
 local alias={1,2,3}
 local shader
 if mode=='alias' then shader=scene:shader{source=lc.bg.ink_weather{},uniforms={blue=alias}};alias[1]=99 end
 if mode=='shader' then shader=scene:shader{source=lc.bg.ink_weather{}} end
 if mode=='layout' then group:layout('stack',{auto=true,direction='row',width=300,height=30}) end
 local path
 if mode=='path' then path=lc.path():move_to(0,0):line_to(10,10);group:path{data=path,width=30,height=30} end
 local code
 local ownedDescriptor
 if mode=='code' then code=group:code{code='local x=1\nreturn x',language='lua'} end
 return function(ctx)
  group:set{x=ctx.frame}
  if mode=='journal-read' then
   if ctx.frame==1 then
    for i=#group.children,1,-1 do group.children[i]:set{color='#4488ff'} end
    ownedDescriptor=scene._layercake_delta(0)
    for i=2,#ownedDescriptor.changes do
     assert(ownedDescriptor.changes[i-1].identity<ownedDescriptor.changes[i].identity,
            'Owned Lua descriptors changed identity ordering')
    end
   elseif ctx.frame==2 then group.children[1]:set{opacity=.6}
   elseif ctx.frame==3 then
    assert(ownedDescriptor.changes[#ownedDescriptor.changes].properties[1]=='color',
           'Native buffer reuse mutated an owned Lua descriptor')
   end
  end
  if mode=='scalar' and ctx.frame>=1 then
   local paint={color='#4488ff',opacity=.6}
   if inputs.ordinary then setmetatable(paint,{}) end
   if ctx.frame==1 then group.children[1]:set(paint) end
  end
  if mode=='burst' then
   for _,word in ipairs(group.children) do word:set{color=ctx.frame%2==0 and '#ece8e1' or '#4488ff'} end
   return
  end
  if mode=='stable' then return end
  if mode=='error' and ctx.frame==5 then group:set{y=5};error('intentional frame error') end
  if mode=='hidden' then group:show(ctx.frame<10) end
  if mode=='basic' or mode=='mixed' then
   group.children[1]:set{x=ctx.frame};group.children[1]:set{x=ctx.frame}
   if ctx.frame==3 then group.children[2]:unset('font_size') else group.children[2]:set{font_size=13} end
   if ctx.frame==20 and #group.children==4 then group:text{text='late',width=20,height=20} end
  end
  if mode=='shader' then shader:set_params{speed=ctx.time} end
  if mode=='selector' then group.children[1]:set{selector=ctx.frame,selector_start=0,selector_end=2,animate_background_color='#ff0000'} end
  if mode=='path' then path:line_to(ctx.frame,20) end
  if code then code:set{code=ctx.frame<10 and 'local x=1\nreturn x' or 'return 2'} end
 end
end}
return {render=function(f,props,composition)
 props.mode=props.mode or 'basic'
 if props.mode=='snapshot' then
  local paint=f==0 and {fill='#ffffff',height=10,rotation=5,width=20,x=1}
                    or {height=10,opacity=.5,width=30,y=4}
  return {type='Scene',children={{type='Rectangle',props=paint}}}
 end
 local tree=nested.render(f,props,composition)
 if mode=='mixed' or mode=='placement' then
  if mode=='placement' and f>=10 then return {type='Scene',children={tree,{type='Rectangle',props={width=10,height=10,x=f}}}} end
  return {type='Scene',children={{type='Rectangle',props={width=10,height=10,x=f}},tree}}
 end
 return tree
end,prepare_audio=function(composition,props)nested.prepare_audio(composition,props)end}
