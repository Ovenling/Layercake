local M,C=Layercake --[[@as Layercake.FixtureApi]],Layercake.components
local names={'price_tag','barcode','review_summary'}
local minimum={price_tag={240,180},barcode={226,150},review_summary={280,220}}
local props={}
local zero
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b,k)assert(math.abs(a-b)<.001,k..': '..tostring(a)..' / '..tostring(b))end
-- 4006381333931: leading 4 uses L G L L G G; right six use R.
local expectedBits='101'..'0001101'..'0100111'..'0101111'..'0111101'..'0001001'..'0110011'..
 '01010'..'1000010'..'1000010'..'1000010'..'1110100'..'1000010'..'1100110'..'101'
assert(#expectedBits==95)
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 local progress=M.state.derived(function(ctx)return math.max(0,math.min(1,ctx.time/3))end)
 for _,name in ipairs(names)do
  assert(type(C[name])=='function','missing commerce component: '..name)
  local default=C[name](scene,{x=8000})
  assert(default.root.type=='Group','default must construct retained native content')
  local large=C[name](scene,{x=16000,width=4096,height=4096})
  assert(large.layout.width==4096 and large.layout.height==4096)
  local small=C[name](scene,{x=20000,width=minimum[name][1],height=minimum[name][2]})
  assert(small.layout.width==minimum[name][1] and small.layout.height==minimum[name][2],'legal minimum did not fit')
  props[name]=C[name](scene,{x=1000,width=600,height=340,progress=progress})
  local before=#scene.children
  for _,invalid in ipairs{{width=-1},{height=math.huge},{progress=0/0},{progress=1.1},{color='invalid color'},
   {font_size=12.5},{font_family=4},{title=string.char(255)}}do
   assert(not pcall(function()C[name](scene,invalid)end),name..' accepted invalid construction')
   assert(#scene.children==before,name..' invalid construction attached native nodes')
  end
  for _,patch in ipairs{{width=601},{height=341},{font_size=24},{progress=-1},{color='invalid color'}}do
   assert(not pcall(function()props[name]:set_state(patch)end),name..' accepted invalid state')
  end
 end
 props.price_tag=C.price_tag(scene,{x=1000,width=600,height=340,price_cents=105,old_price_cents=249,currency='GBP',tilt=12,progress=progress})
 local tw,th=391,195.5
 assert(not props.price_tag.parts.shape:contains_rect(tw*.105-.5,th*.5-.5,1,1),'punched hole was filled')
 assert(props.price_tag.parts.shape:contains_rect(tw*.3,th*.4,10,10),'tag body is missing')
 props.barcode=C.barcode(scene,{x=1000,width=600,height=340,code='400638133393',progress=progress})
 props.review_summary=C.review_summary(scene,{x=20,y=10,width=600,height=340,counts={1,2,3,4,5},progress=progress})
 zero=C.review_summary(scene,{x=1000,counts={0,0,0,0,0}})
 local gs1=C.barcode(scene,{x=1000,code='629104150021'})
 assert(get(gs1.parts.digits[13],'text')=='3','GS1 example check digit is wrong')
 local before=#scene.children
 local bad={
  price_tag={{currency='JPY'},{price_cents=1.5},{price_cents=-1},{tilt=90},{old_price_cents=1}},
  barcode={{code='4006381333932'},{code='40063813339x'},{code=400638133393},{code='123'}},
  review_summary={{counts=false},{counts={1,2,3,4}},{counts={1,2,-1,4,5}},{counts={1,2,3.5,4,5}},{counts={1,2,3,4,math.huge}}},
 }
 for name,patches in pairs(bad)do for _,patch in ipairs(patches)do
  assert(not pcall(function()C[name](scene,patch)end),name..' accepted invalid domain data')
  assert(#scene.children==before,name..' invalid data attached native nodes')
  assert(not pcall(function()props[name]:set_state(patch)end),name..' invalid patch was not rejected')
 end end
 for _,name in ipairs(names)do
  assert(not pcall(function()props[name]:set_state{title=string.rep('a',65537)}end),'oversized text accepted')
 end

end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition);local p=math.max(0,math.min(1,frame/90))
 assert(get(props.price_tag.parts.price,'text')=='£1.05','tag cents were rounded incorrectly')
 for _,name in ipairs{'price_tag'}do local part=props[name].parts
  local measured=M.text.measure_text(get(part.old_price,'text'),{width=100000,font_size=get(part.old_price,'font_size'),font_family=get(part.old_price,'font_family'),font_weight=get(part.old_price,'font_weight'),wrap='none'})
  near(M._path_from_svg(get(part.old_strike,'data')):bounds().width,measured.width,name..' old-price strike must match fitted text')
 end
 near(get(props.price_tag.parts.tag,'rotation'),12,'authored tag tilt')
 assert(get(props.review_summary.parts.score,'text')=='3.7','weighted review mean is wrong')
 assert(get(props.review_summary.parts.total,'text')=='15 reviews','review total is wrong')
 assert(get(zero.parts.score,'text')=='—' and get(zero.parts.total,'text')=='No reviews yet','zero-review state is misleading')
 near(get(props.review_summary.parts.rows[5].bar,'width'),600*.40*(5/15)*p,'five-star proportional share')
 for i=1,95 do
  near(get(props.barcode.parts.bars[i],'opacity'),tonumber(expectedBits:sub(i,i)),'EAN-13 module '..i)
 end
 assert(get(props.barcode.parts.digits[13],'text')=='1','derived EAN-13 check digit is wrong')
 near(get(props.barcode.parts.reveal,'width'),props.barcode.layout.symbol_width*p,'barcode reveal changed symbol scale')
 local x1=get(props.barcode.parts.bars[1],'x');local mw=get(props.barcode.parts.bars[1],'width')
 near(x1,11*mw,'left quiet zone')
 near(props.barcode.layout.symbol_width-get(props.barcode.parts.bars[95],'x')-mw,7*mw,'right quiet zone')
 near(get(props.barcode.parts.bars[1],'height')-get(props.barcode.parts.bars[4],'height'),5*mw,'guard extension')
 return tree
end
return demo
