-- Stream only the member requested by the verified index, never unpack paths.
local Z={}
local function q(s) return "'"..s:gsub("'","'\\''").."'" end
local function run(cmd)
  local ok=os.execute(cmd.." 2>/dev/null")
  return ok==true or ok==0
end
local list_py=[[
import sys,zipfile
with zipfile.ZipFile(sys.argv[1]) as z:
 names=z.namelist()
 if not names or any(any(ord(c)<32 for c in n) for n in names): sys.exit(2)
 print("\n".join(names))
]]
local read_py=[[
import sys,zipfile,shutil
with zipfile.ZipFile(sys.argv[1]) as z:
 if z.getinfo(sys.argv[2]).file_size!=int(sys.argv[3]): sys.exit(2)
 with z.open(sys.argv[2]) as f: shutil.copyfileobj(f,sys.stdout.buffer,262144)
]]
function Z.list(path,work,log)
  local out=work.."/members.txt"
  local python=run("python3 -I -c 'import zipfile'")
  local cmd=python and ("python3 -I -c "..q(list_py)) or "unzip -Z1"
  local function attempt(command)
    log("listar ZIP",command==cmd and (python and "python3" or "unzip -Z1") or "unzip -l")
    if not run(command.." "..q(path).." >"..q(out)) then return end
    local h=io.open(out,"rb")
    if not h then return end
    local data=h:read("*a")
    h:close()
    if data and #data>0 then return data end
  end
  local data=attempt(cmd)
  if not data and not python then
    local names={}
    for line in (attempt("unzip -l") or ""):gmatch("[^\r\n]+") do
      local n=line:match("^%s*%d+%s+%S+%s+%d+:%d+%S*%s+(.+)$")
      if n then names[#names+1]=n end
    end
    data=table.concat(names,"\n")
  end
  return data or "",python
end
function Z.extract(path,member,dst,size,python)
  local cmd=python and ("python3 -I -c "..q(read_py)) or "unzip -p"
  return run(cmd.." "..q(path).." "..q(member)..(python and (" "..q(tostring(size))) or "").." >"..q(dst))
end
return Z
