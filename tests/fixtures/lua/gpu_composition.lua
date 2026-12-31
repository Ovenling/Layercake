local function rectangle(x,y,w,h,color,extra)
 local p={x=x,y=y,width=w,height=h,fill=color}
 for k,v in pairs(extra or {})do p[k]=v end
 return {type='Rectangle',props=p}
end
return {render=function(f,props)
 local kind=props.case or 'scale'
 local nodes={}
 if kind=='3d-blend' then return {type='Scene',children={{type='Scene3D',props={width=320,height=180,['blend-mode']='difference'}}}} end
 if kind=='glyph-shaping' then
  for variant=0,11 do for copy=0,1 do
   nodes[#nodes+1]={type='Text',props={
    text=f==5 and 'ffi' or 'office',x=copy*160,y=variant*14,width=variant%2==0 and 12 or 150,height=23,
    ['font-family']=f==4 and 'monospace' or variant%2==0 and 'serif' or 'sans-serif',
    ['font-size']=10+variant%3,['font-weight']=variant%2==0 and 400 or 700,
    ['font-style']=variant%3==0 and 'italic' or 'normal',['letter-spacing']=variant%3*.4,
    ['wrap']=variant%2==0 and 'word' or 'none',['line-height']=variant%2==0 and 18 or 0,
    ['text-align']=f==3 and 'right' or variant%2==0 and 'center' or 'left',
    ['vertical-align']=variant%2==0 and 'bottom' or 'center',
    -- Exercise independent compositor sources rather than the all-normal direct path.
    ['blend-mode']=variant==0 and copy==0 and 'difference' or 'normal',
    color=f==2 and '#8080a0ff' or copy==0 and '#f05020' or '#80a0ff',
    opacity=f==1 and .35 or 1}}
  end end
  return {type='Scene',children=nodes}
 end
 if kind:sub(1,5)=='glyph' then
  local text='office ffi Ж α words wrap'
  local type=kind=='glyph-rich' and 'RichText' or 'Text'
  if kind=='glyph-rich' then text='<u>office</u> <b>ffi</b>' end
  if kind=='glyph-emoji' then text='😀 office' end
  if kind=='glyph-empty' then text=f==2 and '' or 'office' end
  local p={text=text,width=210,height=120,x=30,y=20,['font-size']=f==4 and 26 or 22,
   ['font-family']='sans-serif',['wrap']='word',color=f==1 and '#00000000' or f==2 and '#f05020' or f==3 and '#8080a0ff' or '#80a0ff'}
  if f==5 then p.text=p.text..' changed';p.wrap='none' end
  if kind=='glyph-selector' then p['selector-unit']='word';p['animate-color']='#f05020';p['selector-end']=f*20 end
  nodes={{type=type,props=p}}
  if kind=='glyph-replace' and f==3 then nodes={} end
  return {type='Scene',children=nodes}
 end
 if kind=='scale' or kind=='nested' or kind=='retained' then
  for i=0,99 do nodes[#nodes+1]={type='Text',props={text='ff',x=i%10*28,y=math.floor(i/10)*16,width=25,height=19.5,['font-size']=13,['font-weight']=500,color=kind=='retained' and (f==2 and '#ed6030' or '#809abc') or '#809abc'}} end
  nodes[#nodes+1]=rectangle(45,20,190,120,'#f08050',{['blend-mode']='difference'})
 else
  nodes={rectangle(0,0,320,180,'#234567'),rectangle(8,8,170,130,'#bf5020',{opacity=.55}),
         rectangle(95,35,170,120,'#2080cf',{opacity=.65,rotation=3})}
  if kind=='blend' then nodes[#nodes+1]=rectangle(35,25,200,130,'#cfa868',{['blend-mode']=props.mode,opacity=.7})
  elseif kind=='matte' then
   nodes[#nodes+1]=rectangle(55,25,130,125,'#a06030',{['track-matte']='m',['matte-mode']=props.mode})
   nodes[#nodes+1]=rectangle(20,10,90,75,'#c080e0',{['layer-id']='m'})
   nodes[#nodes+1]=rectangle(110,55,135,100,'#8090b0',{['layer-id']='m',['matte-visible']=f%2==1})
  elseif kind=='missing' then nodes[3].props['track-matte']='absent'
  elseif kind=='transition' then
   nodes[2].props['blend-mode']=f%2==0 and 'difference' or 'normal'
   nodes[3].props['layer-id']='m';nodes[3].props['matte-visible']=f%3==0
   nodes[2].props['track-matte']=f%3==0 and 'm' or nil
   if f%2==1 then nodes[3]={type='Text',props={text='retained',x=60,y=75,width=130,height=40,['font-size']=24,color='#eeeecc'}} end
  elseif kind=='clip' then
   nodes[2]={type='Clip',props={x=30,y=25,width=140,height=100,rotation=-4},children={nodes[2]}}
   nodes[3].props['blend-mode']='difference'
  elseif kind=='effects' then
   nodes[2].props.effects={{type='blur',radius=2}}
   nodes[3].props['blend-mode']='difference'
  else nodes[3].props['blend-mode']='difference' end
 end
 if kind=='retained' then nodes={{type='Group',props={opacity=f==3 and .45 or 1},children=nodes}} end
 if kind=='nested' or kind=='retained' then nodes={{type='Shader',props={width=kind=='retained' and f==4 and 290 or 320,height=180,source='layercake://shaders/passthrough.frag'},children=nodes}} end
 return {type='Scene',children=nodes}
end}
