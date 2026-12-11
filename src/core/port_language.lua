-- Virtual PT-BR category: never infer game language from translated store descriptions.
local L=require("lib.i18n").L
local M={ALL="ptbr_localized",DUB="ptbr_dubbed",SUB="ptbr_subtitled"}
function M.is_filter(id) return id==M.ALL or id==M.DUB or id==M.SUB end
function M.normalize(raw)
  -- Explicit metadata takes precedence; false is not overridden by a title.
  local loc=raw.localization
  local explicit=type(loc)=="table" and loc.pt_br
  if type(explicit)=="table" then
    return {dubbed=explicit.dubbed==true,subtitled=explicit.subtitled==true,
      partial=explicit.partial==true and explicit.dubbed==true,
      available=explicit.available==true or explicit.dubbed==true or explicit.subtitled==true}
  end
  -- Existing acervo names are edition labels, not verification on a console.
  -- Only whole words in the actual downloadable edition's name are accepted.
  local title=tostring(raw.name or raw.nome or raw.title or ""):lower():gsub("não","nao"):gsub("inglês","ingles"):gsub("NÃO","nao"):gsub("INGLÊS","ingles")
  local padded=" "..title:gsub("[^%w]+"," ").." "
  local function word(w)return padded:find(" "..w.." ",1,true)~=nil end
  local dub=word("dublado") or word("dublados") or word("dublada") or word("dubladas")
  local sub=word("legendado") or word("legendados") or word("legendada") or word("legendadas")
  -- Do not interpret explicitly non-Brazilian editions or negated labels as PT-BR.
  if padded:find(" sem dublagem ",1,true) or padded:find(" sem audio ",1,true) or padded:find(" nao dublado ",1,true) then dub=false end
  if padded:find(" sem legendas ",1,true) or padded:find(" nao legendado ",1,true) then sub=false end
  if padded:find(" pt pt ",1,true) or padded:find(" portugues europeu ",1,true) or word("portugal") or word("ingles") or word("espanhol") then return {} end
  local partial=false
  if raw.id=="half-life-2-ep1-ep2-lost-portal" and tostring(raw.description or ""):find("dublagem de HF2, EP1, Lost e Portal",1,true) then dub,partial=true,true end
  return {dubbed=dub,subtitled=sub,partial=partial,available=dub or sub or padded:find(" pt br ",1,true)~=nil}
end
function M.matches(p,id)
  if not M.is_filter(id) then return p.category_id==id end
  if p.section~="games" then return false end
  local loc=p.pt_br or {}
  if id==M.DUB then return loc.dubbed==true end
  if id==M.SUB then return loc.subtitled==true end
  return loc.available==true
end
function M.label(p)
  if not M.matches(p,M.ALL) then return nil end
  local loc=p.pt_br
  if loc.dubbed and loc.subtitled then return L("Dublado e legendado PT-BR") end
  if loc.dubbed then return L(loc.partial and "Dublagem parcial PT-BR" or "Dublado PT-BR") end
  if loc.subtitled then return L("Legendado PT-BR") end
  return L("Português BR (tipo não informado)")
end
function M.filters()
  return {{id=M.ALL,name="PT-BR"}}
end
return M
