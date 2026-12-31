local C=Layercake.components
local function near(a,b,message) assert(math.abs(a-b)<.01,message..': '..tostring(a)..' vs '..tostring(b)) end
return Layercake.composition{fps=60,duration_in_frames=240,
  inputs={case=Layercake.inputs.enum{choices={'activity','breadcrumb','bullet','numbered','chat','menu','palette'},default='activity'}},
  setup=function(scene,inputs)
    local stage=scene:sequence{start=0,duration=4}
    if inputs.case=='activity' then
      local feed=C.activity_feed(stage,{max_items=3,items={{text='First'}}})
      feed:animate_to(stage,{index=2,item={text='Second'},at=1,duration=1,connector_duration=.4,easing='linear'})
      stage:on_frame(function(ctx)
        local incoming=feed.parts.entries[1].connector
        local item=feed.parts.entries[2]
        if ctx.frame==0 or ctx.frame==60 then
          assert(incoming._layercake_hidden or incoming.props.opacity==0,'incoming activity connector appears before reveal')
          near(item.root.props.opacity or 1,0,'activity circle/content appear before connector')
        elseif ctx.frame==72 then
          assert(not incoming._layercake_hidden and incoming.props.opacity>0,'incoming activity connector has not started')
          near(item.root.props.opacity,0,'activity circle/content appear during connector reveal')
        elseif ctx.frame==102 then
          near(item.root.props.opacity,.5,'activity item reveal does not follow connector')
        elseif ctx.frame==120 then near(item.root.props.opacity,1,'activity item did not settle') end
        assert(feed.parts.entries[2].connector._layercake_hidden or feed.parts.entries[2].connector.props.opacity==0,'activity outgoing connector leaks')
      end)
    elseif inputs.case=='breadcrumb' then
      local crumbs=C.breadcrumb(stage,{items={'Home','Projects'},max_items=3})
      assert(type(crumbs.animate_to)=='function','breadcrumb cannot animate segments')
      crumbs:animate_to(stage,{items={'Home','Projects','Detail'},at=1,duration=1,stagger=.2,easing='linear'})
      crumbs:animate_to(stage,{items={'Home'},at=3,duration=.5,easing='linear'})
      stage:on_frame(function(ctx)
        if ctx.frame==0 then assert(crumbs.parts.segments[3].clip._layercake_hidden,'breadcrumb future segment visible')
        elseif ctx.frame==90 then near(crumbs.parts.segments[3].root.props.x,-crumbs.parts.segments[3].root.props.width*.5,'breadcrumb added segment not interpolated')
        elseif ctx.frame==210 then
          assert(crumbs.parts.segments[2].clip._layercake_hidden and crumbs.parts.segments[3].clip._layercake_hidden,'breadcrumb removed segments remain visible')
          assert(crumbs.parts.items[1].props.color=='#f5f7fb','visible breadcrumb leaf remains muted')
        end
      end)
    elseif inputs.case=='bullet' or inputs.case=='numbered' then
      local list=C[inputs.case=='bullet' and 'bullet_list' or 'numbered_steps'](stage,{items={'First','Second'},gap=20})
      assert(list.parts.markers and list.parts.entries,'list markers are not retained for synchronized reveals')
      list.parts.items[2]:set{opacity=0}
      stage:on_frame(function(ctx)
        near(list.parts.entries[2].root.props.y-list.parts.entries[1].root.props.y,52,'list gap ignored')
      end)
    elseif inputs.case=='chat' then
      local chat=C.chat_thread(stage,{messages={{text='First'}},max_messages=3})
      chat:animate_to(stage,{index=2,message={text='Second'},at=1,duration=1,easing='linear'})
      chat:animate_to(stage,{index=3,message={text='Third'},at=2,duration=1,easing='linear'})
      stage:on_frame(function(ctx)
        if ctx.frame==0 then near(chat.parts.messages[2].root.props.opacity,0,'future chat message visible')
        elseif ctx.frame==90 then near(chat.parts.messages[2].root.props.opacity,.5,'chat individual message not animated');near(chat.parts.messages[3].root.props.opacity,0,'third chat message appears early')
        elseif ctx.frame==150 then near(chat.parts.messages[2].root.props.opacity,1,'prior message disappears during next reveal');near(chat.parts.messages[3].root.props.opacity,.5,'third chat message not animated') end
      end)
    elseif inputs.case=='menu' or inputs.case=='palette' then
      local builder=inputs.case=='menu' and C.menu or C.command_palette
      local widget=builder(stage,{items={{title='A'},{title='B'},{title='C'}},selected=1})
      widget:set_state{selected=2}
      widget:animate_to(stage,{selected=3,at=1,duration=1,easing='linear'})
      widget:animate_to(stage,{selected=2,at=1.5,duration=1,easing='linear'})
      local indicator=inputs.case=='menu' and widget.parts.indicator or widget.parts.results.parts.indicator
      local origin=inputs.case=='menu' and 8 or 6
      local row=inputs.case=='menu' and 38 or 52
      stage:on_frame(function(ctx)
        if ctx.frame==0 then near(indicator.props.y,origin+row,'selection schedule loses preceding state')
        elseif ctx.frame==75 then
          near(indicator.props.y,origin+row*1.25,'selection moves before latest transition starts')
          if inputs.case=='menu' then assert(widget.parts.rows[2].props.color=='#f5f7fb','selection movement mutes every label') end
        elseif ctx.frame==90 then near(indicator.props.y,origin+row*1.5,'rapid selection transition jumps')
        elseif ctx.frame==120 then near(indicator.props.y,origin+row*1.25,'rapid selection transition jumps')
        end
      end)
    end
  end}
