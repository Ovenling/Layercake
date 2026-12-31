return Layercake.edit {
  fps = 20,
  inputs = {typing_duration = Layercake.inputs.number {default = .5, min = 0, max = 2}},
  scenes = {{name = "Search", duration = 3, build = function(stage, inputs)
    local query = stage:text {name = "query", text = ""}
    local results = stage:rectangle {name = "results", opacity = 1}
    local cursor = stage:ellipse {name = "cursor", x = 0}
    stage:cue {name="begin", at=Layercake.seconds(.25)}

    for _, invalid in ipairs {
      {{name = "bad", duration = -1}},
      {{name = "begin", duration = .1}},
      {{name = "too_long", duration = 3}},
      {{name = "bad_action", duration = .1, action = true}},
      {{name = "bad_delay", duration = .1, delay = "later"}},
      {{name = "infinite_delay", duration = .1, delay = math.huge}},
      {{name = "negative_start", duration = .1, delay = -.5}},
    } do
      assert(not pcall(function() stage:chain(invalid, {at = "begin"}) end))
    end

    local chain = stage:chain({
      {name = "type_query", duration = inputs.typing_duration, action = function(step)
        stage:animate(query, {text = {sample = function(time)
          return Layercake.text.typewriter("cat", time,
            {start = step.start, duration = step.duration})
        end}})
      end},
      {name = "reveal_results", delay = .25, duration = .5, action = function(step)
        stage:enter(results, {at = step.start, duration = step.duration,
                              from = {opacity = 0}, easing = "linear"})
      end},
      {name = "move_cursor", delay = -.25, duration = .5, action = function(step)
        stage:animate(cursor, {x = {
          {at = step.start, value = 0},
          {at = step.finish, value = 100},
        }})
      end},
    }, {at = "begin"})
    assert(chain:cue("type_query").start == .25)
    assert(chain:cue("reveal_results").start == .5 + inputs.typing_duration)
    assert(chain:cue("move_cursor").start == .75 + inputs.typing_duration)
    assert(chain.finish == 1.25 + inputs.typing_duration)
    local early = stage:chain({{name = "early", duration = .1, delay = -.2}}, {at = 2.5})
    assert(math.abs(early:cue("early").start - 2.3) < 1e-9)
    assert(math.abs(early.finish - 2.4) < 1e-9)
  end}},
}
