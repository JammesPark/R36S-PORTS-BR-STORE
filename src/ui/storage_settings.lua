local L=require("lib.i18n").L
local Storage=require("core.portstorage")
local Layout=require("core.storage_layout")
local M={}
local function busy()
  local downloads=require("core.downloads")
  if downloads.active() or downloads.waiting_count()>0 or require("core.installer").busy()
    or require("core.uninstall").busy() or require("core.update").busy() then
    App.toast(L("Aguarde a operação atual terminar."),"warn")
    return true
  end
end
function M.open(screen,card)
  if busy() then return end
  local function save(games,scripts)
    if busy() then return end
    if not Storage.set_layout(card,games,scripts) then App.toast(L("Pasta não aceita"),"warn");return end
    local manifest=require("core.manifest")
    manifest.invalidate();manifest.rescan(true)
    App.on_catalog_changed();screen:rebuild()
    App.toast(L("Pasta de ports selecionada."),"ok")
  end
  local function choose(root)
    App.push("folderpick",{title=L("Pasta dos jogos"),root=root,start=root,on_pick=function(games)
      if not Layout.inspect(games,games) then App.toast(L("Pasta não aceita"),"warn");return end
      App.pop()
      App.push("folderpick",{title=L("Pasta dos inicializadores .sh"),root=root,start=games:match("^(.*)/[^/]+$"),
        on_pick=function(scripts)
          if not Layout.inspect(games,scripts) then App.toast(L("Pasta não aceita"),"warn");return end
          App.pop();save(games,scripts)
        end})
    end})
  end
  local buttons={{label=L("Restaurar detecção automática"),fn=function() save() end}}
  for _,mount in ipairs(Layout.mounts()) do
    if mount.allowed then
      local root=mount.path
      buttons[#buttons+1]={label=root,fn=function() choose(root) end}
    end
  end
  buttons[#buttons+1]={label=L("CANCELAR")}
  local d=Storage.get(card)
  local detail=d and d.readable and ("\n"..L("Pasta dos jogos").."  "..d.path.."\n"..L("Pasta dos inicializadores .sh").."  "..(d.scripts or d.path)) or ""
  App.show_dialog({title=card:upper(),kind="info",list=true,body=L("Escolha o cartão. Selecione as duas pastas com Y.")..detail,buttons=buttons,sel=1})
end
return M
