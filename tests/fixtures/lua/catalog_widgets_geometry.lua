local C=Layercake.components
local function near(a,b,message) assert(math.abs(a-b)<.01,message) end
return Layercake.composition{fps=60,duration_in_frames=240,
  inputs={case=Layercake.inputs.enum{choices={'activity','avatar','tree','radio','search','device','connector','diff'},default='activity'}},
  setup=function(scene,inputs)
    local stage=scene:sequence{start=0,duration=4}
    if inputs.case=='activity' then
      local feed=C.activity_feed(stage,{max_items=3,items={{text='First'}}})
      assert(feed.parts.entries[1].connector._layercake_hidden or feed.parts.entries[1].connector.props.opacity==0,'activity connector leaks into absent next item')
      feed:set_state{items={{text='First'},{text='Second'}}}
      assert(not feed.parts.entries[1].connector._layercake_hidden,'connector between present items missing')
      assert(feed.parts.entries[2].connector._layercake_hidden or feed.parts.entries[2].connector.props.opacity==0,'activity trailing connector leaks')
    elseif inputs.case=='avatar' then
      local stack=C.avatar_stack(stage,{avatar_width=40,spacing=8,people={'A','B','C'}})
      near(stack.parts.avatars[2].root.props.x,48,'avatar spacing ignored')
      near(stack.root.props.width,136,'avatar stack width ignores spacing')
    elseif inputs.case=='tree' then
      local tree=C.file_tree(stage,{items={{name='src',folder=true},{name='main.lua',depth=1}}})
      assert(tree.root.props.height<=64,'file tree default rows are too loose')
      local row=tree.parts.rows[1]
      near(row.icon.props.y+row.icon.props.height/2,row.label.props.y+(row.label.props.height-row.line_height)/2+row.ink_bounds.y+row.ink_bounds.height/2,'file tree icon/text ink centers disagree')
    elseif inputs.case=='radio' then
      local radio=C.radio_group(stage,{row_height=28,gap=10,items={'A','B'}})
      near(radio.parts.buttons[2].props.y-radio.parts.buttons[1].props.y,38,'radio gap ignored')
      local center=radio.parts.buttons[1].props.y+radio.parts.buttons[1].props.height/2
      near(radio.parts.dots[1].props.y+radio.parts.dots[1].props.height/2,center,'radio dot/text centers disagree')
    elseif inputs.case=='search' then
      local search=C.search_field(stage,{height=64,font_size=20,value='WWWiii',focused=true})
      near(search.parts.icon.props.y+search.parts.icon.props.height/2,32,'search icon is not vertically centered')
      near(search.parts.value.props.y+search.parts.value.props.height/2,32,'search text is not vertically centered')
      local measured=Layercake.text.measure_text('WWWiii',{font_size=20,font_family='Sans Serif',wrap='none',width=1000}).width
      near(search.parts.caret.props.x,search.parts.value.props.x+measured,'search caret ignores measured proportional text width')
      search:set_state{value='iiii',caret=2}
      local prefix=Layercake.text.measure_text('ii',{font_size=20,font_family='Sans Serif',wrap='none',width=1000}).width
      near(search.parts.caret.props.x,search.parts.value.props.x+prefix,'search state caret ignores proportional width')
    elseif inputs.case=='device' then
      for _,kind in ipairs{'phone','tablet','monitor','tv','laptop'} do
        local device=C.device_frame(stage,{kind=kind,width=300,height=220,
          side_buttons={{edge='left',position=.4,length=24}},notch={edge='bottom',position=.7,width=40,height=8},
          content=function(content) content:rectangle{width=1000,height=1000,fill='#ff0000'} end})
        assert(device.parts.content.type=='Mask','device screen content is not clipped')
        assert(device.parts.notch and device.parts.buttons[1],'device accessories unavailable')
        near(device.parts.notch.props.x+device.parts.notch.props.width/2,210,'device notch position ignored')
        assert(device.parts.buttons[1].props.x<0,'device left button position ignored')
        if kind=='monitor' or kind=='tv' then assert(device.parts.stand,'desktop device stand absent') end
        if kind=='laptop' then assert(device.parts.base,'laptop base absent') end
      end
      local plain=C.device_frame(stage,{notch=false,side_buttons=false})
      assert(plain.parts.notch==nil and #plain.parts.buttons==0,'device accessory disabling ignored')
    elseif inputs.case=='connector' then
      for _,route in ipairs{'straight','elbow','curve','orthogonal'} do
        local connector=C.connector(stage,{x1=0,y1=0,x2=200,y2=100,route=route,label='measured gap'})
        assert(type(connector.parts.shaft.props.data)=='userdata' and connector.parts.shaft.props.data:length()<(route=='straight' and 223.607 or 300),'connector path is not interrupted by its label')
        near(connector.parts.label.props.y+connector.parts.label.props.height/2,50,'connector label is not on its routed path')
        assert(connector.parts.label.props.background==nil,'connector label hides line with opaque background')
      end
    elseif inputs.case=='diff' then
      local diff=C.code_diff(stage,{language='lua',lines={{kind='added',text='local count = 42'}}})
      assert(diff.parts.lines[1].type=='RichText','code diff uses unhighlighted text')
      local highlighted=diff.parts.lines[1].props.text
      assert(highlighted:find('<span',1,true),'code diff language produces no syntax spans')
      local multiline=C.code_diff(stage,{language='lua',lines={{text='--[['},
        {kind='removed',text='old comment'},{kind='added',text='local count = 42'},{text=']]'}}})
      assert(multiline.parts.highlights[3].tokens[1].type=='comment','diff resets multiline lexer state')
      assert(multiline.parts.highlights[2].tokens[1].type=='comment','removed diff loses old-source lexer state')
      local native=stage:code{code='+ local count = 42\n- local count = 1',language='diff'}
      assert(native.children[2].children[1].children[1].props.text:find('<span',1,true),'ordinary code diff language produces no syntax spans')
    end
  end}
