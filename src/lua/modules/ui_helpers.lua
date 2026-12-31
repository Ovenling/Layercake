
return function(M,H,D)
local U=require('layercake.motion_props_helpers')(M,H)
local UI={U=U}
local common={x=true,y=true,width=true,height=true,opacity=true,name=true,font_family=true,
              accent=true,show_cursor=true,at=true,duration=true,progress=true}

function UI.ease(p,a,b) return U.smooth((p-a)/(b-a)) end
function UI.mix(a,b,u) return a+(b-a)*u end

-- Lucide paths share a 24-unit view box. Keep each icon's stroke addressable.
function UI.icon(g,key,symbol,cx,cy,size,color,animate)
  local outline,filled=M._lucide_path(symbol)
  local icon=g:group(key..'_icon_group',{x=cx-size/2,y=cy-size/2,scale=size/24})
  local node=icon:path(key,outline,nil,{stroke=color,stroke_width=1.9,stroke_cap='round'},animate)
  if filled then
    icon:path(key..'_solid',filled,color,nil,animate and function(v)
      local props=animate(v)
      return {fill=props.stroke or color,opacity=props.opacity or 1}
    end)
  end
  return node
end

function UI.pointer(g,key,position)
  local pointer=g:group(key,nil,function(v)
    local p=position(v)
    return {x=p.x,y=p.y,opacity=v.show_cursor and (p.opacity or 1) or 0,
            scale=1-.15*U.clamp(p.press or 0)}
  end)
  local arrow='M0 0 L10 31 L15 21 L24 32 L30 27 L20 16 L32 13 Z'
  pointer:path(key..'_shadow',arrow,'#57040C19',{x=1,y=3,stroke='#44040C19',stroke_width=4})
  pointer:path(key..'_arrow',arrow,'#FFFFFF',{stroke='#172236',stroke_width=2.4})
  return pointer
end

-- Compute exactly one normalized view per sample, even when many retained
-- nodes share an animated row, pointer or selection. No playback history.
function UI.builder(dw,dh,allowed,prepare,draw,fixed)
  return function(parent,o,t)
    local first
    local function view(s,ctx,w,h,initial)
      for k in pairs(s) do
        assert(common[k] or allowed[k],'unsupported UI option: '..tostring(k))
      end
      local v={p=U.progress(s,ctx,4.6,.2),accent=U.color(s.accent,t.accent),
               show_cursor=U.boolean(s.show_cursor,'show_cursor',true)}
      prepare(s,v,t,initial)
      if not first then first=v end
      return v
    end
    local function create(clip,w,h) return D.stage(clip,w,h,dw,dh) end
    local function connect(parts,bind,w,h,initial)
      draw(D.canvas(parts,bind,initial.font_family or t.font_family),t,first)
    end
    return U.build(parent,o,t,dw,dh,64,36,view,create,connect,fixed)
  end
end
return UI
end
