local C=Layercake.components

return Layercake.composition{
  fps=60,duration_in_frames=240,
  setup=function(scene)
    local stage=scene:sequence{start=0,duration=4}
    local app=C.app_window(stage,{x=2000,width=300,height=200})
    assert(app.parts.header.type=="Path" and #app.root.children>=7)
    local browser=C.browser_window(stage,{x=2300,width=300,height=200,url="example.com"})
    assert(browser.parts.address and browser.parts.content.props.y==44)
    local crumbs=C.breadcrumb(stage,{x=2600,items={"Home","Projects"},gap=6})
    assert(crumbs.parts.segments[2].clip.props.x+crumbs.parts.segments[2].root.props.x+crumbs.parts.items[2].props.x>
      crumbs.parts.items[1].props.width)
    local player=C.media_player(stage,{x=2900,width=300,height=200,playing=false,radius=12})
    assert(player.parts.frame.type=="Mask" and player.parts.track.props.y==190)
    player:animate_to(stage,{at=.3,duration=.25,playing=true})
    local request=C.request_response(stage,{x=3200,request_headers={Accept="application/json"},
      request_body={name="Demo"},response_headers={Server="example"},
      response_body={ok=true},prettify_json=true})
    assert(request.parts.request_headers and request.parts.request_body and
      request.parts.response_headers and request.parts.body)
    assert(C.pretty_json({name="Demo"}):find("\n",1,true))
    request:animate(stage,{at=.1,send_duration=.2,loading_duration=.2,
      reveal_duration=.2})
    local badge=C.badge(stage,{x=3600,kind="info",variant="outline"})
    assert(badge.parts.surface and badge.parts.value)
    local selection=C.selection_box(stage,{x=4000,width=120,height=80,
      clip=true,cursor="pointer"})
    assert(selection.parts.clip and selection.parts.cursor)
    selection:animate_to(stage,{at=.4,width=180,height=120,duration=.3})
    local selectedText=C.text_selection(stage,{x=4200,text="Sample text",
      input=true,start=0,finish=0})
    assert(selectedText.parts.field and selectedText.parts.highlight)
    selectedText:animate_to(stage,{at=.4,finish=6,duration=.3})
    local steps=C.step_path(stage,{x=4500,width=330,steps={
      {label="A",shape="square",content="1"},
      {label="B",shape="diamond",state="info",icon="check"}}})
    steps:animate_to(stage,{at=.4,index=2,item={label="B",shape="diamond",
      state="success",size=30,icon="check"}})
    assert(#steps.parts.edges==1 and #steps.parts.steps==2)
    local bars=C.bar_chart(stage,{x=4900,width=200,height=130,style="vibrant",
      values={{value=4,color="#ff0000"},{value=7}},padding=8})
    assert(#bars.parts.bars==2)
    local elbow=C.connector(stage,{x=5200,x1=0,y1=0,x2=80,y2=90,
      route="elbow",elbow_x=40})
    assert(elbow.parts.shaft.props.data:find("Q ",1,true))
    local flow=C.flow_diagram(stage,{x=5400,node_width=120,gap=40,
      nodes={{title="A"},{title="B"}}})
    assert(#flow.parts.connectors==1 and #flow.parts.edges==1)
    local tree=C.tree_diagram(stage,{x=6000,nodes={
      {title="Parent",depth=0},{title="Child",depth=1,parent=1}}})
    assert(#tree.parts.connectors==1 and
      tree.parts.connectors[1].parts.shaft.props.data:find("Q ",1,true))
    assert(C.progress_ring(stage,{x=3800}).parts.active.type=="Path")
    assert(C.spinner(stage,{x=3900}).parts.track.type=="Path")
    local tabs=C.tabs(stage,{width=300,items={"A","B","C"},selected=1})
    tabs:animate_to(stage,{at=.5,duration=.5,selected=3,easing="linear"})
    local eased=C.tabs(stage,{x=1500,width=300,items={"A","B","C"},selected=1})
    eased:animate_to(stage,{at=.5,duration=.5,selected=3})
    local sidebar=C.sidebar(stage,{x=320,items={{title="A"},{title="B"},{title="C"}}})
    sidebar:animate_to(stage,{at=.5,duration=.5,selected=3,easing="linear"})
    local checkbox=C.checkbox(stage,{y=60,checked=false})
    checkbox:animate_to(stage,{at=.5,duration=.5,checked=true,easing="linear"})
    local switch=C.switch(stage,{y=100,checked=false})
    switch:animate_to(stage,{at=.5,duration=.5,checked=true,easing="linear"})
    local radio=C.radio_group(stage,{y=150,items={"A","B"},selected=1})
    radio:animate_to(stage,{at=.5,duration=.5,selected=2,easing="linear"})
    local board=C.kanban_board(stage,{x=560,width=440,height=250,
      columns={
        {title="Todo",cards={{id="a",title="A",tags={"urgent"}}}},
        {title="Done",cards={}},
      }})
    board:animate_to(stage,{at=1.5,duration=.5,easing="linear",columns={
      {title="Todo",cards={}},
      {title="Done",cards={{id="a",title="A",tags={"urgent"}}}},
    }})
    local chat=C.chat_thread(stage,{y=250,max_messages=2,
      messages={{text="First",mine=true}},bubbles=false})
    assert(math.abs(chat.parts.messages[1].bubble.props.width-460*.76)<.01)
    chat:animate_to(stage,{at=2,duration=.5,easing="linear",messages={
      {text="First",mine=true},{text="Second",mine=false,bubble=true}}})
    local decorated=C.chat_thread(stage,{x=10000,y=250,width=500,
      row_height=106,max_messages=1,max_reactions=2,
      fit_bubble_width=true,max_bubble_width=260,messages={{
        text="Review the draft link",mine=true,user_name="Alex",
        avatar={initials="AR",fill="#4850a0"},
        delivery={state="read",time="10:42"},
        reactions={{emoji="👍",count=2}}}}})
    local decoratedMessage=decorated.parts.messages[1]
    assert(decoratedMessage.delivery.props.text:find("Read",1,true) and
      decoratedMessage.reactions[1].text.props.text:find("2",1,true) and
      decoratedMessage.presence_dot==nil and
      decoratedMessage.status_pill==nil)
    assert(decoratedMessage.user_name.props.text=="Alex" and
      not decoratedMessage.user_name._layercake_hidden and
      decoratedMessage.avatar_initials.props.text=="AR" and
      decoratedMessage.avatar_surface.props.fill=="#4850a0" and
      decoratedMessage.avatar_photo._layercake_hidden and
      decoratedMessage.bubble.props.width<260 and
      decoratedMessage.text.props.width==
        decoratedMessage.bubble.props.width-24)
    local function checkX(node)
      return tonumber(node.props.data:match("M ([%d%.%-]+) "))
    end
    local function checkStartY(node)
      return tonumber(node.props.data:match("M [%d%.%-]+ ([%d%.%-]+)"))
    end
    assert(not decoratedMessage.delivery_check_1._layercake_hidden and
      not decoratedMessage.delivery_check_2._layercake_hidden and
      decoratedMessage.delivery_check_1.props.stroke=="#256eaa" and
      decoratedMessage.delivery.props.color==
        decoratedMessage.delivery_check_1.props.stroke and
      checkX(decoratedMessage.delivery_check_2)-
        checkX(decoratedMessage.delivery_check_1)==6 and
      math.abs(decoratedMessage.delivery.props.x-
        (checkX(decoratedMessage.delivery_check_2)+10)-3)<.01 and
      math.abs(checkStartY(decoratedMessage.delivery_check_2)-
        (decoratedMessage.delivery.props.y+12))<.01 and
      decoratedMessage.reactions[1].surface.props.width<50,
      ("read checks: hidden=%s/%s stroke=%s offset=%s gap=%s width=%s"):
        format(tostring(decoratedMessage.delivery_check_1._layercake_hidden),
          tostring(decoratedMessage.delivery_check_2._layercake_hidden),
          tostring(decoratedMessage.delivery_check_1.props.stroke),
          tostring(checkX(decoratedMessage.delivery_check_2)-
            checkX(decoratedMessage.delivery_check_1)),
          tostring(decoratedMessage.delivery.props.x-
            (checkX(decoratedMessage.delivery_check_2)+10)),
          tostring(decoratedMessage.reactions[1].surface.props.width)))
    decorated:set_state{messages={{text="Review the draft link",mine=true,
      delivery="sent"}}}
    assert(decoratedMessage.delivery_check_1._layercake_hidden and
      not decoratedMessage.delivery_check_2._layercake_hidden and
      decoratedMessage.delivery.props.text=="Sent")
    decorated:set_state{messages={{text="Review the draft link",mine=true,
      delivery="delivered"}}}
    assert(not decoratedMessage.delivery_check_1._layercake_hidden and
      not decoratedMessage.delivery_check_2._layercake_hidden and
      decoratedMessage.delivery.props.text=="Delivered")
    decorated:set_state{messages={{text="Review the draft link",mine=false,
      user_name="Casey",avatar={src="../presentation/blue.png"},
      delivery="received"}}}
    assert(not decoratedMessage.delivery_check_1._layercake_hidden and
      not decoratedMessage.delivery_check_2._layercake_hidden and
      decoratedMessage.delivery.props.text=="Received" and
      not decoratedMessage.avatar_photo._layercake_hidden and
      decoratedMessage.avatar_photo.props.src==
        "../presentation/blue.png")
    decorated:set_state{messages={{
      text="A much longer message that has to stop growing at the configured maximum width.",
      mine=true,user_name="Alex",avatar=true,delivery="read"}}}
    assert(decoratedMessage.bubble.props.width==260 and
      decoratedMessage.root.props.x==500-260-8-43 and
      decoratedMessage.avatar.props.x==260+9)
    decorated:set_state{messages={{
      text="A much longer message with a smaller per-message width limit.",
      mine=true,max_bubble_width=220}}}
    assert(decoratedMessage.bubble.props.width==220)
    decorated:set_state{messages={{text="OK",mine=true,
      user_name="Alex",fit_bubble_width=true}}}
    assert(decoratedMessage.bubble.props.width<100 and
      decoratedMessage.root.props.x>500-100-8)
    decorated:set_state{messages={{text="Review the draft link",mine=true,
      user_name="Alex",avatar={initials="AR",fill="#4850a0"},delivery="read",
      reactions={{emoji="👍",count=2}}}}}
    decorated:highlight(stage,{index=1,kind="underline",target="link",
      text="draft link",at=.4,duration=.6})
    local variants=C.chat_thread(stage,{x=11000,y=250,width=500,
      row_height=160,max_messages=1,fit_bubble_width=true,
      max_bubble_width=320,messages={{
        text="Approved for export",mine=true,user_name="Alex",
        avatar={initials="A"},timestamp="10:42",
        metadata_outside=true,bubble_tail=true,delivery="read",
        reactions={{emoji="👍",count=2}}}}})
    local variant=variants.parts.messages[1]
    local rise=34*.55
    local tailGap=2
    local function assertTail(side,edge,vertical)
      local bubble=variant.bubble.props
      local x=vertical and (side=="right" and bubble.width or 0) or
        (side=="right" and bubble.width+rise or -rise)
      local y=vertical and (edge=="top" and bubble.y-rise or
        bubble.y+bubble.height+rise) or
        (edge=="top" and bubble.y or bubble.y+bubble.height)
      local data=variant.bubble_tail.props.data
      assert(data:find(" C ",1,true) and data:find(" Q ",1,true) and
        data:find((" %g %g"):format(x,y),1,true) and
        not variant.bubble_tail._layercake_hidden and
        bubble.opacity==0)
    end
    assertTail("right","top",true)
    assert(math.abs(variant.bubble.props.y-(3+34+tailGap+rise))<.01 and
      variant.avatar.props.y==3 and
      math.abs(variant.avatar.props.x-
        (variant.bubble.props.width-34))<.01 and
      math.abs((variant.bubble.props.y-rise)-
        (variant.avatar.props.y+34)-tailGap)<.01 and
      variant.user_name.props.y==8 and
      variant.timestamp.props.y==8 and
      variant.timestamp.props.x<variant.user_name.props.x and
      variant.user_name.props.x<variant.avatar.props.x and
      variant.bubble.props.height<60 and
      variant.reactions[1].surface.props.y==
        variant.bubble.props.y+variant.bubble.props.height+8 and
      variant.delivery.props.y==variant.reactions[1].surface.props.y and
      variant.delivery.props.color==variant.delivery_check_1.props.stroke and
      variant.delivery.props.color=="#82b9ff" and
      variant.bubble.props.y+variant.bubble.props.height<
        variant.reactions[1].surface.props.y)
    variants:set_state{messages={{text="Approved for export",mine=false,
      user_name="Alex",avatar={initials="A"},timestamp="10:42",
      metadata_outside=true,bubble_tail=true,delivery="received"}}}
    assertTail("left","top",true)
    assert(variant.avatar.props.x==0 and
      variant.avatar.props.x<variant.user_name.props.x and
      variant.user_name.props.x<variant.timestamp.props.x and
      variant.user_name.props.y==8 and variant.timestamp.props.y==8)
    variants:set_state{messages={{text="A taller comic message",mine=false,
      user_name="Alex",timestamp="10:43",avatar=true,
      avatar_position="bottom",bubble_tail=true}}}
    assertTail("left","bottom",false)
    assert(math.abs(variant.avatar.props.y-
        (variant.bubble.props.y+variant.bubble.props.height-34))<.01 and
      math.abs(variant.avatar.props.x+rise+tailGap+34)<.01 and
      math.abs(-rise-(variant.avatar.props.x+34)-tailGap)<.01 and
      math.abs(variant.avatar.props.y+34-
        (variant.bubble.props.y+variant.bubble.props.height))<.01 and
      variant.timestamp.props.y==5 and
      variant.user_name.props.x<variant.timestamp.props.x)
    variants:set_state{messages={{text="Short",mine=false,
      avatar=true,bubble_tail=true}}}
    assertTail("left","top",false)
    assert(math.abs(variant.avatar.props.x+rise+tailGap+34)<.01 and
      math.abs(-rise-(variant.avatar.props.x+34)-tailGap)<.01 and
      math.abs(variant.avatar.props.y-variant.bubble.props.y)<.01 and
      variant.bubble.props.height<60)
    variants:set_state{messages={{text="Outgoing",mine=true,
      avatar=true,bubble_tail=true}}}
    assertTail("right","top",false)
    assert(math.abs(variant.avatar.props.x-
        (variant.bubble.props.width+rise+tailGap))<.01 and
      math.abs(variant.avatar.props.x-
        (variant.bubble.props.width+rise)-tailGap)<.01 and
      math.abs(variant.avatar.props.y-variant.bubble.props.y)<.01)
    variants:set_state{messages={{text="Outgoing bottom",mine=true,
      avatar=true,avatar_position="bottom",bubble_tail=true}}}
    assertTail("right","bottom",false)
    assert(math.abs(variant.avatar.props.x-
        (variant.bubble.props.width+rise+tailGap))<.01 and
      math.abs(variant.avatar.props.y-
        (variant.bubble.props.y+variant.bubble.props.height-34))<.01)
    variants:set_state{messages={{text="Plain",mine=true,avatar=true,
      user_name="You",timestamp="10:42"}}}
    assert(variant.bubble_tail._layercake_hidden and
      variant.bubble.props.opacity==1 and
      variant.timestamp.props.x<variant.user_name.props.x)
    variants:set_state{messages={{text="Long curved point",mine=true,
      bubble_tail=true,bubble_tail_rise=55}}}
    rise=55
    assertTail("right","top",false)
    assert(variant.avatar._layercake_hidden)
    local activity=C.activity_feed(stage,{x=560,y=270,max_items=2,
      items={{title="Queued",state="warning",dashed=true}}})
    activity:animate_to(stage,{at=2.5,duration=.5,index=1,
      item={title="Done",state="success",circle_size=30,outlined=false}})
    activity:animate_dashes(stage,{speed=20})
    local skeleton=C.skeleton(stage,{y=400,shimmer=true})
    assert(#skeleton.parts.shimmers==4)
    skeleton:animate(stage,{at=0,duration=1})
    local group=C.skeleton_group(stage,{x=1800,width=400,items={
      {x=0,width=180},{x=200,width=180}}})
    group:set_state{shimmer_progress=.5}
    local a,b=group.parts.skeletons[1],group.parts.skeletons[2]
    assert(math.abs(a.root.props.x+a.parts.shimmers[1].x+
      a.parts.shimmers[1].bar.props.x-
      (b.root.props.x+b.parts.shimmers[1].x+b.parts.shimmers[1].bar.props.x))<.01)
    local info=C.toast(stage,{x=2300,kind="info"})
    assert(info.parts.accent.props.fill==C.with_theme({}).theme.info)
    local donut=C.donut_chart(stage,{x=600,y=450,values={2,3,5}})
    local gauge=C.gauge(stage,{x=860,y=450,progress=.5})
    assert(#donut.parts.segments==3 and gauge.parts.track.type=="Path")
    stage:on_frame(function(ctx)
      if ctx.frame==0 then
        assert(tabs.parts.indicator.props.x==0)
        assert(checkbox.parts.active.props.opacity==0)
        assert(switch.parts.thumb.props.x==3)
      elseif ctx.frame==45 then
        assert(math.abs(tabs.parts.indicator.props.x-100)<.01)
        assert(math.abs(eased.parts.indicator.props.x-175)<.01)
        assert(math.abs(checkbox.parts.active.props.opacity-.5)<.01)
        assert(math.abs(switch.parts.thumb.props.x-13)<.01)
        assert(math.abs(radio.parts.dots[1].props.width-5)<.01)
      elseif ctx.frame==60 then
        assert(tabs.parts.indicator.props.x==200)
        assert(checkbox.parts.active.props.opacity==1)
        assert(switch.parts.thumb.props.x==23)
        assert(selection.parts.box.props.width==180 and
          selection.parts.cursor.root.props.x==178)
        assert(selectedText.parts.highlight.props.width>0)
        assert(request.parts.body.props.opacity==1)
      elseif ctx.frame==105 then
        assert(board.parts.cards.a.root.props.x>100 and
          board.parts.cards.a.root.props.x<200)
        assert(board.parts.column_parts[1].count.props.text=="0" and
          board.parts.column_parts[2].count.props.text=="1")
      elseif ctx.frame==135 then
        assert(math.abs(chat.parts.messages[2].root.props.opacity-.5)<.01)
      elseif ctx.frame==150 then
        assert(chat.parts.messages[2].bubble.props.opacity==1)
      elseif ctx.frame==180 then
        assert(activity.parts.entries[1].title.props.text=="Done")
      end
    end)
  end,
}
