local M={VISIBLE=5}
function M.clamp(sel,n) return math.max(1,math.min(tonumber(sel) or 1,n)) end
function M.first(sel,n)
  sel=M.clamp(sel,n)
  return math.floor((sel-1)/M.VISIBLE)*M.VISIBLE+1
end
return M
