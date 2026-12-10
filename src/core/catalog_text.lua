-- Tradução de textos do catálogo único sem modificar os dados remotos.
-- Apenas padrões exatos conhecidos; uma descrição nova nunca recebe tradução antiga.
local strings=require("i18n.catalog_strings")
local M={}
local function replace_plain(s,from,to)
  if type(from)~="string" or from=="" then return s end
  local out,pos={},1
  while true do
    local a,b=s:find(from,pos,true)
    if not a then out[#out+1]=s:sub(pos);break end
    out[#out+1]=s:sub(pos,a-1);out[#out+1]=to;pos=b+1
  end
  return table.concat(out)
end
-- Mask only distribution/source references in user-facing catalog prose.
-- Raw metadata, URLs, licenses, author attribution and translations remain intact.
function M.hide_source(value)
  if type(value)~="string" then return value end
  local replacements={
    {" do Internet Archive",""},{" no Internet Archive",""},
    {" from Internet Archive",""},{" on Internet Archive",""},
    {" de Internet Archive",""},{" en Internet Archive",""},
    {" из Internet Archive",""},{" в Internet Archive",""},
    {"acervo R36SPORTSBR","acervo"},{"R36SPORTSBR collection","collection"},
    {"colección R36SPORTSBR","colección"},{"коллекции R36SPORTSBR","коллекции"}
  }
  for _,pair in ipairs(replacements) do value=replace_plain(value,pair[1],pair[2]) end
  value=value:gsub("https?://[%w%.%-]*archive%.org[^%s<>]*","")
  return value
end
function M.translate(p,field,lang)
  local original=p[field] or ""
  if lang=="pt-BR" or original=="" or not strings[field] then return original end
  local key=original
  if field=="description" then key=replace_plain(key,p.short,"{SHORT}") end
  if field~="notes" then key=replace_plain(key,p.name,"{NAME}") end
  local row=strings[field][key]
  local val=row and row[lang]
  if not val then return original end
  if field=="description" then
    val=replace_plain(val,"{SHORT}",M.translate(p,"short",lang))
  end
  return replace_plain(val,"{NAME}",p.name or "")
end
return M
