local M=Layercake
---@class ImportedCardProps: Layercake.ComponentProps
---@field title? string
return M.component {
  defaults={title='Untitled'},
  ---@param props ImportedCardProps
  build=function(props)
    return M.add:group {children={M.add:text {ref='title',text=props.title}}}
  end,
}
