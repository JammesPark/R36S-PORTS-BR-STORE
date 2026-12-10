-- Caminhos de dados admitidos; nunca aceitar caminho arbitrário do catálogo.
local M={}
M.primary={"/roms/ports","/storage/roms/ports","/userdata/roms/ports","/storage/games-internal/roms/ports"}
M.secondary={"/roms2/ports","/run/archr/roms2/ports","/storage/games-external/roms/ports","/storage/roms2/ports","/run/archr/card2/ports","/storage/games-external/ports"}
M.tokens={sd1="/roms/ports",sd2="/roms2/ports",storage="/storage/roms/ports",userdata="/userdata/roms/ports",
  archr_internal="/storage/games-internal/roms/ports",archr_external="/storage/games-external/roms/ports",
  storage_sd2="/storage/roms2/ports",archr_card2="/run/archr/card2/ports",
  archr_roms2="/run/archr/roms2/ports",archr_external_root="/storage/games-external/ports"}
local secondary_tokens={sd2=true,archr_external=true,storage_sd2=true,archr_card2=true,archr_roms2=true,archr_external_root=true}
function M.token(path)
  for k,v in pairs(M.tokens) do if v==path then return k end end
end
-- Canonical paths are checked separately from caller-supplied destination tokens.
-- Recognize the Arch R aliases without allowing arbitrary install destinations.
function M.canonical_card(path)
  return M.card(path)
end
function M.root(path)
  if M.token(path) then return path:sub(1,-7) end
end
function M.card(path)
  local token=M.token(path)
  return token and (secondary_tokens[token] and "sd2" or "sd1") or nil
end
return M
