return Layercake.composition {
    setup = function(scene)
        local world = scene.add.three_d:scene {width=640, height=480, background='#172034'}
        world.add.three_d:camera {position={280,180,420}, look_at={0,0,0}}
        world.add.three_d:light {rotation={-35,-30,0}, intensity=1.5, ambient='#505050'}
        local model = world.add.three_d:model {src='scene3d_model.obj'}
        return function(ctx)
            model:set {rotation={0,ctx.time*45,0}}
        end
    end,
}
