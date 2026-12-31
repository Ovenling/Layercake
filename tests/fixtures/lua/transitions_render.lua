local lc=Layercake
return lc.composition{setup=function(scene)
 scene:rectangle{width=256,height=64,fill="#0000ff"}
 local fade=scene:rectangle{width=64,height=64,fill="#ff0000"}
 local slideClip=scene:clip{x=64,width=64,height=64}
 local slide=slideClip:rectangle{width=64,height=64,fill="#ff0000"}
 local root=scene:group{x=128}
 local clip=root:clip{}
 local content=clip:group{}
 content:rectangle{width=64,height=64,fill="#ff0000"}
 content:rectangle{x=40,width=8,height=64,fill="#00ff00"}
 local old=scene:rectangle{x=192,width=64,height=64,fill="#ff0000"}
 local new=scene:rectangle{x=192,width=64,height=64,fill="#00ff00"}
 return function(ctx)
  local options={duration=1,easing="linear"}
  fade:set{opacity=lc.animation.fade(ctx.time,options)}
  slide:set(lc.animation.slide(ctx.time,{duration=1,easing="linear",from_y=64,to_y=0}))
  local bounds,offset=lc.animation.wipe(ctx.time,{duration=1,easing="linear",width=64,height=64,direction="left"})
  clip:set(bounds);content:set(offset)
  local a,b=lc.animation.crossfade(ctx.time,options)
  old:set{opacity=a};new:set{opacity=b}
 end
end}
