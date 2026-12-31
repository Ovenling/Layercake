local M=Layercake --[[@as Layercake.FixtureApi]]
local function prop(n,k)return n:_property_value(k)end
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  local theme={foreground='#ec246a',accent='#18d9b7',font_family='DejaVu Sans Mono'}
  local o={width=300,height=200,words={{text='MMMM',x=150,y=50}},font_size=30,period=4,fade_duration=2}
  local function check(c)
    assert(prop(c.parts.words[1].children[1],'fill')==M.text._math_color(theme.foreground),'radar ignored themed foreground')
    assert(prop(c.parts.beam,'stroke')==M.text._math_color(theme.accent),'radar ignored themed sweep accent')
    local shape=M.text.shapes('MMMM',{font_family=theme.font_family,font_size=30,font_weight=600})
    assert(math.abs(prop(c.parts.words[1],'width')-shape.ink_bounds.width)<1e-5,'radar ignored themed font family')
  end
  check(M.components.with_theme(theme).radar_text(scene,o))
  check(scene.add:with_theme(theme):radar_text(o))
  local options={};for k,v in pairs(o)do options[k]=v end;options.ref='scan'
  local host=scene.add:group{children={M.add:with_theme(theme):radar_text(options)}}
  ---@cast host Layercake.Group<{scan: Layercake.RadarText<Layercake.Children, Layercake.Parts>}>
  check(host.children.scan)
end}
return demo
