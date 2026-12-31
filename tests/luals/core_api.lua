local intro = {
    name = 'Intro',
    duration = 2,
    build = function(stage)
        local group = stage.add:group {
            children = {Layercake.add:text {ref = 'label', text = 'Hello'}},
        }
        local label = group.children.label
        label:set {text = 'Later'}
        group:set(Layercake.animation.slide(0))
        group:set(Layercake.animation.shake(0))
        group:set(Layercake.path():sample(0))
        local bounds, offset = Layercake.animation.wipe(0, {width = 320, height = 200})
        group:set(bounds):set(offset)
        local alpha = Layercake.state.tween(0, 1, Layercake.seconds(1))
        local value = Layercake.state(3)
        local coordinates = Layercake.state {5, 10}
        local sampled_coordinate = coordinates[1]:get()
        local derived = Layercake.state.derived(function(ctx) return ctx.time + value:get() end)
        local mapped = derived:map(function(number) return number + 1 end)
        local sampled_number = mapped:get()
        local reveal = Layercake.fx.focus_reveal {progress = alpha}
        local second_reveal = Layercake.fx.focus_reveal {progress = mapped}
        local visible = Layercake.state(true)
        visible {false, at = Layercake.seconds(.1)}
        stage:motion {style = Layercake.motion.entrance.slide {x = 40}}
        stage:motion {style = Layercake.motion.entrance.slide {x = 'bad'}} -- diagnostic
        stage.add:group {x = true} -- diagnostic
        local palette = Layercake.state {position = {12, 30}, active = true}
        stage.add:group {x = palette.position[1], visible = palette.active}
        local viewport = stage.add.three_d:scene {width = 320, height = 200}
        viewport.add.three_d:camera {fov = 'bad'} -- diagnostic
        local camera = viewport.add.three_d:camera {position = {0, 0, 100}, look_at = {x = 0, y = 0, z = 0}}
        local particles = stage.add:particles {width = 320, height = 200, style = Layercake.particles.dust {}}
        local emitter_particles = stage:particle_emitter {seed = 'dust', rotation = {0, 360}, opacity = {.25, 1}}
        return function(ctx) group:set {opacity = alpha} end
    end,
}
local edit = Layercake.edit {fps = 30, scenes = {intro}}
edit:move(intro, 1):composition()
edit.cue_markers(30)
edit.prepare_audio({fps = 30, width = 320, height = 200}, {})
Layercake.utils.slice({1, 2}, 0, false)
local unknown_edit = Layercake.editt {} -- diagnostic
local invalid_edit = Layercake.edit {fps = 'bad', scenes = {intro}} -- diagnostic
return edit
