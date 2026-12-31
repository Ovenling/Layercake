local cases={}
local variants={
  {},{seed=7},{seed=7.0},{seed='7'},{seed='café\0pen'},
  {roughness=.01},{roughness=12},{width=.004,height=.003,roughness=12},
  {width=1200,height=900},{width=10000,height=6000,roughness=12},
  {width=101.0,height=55.0,radius=9},{width=81.25,height=33.5,radius=10000},
}
for _,kind in ipairs{'arrow','circle','ellipse','highlight','callout'} do
  for _,variant in ipairs(variants) do
    local c={kind=kind,width=160,height=kind=='arrow' and 0 or 80,roughness=1.8,
      seed='annotation',head_size=12,radius=0,label_height=48}
    for k,v in pairs(variant) do c[k]=v end
    if kind=='circle' then c.height=c.width end
    if kind=='callout' then c.text='Detail' end
    cases[#cases+1]=c
  end
end
for _,c in ipairs{
  {kind='arrow',width=0,height=160,head_size=128},
  {kind='arrow',width=.0001,height=0,head_size=.001},
  {kind='callout',width=0,height=80,label_height=.001,text='Vertical'},
  {kind='callout',width=80,height=0,label_height=128,text='Horizontal'},
  {kind='highlight',width=80,height=40,radius=12},
  {kind='ellipse',width=.001,height=400},
} do
  c.seed=c.seed or -2.5;c.roughness=c.roughness or 1.8
  c.head_size=c.head_size or 12;c.radius=c.radius or 0;c.label_height=c.label_height or 48
  cases[#cases+1]=c
end
return cases
