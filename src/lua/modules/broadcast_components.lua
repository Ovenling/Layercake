
return function(M,H)
local R=H.R
local named,root,component,rect,label,line,finite=H.named,H.root,H.component,H.rect,H.label,H.line,H.finite
local function positive(v,k,d) v=finite(v,k,d);assert(v>0,k..' must be positive');return v end
local function nonnegative(v,k,d) v=finite(v,k,d);assert(v>=0,k..' must be nonnegative');return v end
local function unit(v,k,d) v=finite(v,k,d);assert(v>=0 and v<=1,k..' must be 0 to 1');return v end
local function str(v,k,d) if v==nil then return d or '' end;assert(type(v)=='string',k..' must be a string');return v end
local function integer(v,k,d,lo,hi) v=finite(v,k,d);assert(v%1==0 and v>=lo and v<=hi,k..' out of range');return v end
local function color(v,d) return M.text._math_color(str(v,'color',d)) end
local function fixed(s,o,extra)
 for _,k in ipairs{'width','height','font_size','font_family'} do assert(s[k]==o[k],k..' is fixed') end
 for _,k in ipairs(extra or {}) do assert(s[k]==o[k],k..' is fixed') end
end
local function dimensions(s,dw,dh,mw,mh)
 local w,h=positive(s.width,'width',dw),positive(s.height,'height',dh)
 assert(w>=mw and h>=mh,'component dimensions are too small');return w,h
end
local function style(s,t,default)
 return integer(s.font_size,'font_size',default,1,4096),str(s.font_family,'font_family',t.font_family)
end
local function fmt(value) value=nonnegative(value,'count',0);return M.text.format_number(math.floor(value),{grouping=true,decimals=0}) end
local function text(parent,t,px,weight)
 local n=label(parent,'',0,0,1,1,t,px,t.foreground,{font_weight=weight or 500});n:set{vertical_align='top'};return n
end
local function textAttrs(value,x,y,w,h,px,family,ink,align)
 return {text=value,x=x,y=y,width=w,height=h,font_size=px,font_family=family,color=ink,text_align=align or 'left',vertical_align='center'}
end
local function mediaSource(a)
 assert(a.content==nil or type(a.content)=='function','content must be a callback')
 assert(a.src==nil or type(a.src)=='string' and a.src:find('%S'),'src must be a nonempty image source')
 assert(not (a.content and a.src),'choose content or src')
 assert(a.fit==nil or a.fit=='cover' or a.fit=='contain','fit must be cover or contain')
 if a.src then
  local source=M._resolved_assets and M._resolved_assets[a.src] or a.src
  assert(not source:match('^https?://'),'remote media require declared assets')
  local info=M._image_info(source);assert(type(info)=='table',info)
  return source
 end
end
local function mediaFixed(a,b)
 assert(a.content==b.content and a.src==b.src and a.fit==b.fit,'media content, source and fit are fixed')
end
local function mediaSlot(parent,a,w,h)
 local p={root=parent:clip{width=w,height=h}}
 -- A normal native group carries the complete add/charts/diagrams namespaces.
 -- The callback runs once; every nested component retains its own reactive view.
 p.content=p.root:group{width=w,height=h}
 if a.content then a.content(p.content,w,h)
 elseif a.src then p.image=p.content:image{src=mediaSource(a),width=w,height=h,fit=a.fit or 'cover'} end
 return p
end

named('social_post',function(parent,o,t)
 local init=R.resolve(o);local w,h=dimensions(init,480,460,240,280);local font,family=style(init,t,18)
 local media=init.media;if media==nil then media={id='media'} end
 if media then assert(type(media)=='table','media must be a record or false');mediaSource(media) end
 local mediaHeight=media and positive(init.media_height,'media_height',math.min(h*.4,h-176)) or 0
 local bodyH=h-136-mediaHeight-(media and 16 or 0);assert(bodyH>=24,'post leaves no body space')
 local avatar=init.avatar_src and mediaSource{src=init.avatar_src}
 local function compute(s)
  fixed(s,init,{'media_height','avatar_src'});local current=s.media;if current==nil then current={id='media'} end
  assert((current~=false)==(media~=false),'media presence is fixed');if media then assert(type(current)=='table','media must be a record');mediaFixed(current,media);assert(current.id==media.id,'media ID is fixed') end
  local body=str(s.body,'body','A little inspiration, a new idea, and a moment worth sharing.')
  local m=M.text.measure_text(body,{width=w-40,font_size=font,font_family=family,font_weight=500,line_height=font*1.4,wrap='word'})
  local author=str(s.author,'author','Ovenling Studio');local initials=str(s.initials,'initials',author:sub(1,(utf8.offset(author,2) or #author+1)-1):upper())
  return {author=author,handle=str(s.handle,'handle','@ovenling'),initials=initials,body=table.concat(m.lines,'\n'),height=m.height,
   y=-math.max(0,m.height-bodyH)*unit(s.body_scroll,'body_scroll',0),stats=fmt(s.likes)..' likes   ·   '..fmt(s.comments)..' comments   ·   '..fmt(s.shares)..' shares',
   fill=color(s.background_color,t.surface),ink=color(s.color,t.foreground),accent=color(s.accent,t.accent)}
 end
 compute(init)
 local n=root(parent,o,w,h);local parts={background=rect(n,0,0,w,h,t.surface,14)}
 parts.avatar=n:ellipse{x=20,y=18,width=42,height=42,fill=t.accent};parts.initials=text(n,t,18,700)
 if avatar then parts.avatar_clip=n:mask{x=20,y=18,width=42,height=42,shape='Ellipse'};parts.avatar_image=parts.avatar_clip:image{src=avatar,width=42,height=42,fit='cover'} end
 parts.author=text(n,t,18,700);parts.handle=text(n,t,13,500)
 parts.body_clip=n:clip{x=20,y=80,width=w-40,height=bodyH};parts.body=text(parts.body_clip,t,font,500)
 if media then parts.media=mediaSlot(n,media,w-40,mediaHeight);parts.media.root:set{x=20,y=80+bodyH+16} end
 parts.stats=text(n,t,12,500);parts.divider=line(n,20,h-46,w-20,h-46,t.border,1)
 local c,bind=component(n,parts,o,compute)
 bind(parts.background,function(v)return{fill=v.fill}end);bind(parts.avatar,function(v)return{fill=v.accent}end)
 bind(parts.initials,function(v)return textAttrs(v.initials,20,18,42,42,18,family,t.background,'center')end)
 bind(parts.author,function(v)return textAttrs(v.author,74,15,w-94,26,18,family,v.ink)end)
 bind(parts.handle,function(v)return textAttrs(v.handle,74,40,w-94,22,13,family,t.muted)end)
 bind(parts.body,function(v)return{text=v.body,x=0,y=v.y,width=w-40,height=v.height,line_height=font*1.4,font_family=family,color=v.ink,vertical_align='top'}end)
 bind(parts.stats,function(v)return textAttrs(v.stats,20,h-40,w-40,32,12,family,t.muted)end)
 return c
end)

end
