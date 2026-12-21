-- Identity of local archive parts for in-session queueing and password retry.
-- Metadata is not a cryptographic digest; never delete a changed source.
local U=require("lib.util")
local A=require("core.archives")
local M={}
local function stamp(p)
  if type(p)~="string" or p:sub(1,1)~="/" or p:find("[%c]") then return nil end
  local q=U.shq(p)
  if not U.exec_ok("test -f "..q.." && test ! -L "..q.." && test -r "..q) then return nil end
  local real=U.trim(U.capture("readlink -f -- "..q.." 2>/dev/null") or "")
  if real~=p then return nil end
  local s=U.trim(U.capture("stat -c '%d:%i:%s:%Y:%Z' -- "..q.." 2>/dev/null") or "")
  if not s:match("^%d+:%d+:%d+:%-?%d+:%-?%d+$") then return nil end
  return s
end
function M.snapshot(path)
  if not stamp(path) then return nil end
  local parts=A.parts(path)
  if type(parts)~="table" or #parts==0 or #parts>10000 then return nil end
  local rows,seen={},{}
  for _,p in ipairs(parts) do
    local s=stamp(p)
    if not s or seen[p] then return nil end
    seen[p]=true;rows[#rows+1]={path=p,stamp=s}
  end
  if not seen[path] then return nil end
  return rows
end
function M.check(path,expected)
  if type(expected)~="table" then return false end
  local current=M.snapshot(path)
  if not current or #current~=#expected then return false end
  for i,r in ipairs(current) do
    local e=expected[i]
    if type(e)~="table" or r.path~=e.path or r.stamp~=e.stamp then return false end
  end
  return true
end
return M
