return Layercake.composition{
  width=320, height=96, fps=30, duration_in_frames=3, incremental=true,
  setup=function(scene)
    local clip=scene:clip{x=16,y=8,width=80,height=80}
    local box=clip:rectangle{y=16,width=32,height=32,fill="white"}
    clip:rich_text{x=16,y=52,width=36,height=20,font_size=12,text="test"}

    -- The rectangle fits, but its stroke reaches past the clip's right edge.
    local stroke=scene:clip{x=120,y=8,width=80,height=80}
    stroke:rectangle{x=20,y=20,width=52,height=30,fill="white",stroke="white",stroke_width=24}

    local rounded=scene:mask{x=224,y=8,width=80,height=80,shape="Rectangle",radius=40}
    rounded:rectangle{x=5,y=5,width=28,height=28,fill="white"}
    return function(ctx)
      box:set{x=ctx.frame==1 and 64 or 16}
    end
  end
}
