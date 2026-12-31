local lc=Layercake
for _,fn in ipairs{lc.text.text_reveal,lc.text.typewriter,lc.text.cursor_blink} do assert(debug.getinfo(fn).what=="C") end
local text="Aé é👩‍💻🇷🇸!"
local units={"A","é"," ","é","👩‍💻","🇷🇸","!"}
local prefix=""
assert(lc.text.text_reveal(text,-1)=="")
for i,unit in ipairs(units) do prefix=prefix..unit;assert(lc.text.typewriter(text,i,{stagger=1})==prefix, i.." got "..lc.text.typewriter(text,i,{stagger=1}).." expected "..prefix) end
assert(lc.text.text_reveal(text,1)==text and lc.text.text_reveal(text,2)==text)
assert(lc.text.text_reveal("",.5)=="")
assert(lc.text.typewriter("👍🏽!",1,{stagger=1})=="👍🏽")
assert(lc.text.typewriter("🇷🇸🇫🇷!",1,{stagger=1})=="🇷🇸")
assert(lc.text.typewriter("🇷🇸🇫🇷!",2,{stagger=1})=="🇷🇸🇫🇷")
assert(lc.text.typewriter("a\r\nb",2,{stagger=1})=="a\r\n")
assert(lc.text.text_reveal("  Hello, 世界!",.5,"word")=="  Hello, ", "word got ["..lc.text.text_reveal("  Hello, 世界!",.5,"word").."]")
assert(lc.text.text_reveal("one\n\ttwo!",.5,"word")=="one\n\t")
assert(lc.text.text_reveal("...",1,"word")=="...")
assert(lc.text.typewriter("abcd",1.5,{start=1,duration=1})=="ab")
assert(lc.text.typewriter("abcd",1,{start=1,duration=0})=="abcd")
assert(lc.text.typewriter("abcd",.9,{start=1,duration=0})=="")
assert(lc.text.typewriter("ab",0,{cursor=true})=="|")
assert(lc.text.typewriter("ab",.5,{cursor=true})=="a")
assert(lc.text.typewriter("ab",1,{cursor="▌"})=="ab▌")
assert(lc.text.typewriter("ab",-1,{cursor=true})=="")
assert(lc.text.cursor_blink(0) and not lc.text.cursor_blink(.5) and lc.text.cursor_blink(1))
assert(not lc.text.cursor_blink(-.1) and lc.text.cursor_blink(-.75))
assert(not lc.text.cursor_blink(0,1,0) and lc.text.cursor_blink(.99,1,1))
local options={start=1,stagger=.25,cursor="▌",mode="word"}
local first=lc.text.typewriter("one two three",1.5,options)
lc.text.typewriter("one two three",4,options)
assert(lc.text.typewriter("one two three",1.5,options)==first)
for _,bad in ipairs{{duration=-1},{stagger=0},{duration=1,stagger=.1},{cursor_period=0},{cursor_duty=2},{mode="byte"},{start=0/0}} do
 assert(not pcall(lc.text.typewriter,"abc",1,bad))
end
assert(not pcall(lc.text.text_reveal,"abc",math.huge))
assert(not pcall(lc.text.text_reveal,string.char(255),.5))
assert(not pcall(lc.text.typewriter,"abc",1,{cursor=string.char(255)}))
assert(not pcall(lc.text.cursor_blink,1,-1))
return lc.composition{setup=function(scene)
 local label=scene:text{}
 return function(ctx)label:set{text=lc.text.typewriter("Aé👩‍💻!",ctx.time,{stagger=.25})}end
end}
