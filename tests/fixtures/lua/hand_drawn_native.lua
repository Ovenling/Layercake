local M=Layercake --[[@as Layercake.FixtureApi]]
local sample=M.geometry._hand_drawn
assert(type(sample)=='function','missing native hand-drawn path generator')
assert(debug.getinfo(sample).what=='C','hand-drawn curves must execute natively')
return M.composition {width=800,height=600,fps=60,duration_in_frames=360,setup=function(scene)
  local expected=require('hand_drawn_expected')
  for i,c in ipairs(require('hand_drawn_cases')) do
    local data=sample(c.kind,c.width,c.height,c.roughness,tostring(c.seed),c.head_size,c.radius,c.label_height)
    assert(type(data)=='string' and data==expected[i],'native path differs from saved Lua path '..i)
    local options={};for k,v in pairs(c) do options[k]=v end
    options.hand_drawn=true
    local node=scene:annotation(options)
    assert(node.children[1].props.data==expected[i],'annotation changed its path API or seeded geometry '..i)
    if c.kind=='highlight' then
      assert(node.children[2].props.data==data,'highlight fill and outline must share geometry')
    end
  end
  local function fails(message,...)
    local ok,err=pcall(sample,...)
    assert(not ok and tostring(err):find(message,1,true),'wrong path validation: '..tostring(err))
  end
  fails('unknown annotation kind','unknown',80,40,1.8,'pen',12,0,48)
  fails('numbers','arrow','80',40,1.8,'pen',12,0,48)
  fails('finite','arrow',80,math.huge,1.8,'pen',12,0,48)
  fails('dimensions','arrow',0,0,1.8,'pen',12,0,48)
  fails('dimensions','ellipse',0,40,1.8,'pen',12,0,48)
  fails('dimensions','circle',80,40,1.8,'pen',12,0,48)
  fails('roughness','arrow',80,40,13,'pen',12,0,48)
  fails('head size','arrow',80,40,1.8,'pen',0,0,48)
  fails('radius','highlight',80,40,1.8,'pen',12,-1,48)
  fails('label height','callout',80,40,1.8,'pen',12,0,0)
  fails('string','arrow',80,40,1.8,{},12,0,48)
  fails('finite','ellipse',1e308,1e308,1.8,'pen',12,0,48)
end}
