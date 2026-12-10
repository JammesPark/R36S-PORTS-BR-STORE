-- Lista de modelos de referência: Lag do Lira, R36S PORT HUB v0.5.5.
-- Autorização para JammesPark: licenses/LICENSE.R36S-PORT-HUB-0.5.5.txt.
-- Apenas sugestão baseada no Device Tree, não prova a placa nem compatibilidade.
local M = {}
local known = {
  { "rg35xxplus", "Anbernic RG35XX Plus", 640, 480 }, { "rg35xxh", "Anbernic RG35XX H", 640, 480 }, { "rg35xxsp", "Anbernic RG35XX SP", 640, 480 },
  { "rgcubexx", "Anbernic RG CubeXX", 720, 720 }, { "rgcube", "Anbernic RG Cube", 720, 720 },
  { "rg34xx", "Anbernic RG34XX", 720, 480 }, { "rg28xx", "Anbernic RG28XX", 640, 480 },
  { "rg35xx", "Anbernic RG35XX", 640, 480 }, { "rg40xxv", "Anbernic RG40XX V", 640, 480 },
  { "rg40xx", "Anbernic RG40XX", 640, 480 }, { "rg353", "Anbernic RG353", 640, 480 },
  { "rg503", "Anbernic RG503", 960, 544 }, { "rg351mp", "Anbernic RG351MP", 640, 480 },
  { "rg351v", "Anbernic RG351V", 640, 480 }, { "rg351", "Anbernic RG351P/M", 480, 320 },
  { "rg552", "Anbernic RG552", 1920, 1152 },
  { "rgb10max3", "Powkiddy RGB10 Max 3", 1280, 720 }, { "rgb10max2", "Powkiddy RGB10 Max 2", 854, 480 },
  { "rgb20sx", "Powkiddy RGB20SX", 720, 720 }, { "rgb20pro", "Powkiddy RGB20 Pro", 1024, 768 },
  { "rgb20s", "Powkiddy RGB20S", 640, 480 }, { "rgb30", "Powkiddy RGB30", 720, 720 },
  { "rk2023", "Powkiddy RK2023", 640, 480 }, { "x55", "Powkiddy X55", 1280, 720 },
  { "r36hpromax", "R36H ProMax", 1024, 768 }, { "r36max2", "R36 Max 2", 1024, 768 },
  { "r36max", "R36 Max", 720, 720 }, { "r36ultrax", "R36 Ultra X", 1024, 768 },
  { "r36ultra", "R36 Ultra", 720, 720 }, { "r36h", "R36H", 640, 480 }, { "r36s", "R36S", 640, 480 },
  { "tg5040", "TrimUI Smart Pro", 1280, 720 }, { "tg3040", "TrimUI Brick", 1024, 768 },
  { "odroidgo3", "ODROID-GO Super", 854, 480 }, { "odroidgo2", "ODROID-GO Advance", 480, 320 },
}
function M.identify(model, compatible)
  local function normalized(s)
    return tostring(s or ""):lower():gsub("[%s_%-]", "")
  end
  local function match(raw)
    local best
    for token in tostring(raw or ""):gmatch("[^%z,]+") do
      local key=normalized(token)
      for _,k in ipairs(known) do
        -- Prefer specific model aliases, not arbitrary substring matches.
        local suffix=key:sub(-#k[1])
        if suffix==k[1] and (not best or #k[1]>#best[1]) then best=k end
      end
    end
    return best
  end
  local a,b=match(model),match(compatible)
  local k=a or b
  -- A generic family name can be refined by a more specific compatible token.
  if a and b and #b[1]>#a[1] and b[1]:sub(1,#a[1])==a[1] then k=b end
  if k then return {name=k[2],reference_w=k[3],reference_h=k[4],known=false,suggested=true,kind="other"} end
end
return M
