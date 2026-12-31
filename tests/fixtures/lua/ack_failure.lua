local lc = Layercake
local function branch(fail)
    return lc.composition {incremental = true, setup = function(scene)
        local child = scene:rectangle {x=0, y=2, width=10, height=10, fill='#ff0000'}
        local requested, once = -1, true
        ---@cast scene Layercake.FixtureScene
        local acknowledge = scene._layercake_ack
        -- Inject budget exhaustion after the private journal has cleared keys.
        -- In the two-branch case, the first branch has already acknowledged too.
        scene._layercake_ack = function(revision)
            acknowledge(revision)
            if fail and once and requested == 1 then
                once = false
                while true do end
            end
        end
        return function(ctx)
            requested = ctx.frame
            child:set {x=ctx.frame}
        end
    end}
end
local first, second = branch(false), branch(true)
return {render = function(frame, props, format)
    local children = {}
    if props.partial then children[#children+1] = first.render(frame, props, format) end
    children[#children+1] = second.render(frame, props, format)
    return {type='Scene', children=children}
end}
