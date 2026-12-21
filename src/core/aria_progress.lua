-- Advisory only; never use sparse length or progress metadata to verify data.
local M={}
local function exists(path)
  local f=io.open(path,"rb")
  if not f then return false end
  f:close();return true
end
function M.pending(part)
  return exists(part..".multi") or exists(part..".multi.aria2") or exists(part..".multi.aria2__temp")
end
function M.parse(text,total)
  local last
  for a,b in text:gmatch("%[#%x+%s+(%d+)B?/(%d+)B?%(%d+%%%)%s+CN:") do
    a,b=tonumber(a),tonumber(b)
    if a and b and b>0 and a>=0 and a<=b and (not total or total==b) then last=math.min(a,b-1) end
  end
  return last
end
local function readsmall(path,tail)
  local f=io.open(path,"rb")
  if not f then return "" end
  if tail then
    local n=f:seek("end") or 0
    f:seek("set",math.max(0,n-16384))
  end
  local s=f:read(tail and 16384 or 64) or ""
  f:close();return s
end
function M.done(part,ordinary)
  if not M.pending(part) then return ordinary end
  local n=tonumber(readsmall(part..".multi.progress"):match("^(%d+)%s*$"))
  return n and n>=0 and n<=9007199254740991 and n or 0
end
function M.update(part,log,ordinary,total)
  if not M.pending(part) then return ordinary end
  local old=M.done(part,ordinary)
  local n=M.parse(readsmall(log,true),total)
  if not n then return total and math.min(old,math.max(0,total-1)) or old end
  if n~=old then
    local tmp=part..".multi.progress.tmp"
    local f=io.open(tmp,"wb")
    if f then
      local ok=f:write(tostring(n),"\n")
      if f:close() and ok then os.rename(tmp,part..".multi.progress") end
    end
  end
  return n
end
return M
