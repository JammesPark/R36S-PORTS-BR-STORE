local T=require("ui.theme")
local M={}
local PAGES={frame="ui.frame_recovered_pages",rebel="ui.rebel_recovered_pages",aurora="ui.aurora_recovered_pages",metro360="ui.aurora_recovered_pages"}
function M.get()
 local path=PAGES[T.style.layout or ""]
 return path and require(path) or nil
end
return M
