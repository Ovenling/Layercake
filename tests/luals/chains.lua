local M=Layercake
local effect=M.fx.chains{animation='appear',chain_count=4,link_size=28,color='#615a50'}
local reactive=M.fx.chains{animation=M.state.derived(function(ctx) return ctx.time<2 and 'appear' or 'disappear' end)}
local completion=M.fx.chains{}
local mode_completion=M.fx.chains{animation=''}
local bad_animation=M.fx.chains{animation='loop'}
local bad_duration=M.fx.chains{duration='slow'}
local bad_count=M.fx.chains{chain_count='four'}
local bad_color=M.fx.chains{color=false}
local direction=M.fx.chains{disappear_direction='forwards'}
local direction_completion=M.fx.chains{disappear_direction=''}
local bad_direction=M.fx.chains{disappear_direction='sideways'}
