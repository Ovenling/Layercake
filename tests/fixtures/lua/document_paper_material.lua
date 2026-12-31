-- Flat source colors isolate material tint, lighting, shadow, and endpoint behavior.
---@class DocumentPaperMaterial.TransitionEffect
---@field type 'scene-transition-pair'
---@field style 'page_curl'
---@field progress Layercake.NumberValue
---@field corner 'bottom_right'|'bottom_left'|'top_right'|'top_left'
---@field ["curl-radius"] number
---@field paper boolean
---@field ["paper-color"] string
---@field ["paper-shadow"] number
---@field ["paper-thickness"] number
---@field ["paper-translucency"] number

---@class DocumentPaperMaterial.GroupOptions
---@field width number
---@field height number
---@field blend_mode 'scene-transition'
---@field effects DocumentPaperMaterial.TransitionEffect[]

local M=Layercake
return M.composition{width=240,height=160,fps=30,duration_in_frames=240,
 inputs={paper=M.inputs.boolean{default=true},shadow=M.inputs.number{default=.35,min=0,max=1},
  translucency=M.inputs.number{default=.025,min=0,max=1},thickness=M.inputs.number{default=.002,min=0,max=.02},
  corner=M.inputs.enum{default='bottom_right',choices={'bottom_right','bottom_left','top_right','top_left'}}},
 setup=function(scene,inputs)
  local progress=M.state.derived(function(ctx)return math.max(0,math.min(1,ctx.time/2))end)
  local outgoing=scene:group{width=240,height=160,effects={{type='color'}}}
  outgoing:rectangle{width=240,height=160,fill='#704020'}
  ---@type DocumentPaperMaterial.GroupOptions
  local incomingOptions={width=240,height=160,blend_mode='scene-transition',effects={{type='scene-transition-pair',style='page_curl',progress=progress,
   corner=inputs.corner,['curl-radius']=.16,paper=inputs.paper,['paper-color']='#806040',
   ['paper-shadow']=inputs.shadow,['paper-thickness']=inputs.thickness,['paper-translucency']=inputs.translucency}}}
  -- Exercise the renderer's internal transition protocol directly.
  local incoming=scene:group(incomingOptions --[[@as Layercake.GroupOptions]])
  incoming:rectangle{width=240,height=160,fill='#205070'}
 end}
