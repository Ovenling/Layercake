local M=Layercake --[[@as Layercake.FixtureApi]]
local names={'caption_relay','lyric_duet','star_punctuation','lyric_handoff',
  'defocus_exit','syllable_stutter','credit_lockup'}

local function find(node,id)
  if node.props and node.props['layer-id']==id then return node end
  for _,child in ipairs(node.children or {}) do
    local hit=find(child,id)
    if hit then return hit end
  end
end

local function tag(node,id) node:set{layer_id=id} end
local function near(a,b)
  if math.abs(a-b)>=1e-5 then error(('expected %.9f, got %.9f'):format(b,a),2) end
end
local function opacity(props) return props.opacity or 1 end
local function scale(props) return props.scale or 1 end
local function extents(props)
  local b,s=props.data:bounds(),scale(props)
  return props.x+b.x*s,props.x+(b.x+b.width)*s,props.y+b.y*s,props.y+(b.y+b.height)*s
end
local function centerX(props)
  local left,right=extents(props)
  return (left+right)/2
end

local face='DejaVu Sans'
local serif='DejaVu Serif'
local captionShapes,stutterShape,baseline,starAnchors
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  local offstage=scene:group{x=2000}
  for _,name in ipairs(names) do
    assert(type(M.components[name])=='function','missing component '..name)
    local c=M.components[name](offstage)
    assert(c.root and c.parts and c.layout.width>0 and c.layout.height>0,'missing default for '..name)
    assert(offstage[name](offstage).root,'missing scene factory for '..name)
  end

  local localStage=scene:sequence{start=1.2,duration=9.7}:sequence{start=.3,duration=9.4}
  local chunks={'AFTER',{text='밤',at=.34,duration=.22,font_family='Noto Sans CJK KR',
    font_size=56,font_weight=400,color='#ffa2bf'},'GLOW'}
  local relay=localStage.add:caption_relay{chunks=chunks,x=8,y=5,width=280,height=88,start=.5,
    stagger=.25,duration=.16,gap=18,font_family=face,font_size=48,font_weight=700}
  baseline=relay.layout.baseline
  assert(relay.layout.ink_width<=280 and #relay.parts.chunks==3)
  assert(chunks[2].at==.34 and chunks[2].duration==.22 and chunks[2].text=='밤')
  captionShapes={
    M.text.shapes('AFTER',{font_family=face,font_size=48,font_weight=700}),
    M.text.shapes('밤',{font_family='Noto Sans CJK KR',font_size=56,font_weight=400}),
    M.text.shapes('GLOW',{font_family=face,font_size=48,font_weight=700}),
  }
  chunks[2].text,chunks[2].at='changed',99
  for i,p in ipairs(relay.parts.chunks) do tag(p,'chunk'..i) end

  local duet=scene:lyric_duet{upper='Soft focus',lower='CITY GLOW',upper_style={font_family=serif,
    font_size=36,font_weight=400,color='#d9a7ce'},lower_style={font_family=face,font_size=68,font_weight=900},
    x=310,y=4,width=320,height=112,start=.25,delay=.5,duration=.5,travel=56,pulse_color='#fff7fe'}
  tag(duet.parts.upper,'upper')
  tag(duet.parts.lower,'lower')
  tag(duet.parts.pulse,'pulse')

  local star=scene:star_punctuation{text='NIGHT',font_family=face,font_size=62,width=300,height=100,
    y=102,start=.5,sparkles=4,period=2,sparkle_size=10,sparkle_color='#ffd0ef'}
  assert(#star.parts.sparkles==4)
  tag(star.parts.title,'star-title')
  starAnchors={}
  for i,p in ipairs(star.parts.sparkles) do
    tag(p,'star'..i)
    starAnchors[i]={(p --[[@as Layercake.FixtureNode]]):_property_value('x'),(p --[[@as Layercake.FixtureNode]]):_property_value('y')}
  end

  local exchange=scene:lyric_handoff{outgoing='THEN',incoming='NOW',outgoing_style={font_family=serif},
    incoming_style={font_family=face},x=310,y=112,width=310,height=88,start=.5,duration=2,gap=30}
  tag(exchange.parts.outgoing,'outgoing')
  tag(exchange.parts.incoming,'incoming')

  local exit=scene:defocus_exit{text='DISPERSE',font_family=face,font_size=50,width=300,height=76,
    y=198,start=.5,duration=1.5,amount=46,direction='left',ghosts=4,ghost_color='#f6a4da'}
  assert(#exit.parts.ghosts==4)
  tag(exit.parts.title,'exit-title')
  for i,p in ipairs(exit.parts.ghosts) do tag(p,'ghost'..i) end

  local stutter=scene:syllable_stutter{prefix='Á',suffix='FTER',font_family=face,font_size=60,font_weight=800,font_stretch=100,
    x=310,y=200,width=310,height=70,start=.5,interval=.25,duty=.5,pulses=3}
  stutterShape=M.text.shapes('ÁFTER',{font_family=face,font_size=60,font_weight=800})
  tag(stutter.parts.prefix,'prefix')
  tag(stutter.parts.title,'stutter-title')

  local credit=scene:credit_lockup{lines={{text='Over',font_family=serif},'CITY LIGHTS',
    {text='Again',font_family=serif,color='#d7a9c9'}},upper_credit='EDIT NO. 01',lower_credit='OVENLING',
    x=106,y=275,width=416,height=85,start=.25,stagger=.25,duration=.35}
  assert(#credit.parts.lines==3)
  tag(credit.parts.upper_credit,'upper-credit')
  tag(credit.parts.lower_credit,'lower-credit')
  for i,p in ipairs(credit.parts.lines) do tag(p,'credit'..i) end

  local themed=M.components.with_theme{foreground='#be87bd',font_family=serif}
  local neutral=themed.star_punctuation(offstage,{text='NEUTRAL',sparkles=0,width=20,height=14})
  assert(#neutral.parts.sparkles==0 and neutral.layout.ink_width<=20)
  assert((neutral.parts.title --[[@as Layercake.FixtureNode]]):_property_value('fill')==M.text._math_color('#be87bd'))

  local before=#scene.children
  for _,case in ipairs{
    {'caption_relay',{chunks={}}},
    {'caption_relay',{chunks={[2]='SPARSE'}}},
    {'caption_relay',{chunks={'1','2','3','4','5','6','7','8','9'}}},
    {'caption_relay',{chunks={'GOOD',{text='LATE',at=0/0}}}},
    {'caption_relay',{chunks={'GOOD',{text='LATE',duration=0}}}},
    {'caption_relay',{chunks={{text='TWO\nLINES'}}}},
    {'lyric_duet',{lower_style={font_weight=1001}}},
    {'lyric_duet',{upper_style={text='not a style'}}},
    {'lyric_duet',{pulse_color=false}},
    {'star_punctuation',{text='\u{200B}'}},
    {'star_punctuation',{sparkles=9}},
    {'star_punctuation',{period=0}},
    {'star_punctuation',{layer_id='bad\0id'}},
    {'lyric_handoff',{gap=4000}},
    {'lyric_handoff',{incoming='\u{2028}'}},
    {'defocus_exit',{direction='up'}},
    {'defocus_exit',{amount=-1}},
    {'defocus_exit',{ghosts=9}},
    {'syllable_stutter',{prefix='A',suffix='\u{301}WAY'}},
    {'syllable_stutter',{pulses=9}},
    {'syllable_stutter',{duty=1}},
    {'credit_lockup',{lines={'ONE','TWO'}}},
    {'credit_lockup',{lines={'FIRST',{text='MIDDLE',font_stretch=201},'LAST'}}},
    {'credit_lockup',{lower_credit=''}},
  } do
    assert(not pcall(scene[case[1]],scene,case[2]),case[1]..' accepted invalid options')
    assert(#scene.children==before,case[1]..' changed the scene before validation finished')
  end
  local invalidTheme=M.components.with_theme{muted='invalid-color'}
  assert(not pcall(invalidTheme.lyric_duet,scene,{}),'invalid theme color was accepted')
  assert(#scene.children==before,'the duet attached nodes while validating its theme')
end}

local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format)
  local function node(id) return assert(find(tree,id),'missing '..id) end
  local function get(id) return node(id).props end
  if frame>=90 then
    local lastRight
    for i,shape in ipairs(captionShapes) do
      local p=get('chunk'..i)
      local left,right=extents(p)
      near(p.y+shape.line_ascent*scale(p),baseline)
      near(p.data:length(),shape.path:length())
      if lastRight then assert(left>lastRight,'caption chunks overlapped') end
      lastRight=right
    end
    assert(get('chunk2').fill==M.text._math_color('#ffa2bf'))
    if frame==120 then
      assert(opacity(get('chunk1'))==0 and opacity(get('chunk2'))==0 and opacity(get('chunk3'))==0)
    elseif frame==132 or frame==138 then
      assert(opacity(get('chunk1'))==1 and opacity(get('chunk2'))==0)
    elseif frame==149 then
      local second=opacity(get('chunk2'))
      assert(opacity(get('chunk1'))==1 and second>0 and second<1 and opacity(get('chunk3'))==0)
    elseif frame>=180 then
      assert(opacity(get('chunk1'))==1 and opacity(get('chunk2'))==1 and opacity(get('chunk3'))==1)
    end
  end

  local upper,lower,pulse=get('upper'),get('lower'),get('pulse')
  local _,_,upperTop,upperBottom=extents(upper)
  local _,_,lowerTop=extents(lower)
  assert(upperTop<upperBottom and upperBottom<lowerTop,'duet lines must keep fixed, clear rows')
  if frame==30 then
    assert(centerX(upper)<160 and opacity(upper)>0 and opacity(lower)==0)
  elseif frame==60 then
    assert(centerX(lower)>160 and opacity(lower)>0 and opacity(pulse)>0)
  elseif frame>=90 then
    near(centerX(upper),160)
    near(centerX(lower),160)
    assert(opacity(upper)==1 and opacity(lower)==1 and opacity(pulse)==0)
  end

  local starLeft,starRight=extents(get('star-title'))
  for i=1,4 do
    local p=get('star'..i)
    near(p.x,starAnchors[i][1])
    near(p.y,starAnchors[i][2])
    assert(p.x<starLeft or p.x>starRight,'star punctuation crossed the ink')
    if frame<30 then assert(opacity(p)==0) end
  end
  if frame==60 then
    assert(opacity(get('star1'))>0 and get('star1').rotation~=get('star2').rotation)
  end

  local outgoing,incoming=get('outgoing'),get('incoming')
  if opacity(outgoing)>0 and opacity(incoming)>0 then
    local _,outgoingRight=extents(outgoing)
    local incomingLeft=extents(incoming)
    assert(outgoingRight<=140 and incomingLeft>=170,'the lyric handoff closed its middle gap')
  end
  if frame<=30 then
    near(centerX(outgoing),155)
    assert(opacity(outgoing)==1 and opacity(incoming)==0)
  elseif frame==90 then
    assert(opacity(outgoing)>0 and opacity(incoming)>0,'the phrases need overlapping exposures')
    assert(math.abs(opacity(outgoing)-opacity(incoming))>.02,'the exposures need asymmetric timing')
  elseif frame>=150 then
    near(centerX(incoming),155)
    assert(opacity(incoming)==1 and opacity(outgoing)==0)
  end

  local title=get('exit-title')
  for i=1,4 do
    local ghost=get('ghost'..i)
    near(scale(ghost),scale(title))
    near(ghost.y,title.y)
    near(ghost.data:length(),title.data:length())
    assert(opacity(ghost)<.45)
    if frame<=30 or frame>=120 then assert(opacity(ghost)==0) end
  end
  if frame<=30 then
    assert(opacity(title)==1)
  elseif frame==60 then
    local first,last=get('ghost1'),get('ghost4')
    assert(first.x<title.x and last.x<first.x and opacity(last)>0,'exit copies need a sideways spread')
  elseif frame>=120 then
    assert(opacity(title)==0)
  end

  local prefix,resolved=node('prefix'),get('stutter-title')
  local glyph=stutterShape.glyphs[1]
  assert(#prefix.children==1,'a combining mark must stay with its base grapheme')
  near(prefix.children[1].props.data:length(),glyph.path:length())
  near(prefix.children[1].props.x,resolved.x+glyph.x*scale(resolved))
  near(resolved.data:length(),stutterShape.path:length())
  if frame==30 or frame==45 or frame==60 then
    assert(opacity(prefix.props)==1 and opacity(resolved)==0,'missed a prefix stutter pulse')
  elseif frame==29 or frame==59 then
    assert(opacity(prefix.props)==0 and opacity(resolved)==0,'expected a gap between prefix pulses')
  elseif frame>=90 then
    assert(opacity(prefix.props)==0 and opacity(resolved)==1,'the word did not resolve')
  end

  if frame==45 then
    assert(opacity(get('upper-credit'))==1 and opacity(get('credit1'))>0 and opacity(get('credit2'))==0)
  elseif frame>=135 then
    assert(centerX(get('credit1'))<centerX(get('credit2')) and centerX(get('credit2'))<centerX(get('credit3')))
    for _,id in ipairs{'upper-credit','credit1','credit2','credit3','lower-credit'} do
      assert(opacity(get(id))==1,'credit lockup did not settle')
    end
  end
  return tree
end
return demo
