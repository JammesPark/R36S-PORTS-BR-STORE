-- Load screen modules only on first use. Known names only; cache successful loads.
local M={}
function M.new(names,loader)
  local allowed={}
  for _,name in ipairs(names) do allowed[name]=true end
  loader=loader or function(name) return require("ui.screens."..name) end
  return setmetatable({},{
    __index=function(self,name)
      if not allowed[name] then return nil end
      local screen=loader(name)
      assert(type(screen)=="table","invalid screen: "..name)
      rawset(self,name,screen)
      return screen
    end
  })
end
return M
