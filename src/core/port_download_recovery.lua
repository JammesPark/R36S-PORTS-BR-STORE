-- Missing completion is recoverable only after exact server length and a
-- stopped writer. Archive extraction must succeed without integrity warnings.
local M={}
function M.status(raw)
  if raw==nil then return nil end
  if type(raw)~="string" then return -1 end
  return tonumber(raw:match("^%s*(%d+)%s*$")) or -1
end
function M.complete(promoted_size,expected)
  return type(expected)=="number" and expected>0 and promoted_size==expected
end
function M.eligible(rc,signalled,promoted_size,expected)
  -- 143 may be our own TERM, but explicit errors or spontaneous termination
  -- are never reclassified as successful transfers.
  return M.complete(promoted_size,expected) and (rc==nil or (rc==143 and signalled==true))
end
function M.accept_format(fmt,sha)
  return fmt=="zip" or fmt=="7z" or fmt=="rar"
    or (type(sha)=="string" and #sha==64 and sha:match("^%x+$")~=nil)
end
-- An extractor warning can mean skipped files or failed integrity checks.
function M.extracted(code) return code==0 end
function M.safe_relative(path)
  if type(path)~="string" or path=="" or path:find("%c") then return false end
  path=path:gsub("\\","/")
  if path:sub(1,1)=="/" or path:match("^%a:") then return false end
  for part in path:gmatch("[^/]+") do if part==".." then return false end end
  return true
end
return M
