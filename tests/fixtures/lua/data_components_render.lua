local M,C=Layercake,Layercake.components
return M.composition{width=400,height=240,fps=60,duration_in_frames=180,
  setup=function(scene)
    local value=M.state.tween{from=0,to=100,duration=M.seconds(2),easing='linear'}
    C.target_meter(scene,{x=20,y=20,width=200,height=20,value=value,max=100,fill='#ff0000',track_color='#00000000',radius=0,bands={{from=0,to=50,color='#0000ff'}}})
    C.unit_grid(scene,{x=20,y=60,count=2,columns=2,unit_size=40,gap=10,value=value,max=100,icon='star',color='#00ff00',inactive_color='#00000000'})
    C.heatmap(scene,{x=20,y=120,width=100,height=40,values={{value}},min=0,max=100,colors={'#000000','#ffffff'},radius=0})
    C.bar_chart(scene,{x=250,y=20,width=120,height=140,padding=0,labels=false,style='minimal',values={-value,value},min=-100,max=100,color='#0000ff',radius=0,gap=0})
    C.target_meter(scene,{x=20,y=190,width=100,height=30,value=value,max=100,fill='#ff0000',radius=15,
      bands={{from=0,to=50,color='#0000ff'},{from=50,to=100,color='#00ff00'}}})
    C.target_meter(scene,{x=130,y=120,width=20,height=90,thickness=20,orientation='vertical',value=value,max=100,fill='#ff0000',radius=10,
      bands={{from=0,to=50,color='#0000ff'},{from=50,to=100,color='#00ff00'}}})
    C.number_display(scene,{x=150,y=170,width=200,height=50,value=value,style='rolling',min_digits=3,max_characters=6,font_size=30,color='#ffffff'})
  end}
