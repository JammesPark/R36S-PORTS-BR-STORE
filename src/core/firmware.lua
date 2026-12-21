-- Shared registry also read by the Bash launcher. No guessed identities.
local F={}
function F.normalize(s) return tostring(s or ""):lower():gsub("[^a-z0-9]","") end
function F.parse(s)
  local r={ids={},aliases={},order={}}
  for line in tostring(s or ""):gmatch("[^\r\n]+") do
    local id,name,family,aliases=line:match("^([^\t]+)\t([^\t]+)\t([^\t]+)\t([^\t]+)$")
    if id then
      r.ids[id]={id=id,name=name,family=family};r.order[#r.order+1]=id
      for alias in aliases:gmatch("[^,]+") do r.aliases[alias]=id end
    end
  end
  return r
end
-- Identity refinement is narrower than sharing the same compatibility family.
-- A generic dArkOS ID may describe RE/EN, but not an unrelated ArkOS variant.
function F.refines(base,specific)
  if not base or not specific or base==specific then return false end
  if base=="arkos" then
    return specific=="arkosaeux" or specific=="arkos4clone" or specific=="darkos" or specific=="darkosre" or specific=="darkosen"
  end
  return base=="darkos" and (specific=="darkosre" or specific=="darkosen")
end
function F.select(r,id,name,hint)
  local a,b,c=r.aliases[F.normalize(id)],r.aliases[F.normalize(name)],r.aliases[F.normalize(hint)]
  if F.refines(a,b) then return b end
  return a or b or c
end
function F.registry()
  local U=require("lib.util")
  return F.parse(U.read_file(require("config").APP_DIR.."/bin/firmware_ids.tsv"))
end
return F
