local M=Layercake
return M.composition{width=320,height=240,fps=60,duration_in_frames=241,inputs={
 disappear_direction=M.inputs.string{default='backwards'},
 animation=M.inputs.string{default='static'},at=M.inputs.number{default=0},duration=M.inputs.number{default=3},
 chain_count=M.inputs.number{default=4},link_size=M.inputs.number{default=28},thickness=M.inputs.number{default=4},
 seed=M.inputs.number{default=23},amount=M.inputs.number{default=1},speed=M.inputs.number{default=1},
 phase=M.inputs.number{default=0},time_offset=M.inputs.number{default=0},
 color=M.inputs.string{default='#615a50'},rust_color=M.inputs.string{default='#994722'},highlight_color=M.inputs.string{default='#d2c2a8'},
 rust=M.inputs.number{default=.7},roughness=M.inputs.number{default=.8},shine=M.inputs.number{default=.35},
 kind=M.inputs.string{default='shape'},source=M.inputs.string{default=''},moving=M.inputs.boolean{default=false},
 changing_alpha=M.inputs.boolean{default=false},
 opacity=M.inputs.number{default=1},bypass=M.inputs.boolean{default=false},
},setup=function(scene,p)
 local params={};for _,k in ipairs{'animation','disappear_direction','at','duration','chain_count','link_size','thickness','seed','amount','speed','phase','time_offset','color','rust_color','highlight_color','rust','roughness','shine'}do params[k]=p[k] end
 local group=scene:group{width=320,height=240,effects=p.bypass and{}or{M.fx.chains(params)}}
 if p.kind=='masked' then group=group.add:mask{width=190,height=240,mode='add'} end
 local opacity=p.changing_alpha and M.state.derived(function(ctx)return ctx.time>=2/60 and ctx.time<5/60 and 1 or 0 end)or p.opacity
 local x=p.moving and M.state.derived(function(ctx)return 35+ctx.time*20 end)or 50
 if p.kind=='empty' then return end
 if p.kind=='image' then group:image{x=50,y=45,width=220,height=150,src=p.source,opacity=opacity}
 elseif p.kind=='text' then group:text{x=30,y=70,width=270,height=90,text='LOCKED',font_size=56,color='#86cdb2',opacity=opacity}
 elseif p.kind=='tiny' then group:rectangle{x=159,y=119,width=1,height=1,fill='#86cdb2'}
 else
  group:rectangle{x=x,y=48,width=150,height=142,radius=20,fill='#387b91',opacity=opacity}
  group:ellipse{x=190,y=100,width=65,height=65,fill='#df9c72',opacity=opacity}
 end
end}
