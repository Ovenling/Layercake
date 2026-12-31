local lc = Layercake
local function near(a, b)
  assert(math.abs(a-b) < 1e-6, tostring(a) .. " ~= " .. tostring(b))
end
local card, title, subtitle, footer
local short = "A short heading"
local long = "A longer heading that wraps onto several lines when its card becomes narrower."
local composition = lc.composition {
  setup = function(scene)
    card = scene:rectangle {x=30, y=20, width=420, fill="#19263b", radius=12}
    title = card:text {text=short, font_size=30, line_height=36, font_weight=700}
    subtitle = card:text {text="Accents é, emoji 👩‍💻 and wrapping stay intact.", font_size=20, line_height=26}
    footer = card:rectangle {height=6, width=100, fill="#59dbb9"}
    card:layout("stack", {auto=true, padding=20, gap=12})
    return function(ctx)
      card:set {width=ctx.frame>=120 and 260 or 420}
      title:set {text=ctx.frame>=60 and long or short, y=ctx.frame/60*3}
      subtitle:set {font_size=ctx.frame>=120 and 24 or 20}
    end
  end,
}
local function render(frame)
  return composition.render(frame, {}, {width=480,height=600,fps=60}).children[1]
end
local first = render(0)
local second = render(60)
local narrow = render(120)
local again = render(60)
assert(second.props.height > first.props.height, "longer copy must grow the card")
assert(narrow.props.height > second.props.height, "narrower width must grow the card")
near(second.props.height, again.props.height)
for i=1,3 do
  near(second.children[i].props.y, again.children[i].props.y)
  near(second.children[i].props.height, again.children[i].props.height)
end
local a, b, c = second.children[1].props, second.children[2].props, second.children[3].props
near(a.width,380); near(a.x,20); near(a.y,23)
near(b.y,20+a.height+12) -- animated offsets do not move siblings
near(c.y,b.y+b.height+12)
near(second.props.height,c.y+c.height+20)
assert(a.wrap=="none" and a.text:find("\n"), "snapshot must use measured line breaks")
assert(title.props.text==long and title.props.height==nil and title.props.width==nil,
       "layout must preserve authored text and automatic dimensions")
assert(card.props.height==nil and subtitle.props.y==nil, "layout leaked into authored properties")
near(card.props.x,30);near(card.props.y,20)

-- Unchanged text measurements are reused even while a position animates.
local original, calls = lc.text.measure_text, 0
lc.text.measure_text = function(...) calls=calls+1; return original(...) end
render(61); render(62)
assert(calls==0, "position-only updates should reuse text measurements")
lc.text.measure_text = original

-- Nested cards and row allocation: a fixed icon plus a flexible text column.
local nested = lc.composition {setup=function(scene)
  local row = scene:rectangle {width=300, fill="#ffffff"}
  row:rectangle {width=32,height=32}
  local column = row:group {}
  column:text {text=long,font_size=22,line_height=28}
  column:text {text="Footer",font_size=16,line_height=20}
  column:layout("stack",{auto=true,gap=8})
  row:layout("stack",{auto=true,direction="row",padding=16,gap=12})
end}
local row = nested.render(0,{}, {width=800,height=600,fps=60}).children[1]
local column = row.children[2]
near(column.props.width,224);near(column.props.x,60)
near(column.children[2].props.y,column.children[1].props.height+8)
near(row.props.height, column.props.height+32)

-- Stretch measures at the final width, including nested containers.
local stretched = lc.composition {setup=function(scene)
  local grid = scene:group {width=500}
  for i=1,2 do
    local cell = grid:rectangle {width=80,fill="#ffffff"}
    cell:text {text=i==1 and long or "Short",font_size=20,line_height=25}
    cell:layout("stack",{auto=true,padding=10})
  end
  grid:layout("grid",{auto=true,columns=2,gap=20,align_x="stretch",align_y="stretch"})
end}
local grid = stretched.render(0,{}, {width=800,height=600,fps=60}).children[1]
near(grid.children[1].props.width,240)
near(grid.children[1].children[1].props.width,220)
near(grid.children[1].props.height,grid.children[2].props.height)
near(grid.props.height,grid.children[1].props.height)

-- Explicit heights, empty text, line limits, hidden children and opt-out.
local fixed = lc.composition {setup=function(scene)
  local group = scene:group {width=300}
  group:text {text="",font_size=20}
  group:text {text=long,font_size=20,height=75}
  group:text {text="one\ntwo\nthree",font_size=20,line_height=25,max_lines=2}:show(false)
  group:layout("stack",{auto=true,gap=10})
  local unmanaged=scene:group{}
  unmanaged:text {text="unmanaged"}
  local once=scene:group{}
  once:rectangle {width=25,height=30}
  once:layout("stack",{auto=true})
  once:layout("stack",{gap=10})
end}
local tree = fixed.render(0,{}, {width=800,height=600,fps=60})
local group = tree.children[1]
near(group.children[1].props.height,0)
near(group.children[2].props.height,75)
near(group.children[3].props.height,50)
near(group.props.height,145)
assert((group.children[3] --[[@as Layercake.FixtureNode]])._layercake_hidden and group.children[3].props.text=="one\ntwo")
assert(tree.children[2].children[1].props.width==nil, "unmanaged text was resized")
assert(tree.children[3].props.width==nil, "one-shot layout failed to disable automatic layout")

local distributed = lc.composition {setup=function(scene)
  local row=scene:group {width=300}
  row:rectangle {width=20,height=10}
  row:rectangle {width=30,height=15}
  row:layout("distribute",{auto=true,direction="row",padding=10})
end}
local distribution=distributed.render(0,{}, {width=800,height=600,fps=60}).children[1]
near(distribution.children[1].props.x,10);near(distribution.children[2].props.x,260)
near(distribution.props.height,35)

-- Property tracks run before measurement, including within timed sequences.
local tracked = lc.composition {setup=function(scene)
  local stage=scene:sequence {start=1,duration=3}
  local box=stage:rectangle {width=220,fill="#ffffff"}
  local text=box:text {font_size=20,line_height=25}
  box:layout("stack",{auto=true,padding=10})
  stage:animate(text, {
    text={{at=0,value="one"},{at=1,value="one\ntwo\nthree"}},
    y={{at=0,value=30},{at=1,value=0}},
    font_size={{at=0,value=20},{at=1,value=21}},
    font_weight={{at=0,value=400},{at=1,value=401}},
  })
end}
local function trackFrame(frame)
  return tracked.render(frame,{}, {width=800,height=600,fps=60}).children[1].children[1]
end
local before,after,back=trackFrame(60),trackFrame(120),trackFrame(60)
local between=trackFrame(90)
near(between.children[1].props["font-size"],20.5)
near(between.children[1].props["font-weight"],400.5)
near(before.props.height,45);near(after.props.height,95);near(back.props.height,45)
near(before.children[1].props.y,40);near(after.children[1].props.y,10)

for _, options in ipairs{{auto="yes"},{auto=true,padding=-1},{auto=true,gap=math.huge}} do
  assert(not pcall(function() card:layout("stack",options) end))
end
assert(not pcall(function() title:layout("stack",{auto=true}) end))
assert(not pcall(function()
  local invalid=lc.composition {setup=function(scene)
    local zero=scene:group {width=0}
    zero:text {text="no room"}
    zero:layout("stack",{auto=true})
  end}
  invalid.render(0,{}, {width=800,height=600,fps=60})
end))
return composition
