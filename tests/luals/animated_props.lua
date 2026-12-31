local M=Layercake
return M.composition{setup=function(scene)
 local poker_chip_stacks=scene.add:poker_chip_stacks{width=640,height=400,duration=6,stacks={{id='small',count=3,value=1},{id='large',count=2,value=5000,label='VIP'}}}
 local completion_poker_chip_stacks=scene.add:poker_chip_stacks{}
 local state_poker_chip_stacks=poker_chip_stacks:set_state{}
 local balloon_cluster=scene.add:balloon_cluster{width=640,height=400,duration=6,balloons={{id='a',color='#f1919e',message='HI',inflate_at=0,pop_at=4}}}
 local completion_balloon_cluster=scene.add:balloon_cluster{}
 local state_balloon_cluster=balloon_cluster:set_state{}
 local megaphone=scene.add:megaphone{width=640,height=400,duration=6,direction='left',messages={{id='news',at=0,text='HELLO'}},wave_count=5,burst_duration=.8}
 local completion_megaphone=scene.add:megaphone{}
 local state_megaphone=megaphone:set_state{}
 local bad_pop=scene.add:balloon_cluster{balloons={{id='x',color='#fff',message='X',inflate_at=0,pop_at='soon'}}}
 local bad_mode=scene.add:poker_chip_stacks{mode=false}
 local bad_direction=scene.add:megaphone{direction='up'}
 local bad_label=scene.add:poker_chip_stacks{stacks={{id='a',count=1,value=100,label=5}}}
 local bad_size=scene.add:megaphone{width='wide'}
end}
