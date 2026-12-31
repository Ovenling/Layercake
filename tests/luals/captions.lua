local M=Layercake
local cues={{start=0,['end']=2,text='Stay up',words={{start=.5,['end']=1,text='Stay '},{start=1,['end']=2,text='up'}}}}
---@param scene Layercake.Scene<Layercake.Children>
local function demo(scene)
 local direct=scene:captions(cues,{word_animation='rise',rise_distance=16,rise_duration=.18,unspoken_opacity=.6})
 local direct_options=scene:captions(cues,{})
 local direct_mode=scene:captions(cues,{word_animation=''})
 local component=scene.add:caption_track{cues=cues,word_animation='rise'}
 local component_options=scene.add:caption_track{}
 local component_mode=scene.add:caption_track{word_animation=''}
 local reactive=component:set_state{word_animation=M.state('rise'),rise_distance=M.state(16)}
 component:set_state{}
 local native=M.captions.track(cues,{word_animation='rise'})
 local native_options=M.captions.track(cues,{})
 local native_mode=M.captions.track(cues,{word_animation=''})
 local bad_direct=scene:captions(cues,{word_animation='bounce'})
 local bad_component=scene.add:caption_track{rise_duration='slow'}
 local bad_native=M.captions.track(cues,{unspoken_opacity='dim'})
 local bad_state=component:set_state{word_animation='bounce'}
 local sample=native:at(.5)
 ---@type number
 local offset=sample.word_spans[1].offset_y
end
