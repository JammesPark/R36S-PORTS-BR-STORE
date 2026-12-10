-- Native system layouts keep their original modes; store themes offer shared 3D.
local M={}
M.ORDER={"list","grid","showcase","coverflow"}
local system={windows7=true,windowsvista=true,windowsxp=true,ubuntu=true,xbox360metro=true,seriesx=true,ps4=true,ps5=true}
function M.enabled(style) return true end
function M.has_3d(style) return not system[style and style.layout or ""] end
function M.order(style)
 local layout=style and style.layout
 if layout=="windows7" or layout=="windowsvista" then return {"list","grid"} end
 if layout=="xbox360metro" then return {"list","grid","showcase","native"} end
 if not M.has_3d(style) then return {"list","grid","showcase"} end
 return M.ORDER
end
function M.valid(v,style)
 for _,x in ipairs(M.order(style))do if x==v then return true end end
 return false
end
function M.key(style) return "port_view_v2_"..(style.layout or "default") end
function M.current(style,saved)
 if M.valid(saved,style) then return saved end
 if M.has_3d(style) then return "coverflow" end
 if style.layout=="xbox360metro" then return "native" end
 return "grid"
end
function M.next(v,d,style)
 d=d or 1;local modes=M.order(style)
 for i,x in ipairs(modes)do if x==v then return modes[(i-1+d)%#modes+1]end end
 return M.current(style or {},nil)
end
return M
