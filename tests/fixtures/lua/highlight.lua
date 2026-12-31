local lc = Layercake
 for _, fn in ipairs {lc.text.highlight_code, lc.text.code_languages, lc.text.code_themes} do
   assert(debug.getinfo(fn).what == "C")
 end
 assert(#lc.text.code_languages() > 100 and #lc.text.code_themes() > 1)
 local result = lc.text.highlight_code("--[[ comment\ncontinued\n]]\nlocal x = 42\n", {language="lua"})
 assert(#result.lines == 5 and result.lines[5].text == "")
 assert(result.lines[2].tokens[1].type == "comment")
 local fresh = lc.text.highlight_code("local x = 42")
 assert(fresh.lines[1].tokens[1].type == "keyword")
 local cpp = lc.text.highlight_code("/* start\nstill comment\n*/", {language="cpp"})
 assert(cpp.lines[2].tokens[1].type == "comment")
 local tsx = lc.text.highlight_code('const x = <List title="Hi" />;', {language="tsx"})
 assert(tsx.language ~= "text")
 local source = 'local x = "hé 😀 <b>&"\t-- comment\r\n'
 local unicode = lc.text.highlight_code(source)
 local line, joined, offset = unicode.lines[1], "", 0
 for _, token in ipairs(line.tokens) do
   assert(token.offset == offset and token.length == #token.text)
   joined = joined .. token.text
   offset = offset + token.length
 end
 assert(joined == source:sub(1, -3))
 assert(line.html:find("&lt;b&gt;&amp;", 1, true))
 assert(not line.html:find("<b>&", 1, true)) -- source markup is escaped; generated bold tags are allowed
 assert(#unicode.lines == 2)
 for _, opts in ipairs {{language="not-a-language"}, {theme="not-a-theme"}, {tab_size=0}, {tab_size=1.5}, {language=42}} do
   assert(not pcall(lc.text.highlight_code, "x", opts))
 end
 assert(lc.text.highlight_code("<b>", {language="text"}).lines[1].tokens[1].type == "normal")
 return lc.composition {setup=function(scene) scene:text {text="passed"} end}
