local M=Layercake
---@class CardProps: Layercake.ComponentProps
---@field title? string
---@field width? number
---@field mode? 'normal'|'compact'
local Card=M.component {
  defaults={title='Untitled',width=480,mode='normal'},
  ---@param props CardProps
  build=function(props)
    return M.add:group {width=props.width,children={
      M.add:text {ref='title',text=props.title},
      M.add:group {ref='inner',children={M.add:text {ref='label',text='Nested'}}},
    }}
  end,
}
local Imported=require('custom_card_module')
local Outer=M.component {build=function(props)
  return M.add:group {children={Imported {ref='inner',title='Imported'}}}
end}
local Wrapped=M.component {build=function(props) return Imported {title='Wrapped'} end}
---@param scene Layercake.Scene
local function draw(scene)
  local card=scene.add:component {Card,title='Welcome',x=80,mode='compact'}
  local completion_local=scene.add:component {Card, }
  local completion_import=scene.add:component {Imported, }
  local title = card.children.title
  local label = card.children.inner.children.label
  local imported=scene.add:component {Imported,title='Imported'}
  local imported_title = imported.children.title
  local group=scene.add:group {children={Card {ref='card',title='Nested'}}}
  local nested_title = group.children.card.children.title
  local imported_group=scene.add:group {children={M.add:component {Imported,ref='imported'}}}
  local imported_nested_title = imported_group.children.imported.children.title
  local outer=scene.add:component {Outer}
  local outer_title = outer.children.inner.children.title
  local wrapped=scene.add:component {Wrapped}
  local wrapped_title = wrapped.children.title
  local extended=scene.add:component {Card,children={M.add:text {ref='extra',text='Extra'}}}
  local extra_title = extended.children.extra
  local original_title = extended.children.title
  local extended_group=scene.add:group {children={Card {ref='card',children={M.add:text {ref='extra'}}}}}
  local nested_extra = extended_group.children.card.children.extra
  local extended_explicit=scene.add:group {children={M.add:component {Card,ref='card',children={M.add:text {ref='extra'}}}}}
  local nested_explicit_extra = extended_explicit.children.card.children.extra
  local extra_import=scene.add:component {Card,children={M.add:component {Imported,ref='extra'}}}
  local extra_import_title = extra_import.children.extra.children.title
  local Short=M.component {defaults={label='Default'},build=function(props) return M.add:text {text=props.label} end}
  local completion_defaults=scene.add:component {Short, }
  local deferred=Card {title='Deferred'}
  local deferred_title = deferred.children.title
  local bad=scene.add:component {Card,title=123} -- wrong_title
  local bad_mode=scene.add:component {Card,mode='invalid'} -- wrong_mode
  local bad_import=scene.add:component {Imported,title=123} -- wrong_import
  local bad_callable=Card {title=123} -- wrong_callable
  local bad_import_callable=Imported {title=123} -- wrong_import_callable
  local bad_defaults=Short {label=123} -- wrong_defaults_callable
  local missing_ref = card.children.missing
  scene.add:component {Card, ref='mounted', title='Mounted'}
  local mounted_title = scene.children.mounted.children.title
  local mounted_window = scene.add:component {
    M.component {build=function() return M.add:browser_window {} end},
    children={M.add:text {ref='content',text='Mounted content'}},
  }
  local mounted_content = mounted_window.parts.content.children.content
end
return M.composition {setup=draw}
