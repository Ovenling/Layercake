local lc, calls = Layercake, 0
 local native = lc.text.highlight_code
 lc.text.highlight_code = function(...) calls = calls + 1; return native(...) end
 return lc.composition {setup=function(scene)
   local code = scene:code {code="local x = 1\n-- second line", width=320, height=160}
   local first = code.lines[1]
   assert(first.children[1].props["font-ligatures"] == true)
   assert(calls == 1 and #code.lines == 2)
   code:set {x=10, opacity=.8, font_size=18}
   assert(calls == 1)
   code:set {code="local x = 2\n-- second line"}
   assert(calls == 2 and code.lines[1] == first)
   code:set {theme="light"}
   assert(calls == 3)
   code:set {code="local x = 2"}
   assert(#code.lines == 1)
   code:set {code="local x = 2\n-- restored"}
   assert(#code.lines == 2 and code.lines[1] == first)
   local expected = calls
   return function(ctx)
     code:set {x=ctx.frame, code="local x = 2\n-- restored"}
     code.lines[1]:set {opacity=ctx.frame/10}
     assert(calls == expected)
   end
 end}
