-- Source: https://portmaster.games/installation/runtimes/ (2026-12-19). ARM64 only.
local M={}
local BASE="https://github.com/PortsMaster/PortMaster-New/releases/download/"
local entries={
  {"Adventure Game Studio 3.6","2025-10-04_1030","ags_3.6.squashfs"},
  {"DotNet 3.1.32","2026-10-22_1343","dotnet-3.1.32.squashfs"},
  {"DotNet 6.0.36","2026-11-24_1333","dotnet-6.0.36.squashfs"},
  {"DotNet 8.0.12","2025-05-12_1413","dotnet-8.0.12.squashfs"},
  {"DotNet 9.0.22","2026-11-22_1940","dotnet-9.0.22.squashfs"},
  {"Godot/FRT 2.1.6","2024-02-11_0846","frt_2.1.6.squashfs"},
  {"Godot/FRT 3.0.6_v1","2024-02-11_0846","frt_3.0.6_v1.squashfs"},
  {"Godot/FRT 3.1.2","2024-02-11_0846","frt_3.1.2.squashfs"},
  {"Godot/FRT 3.2.3","2024-02-11_0846","frt_3.2.3.squashfs"},
  {"Godot/FRT 3.3.4","2024-02-11_0846","frt_3.3.4.squashfs"},
  {"Godot/FRT 3.4.5","2024-02-11_0846","frt_3.4.5.squashfs"},
  {"Godot/FRT 3.5.2","2024-02-11_0846","frt_3.5.2.squashfs"},
  {"Godot/FRT 3.5.3","2024-03-06_1019","frt_3.5.3.squashfs"},
  {"Godot/FRT 3.6","2025-01-22_1104","frt_3.6.squashfs"},
  {"Godot/FRT 3.7 dev","2026-10-05_1657","frt_3.7.squashfs"},
  {"Godot/FRT 4.0.4","2024-02-11_0846","frt_4.0.4.squashfs"},
  {"Godot/FRT 4.1.3","2024-02-11_0846","frt_4.1.3.squashfs"},
  {"GMToolkit","2025-06-10_1636","gmtoolkit.squashfs"},
  {"Godot 4.2.2","2025-03-11_0117","godot_4.2.2.squashfs"},
  {"Godot 4.2.2 Mono","2025-10-04_1030","godot_4.2.2.mono.squashfs"},
  {"Godot 4.3","2025-03-11_0117","godot_4.3.squashfs"},
  {"Godot 4.3 Mono","2025-10-04_1030","godot_4.3.mono.squashfs"},
  {"Godot 4.4.1","2025-08-04_1325","godot_4.4.1.squashfs"},
  {"Godot 4.4.1 Mono","2025-10-04_1030","godot_4.4.1.mono.squashfs"},
  {"Godot 4.4","2025-03-11_0117","godot_4.4.squashfs"},
  {"Godot 4.4 Mono","2025-10-04_1030","godot_4.4.mono.squashfs"},
  {"Godot 4.5","2025-10-04_1030","godot_4.5.squashfs"},
  {"Godot 4.5 Mono","2025-10-04_1030","godot_4.5.mono.squashfs"},
  {"Godot 4.6.3","2026-05-24_0536","godot_4.6.3.squashfs"},
  {"Godot 4.6.3 Mono","2026-05-24_0536","godot_4.6.3.mono.squashfs"},
  {"Godot 4.7.1","2026-08-05_0732","godot_4.7.1.squashfs"},
  {"Godot 4.7.1 Mono","2026-08-05_0732","godot_4.7.1.mono.squashfs"},
  {"Mesapack 0.1","2025-02-11_0956","mesa_pkg_0.1.squashfs"},
  {"Mono 6.12.0.122","2024-02-11_0846","mono-6.12.0.122-aarch64.squashfs"},
  {"PMJS v1","2026-11-14_2003","pmjs_v1.squashfs"},
  {"Python 3.11","2025-05-12_1513","python_3.11.squashfs"},
  {"Pyxel 2.2.8","2024-12-14_0955","pyxel_2.2.8_python_3.11.squashfs"},
  {"Pyxel 2.3.18","2025-07-16_2108","pyxel_2.3.18_python_3.11.squashfs"},
  {"Pyxel 2.4.6","2025-10-22_1131","pyxel_2.4.6_python_3.11.squashfs"},
  {"Pyxel 2.9.5","2026-06-22_1100","pyxel_2.9.5_python_3.11.squashfs"},
  {"Qt6/EGLFS 6.6.3","2026-09-02_1146","qt6-eglfs-6.6.3.squashfs"},
  {"Ren’Py 8.1.3","2025-03-11_0117","renpy_8.1.3.squashfs"},
  {"Ren’Py 8.3.4","2025-03-06_1114","renpy_8.3.4.squashfs"},
  {"Real Live VM","2024-11-12_1249","rlvm.squashfs"},
  {"Solarus 1.6.5","2024-02-11_0846","solarus-1.6.5.squashfs"},
  {"Westonpack 0.2","2025-07-24_0745","weston_pkg_0.2.squashfs"},
  {"Java jdk11.0.11","2025-11-09_0736","zulu11.48.21-ca-jdk11.0.11-linux.squashfs"},
  {"Java jdk17.0.10","2025-11-09_0618","zulu17.48.15-ca-jdk17.0.10-linux.squashfs"},
  {"Java jre17.0.13","2025-01-20_2237","zulu17.54.21-ca-jre17.0.13-linux.squashfs"},
  {"Java jre23.0.2","2025-04-28_0944","zulu23.32.11-ca-jre23.0.2-linux.squashfs"},
  {"Java jdk8.0.452","2025-05-08_2151","zulu8.86.0.25-ca-jdk8.0.452-linux.squashfs"},
}
function M.items()
  local L=require("lib.i18n").L
  local out={{text=L("Pacote completo"),sub="51 • ARM64",mode="all"},{text=L("Pacote popular"),sub="12 • ARM64",mode="popular"}}
  for _,e in ipairs(entries) do out[#out+1]={text=e[1],sub=e[3],mode="individual",name=e[3]} end
  return out
end
function M.resolve(mode,name)
  if mode=="all" then return nil end -- existing complete-package configuration
  local tag,filename
  if mode=="popular" then tag,filename="2026-07-15_0750","runtimes.popular.aarch64.zip"
  elseif mode=="individual" then
    for _,e in ipairs(entries) do if e[3]==name then tag,filename=e[2],e[3];break end end
  end
  if not tag then return nil end
  return {url=BASE..tag.."/"..filename,index=BASE..tag.."/ports.json",name=filename}
end
-- Whitelist index metadata; never use names from unvalidated network input as paths.
function M.parse_index(raw,arch,only)
  local ok,obj=pcall(require("lib.json").decode,raw)
  if not ok or type(obj)~="table" or type(obj.utils)~="table" then return nil end
  local result={}
  for n,e in pairs(obj.utils) do
    if type(n)=="string" and n:match("^[%w_.%-]+%.squashfs$") and not n:find("..",1,true)
        and (not only or n==only) and type(e)=="table" and (not e.runtime_arch or e.runtime_arch==arch)
        and type(e.md5)=="string" and #e.md5==32 and e.md5:match("^%x+$")
        and type(e.size)=="number" and e.size>0 and e.size%1==0 then
      result[n]={md5=e.md5:lower(),size=e.size,title=e.name}
    end
  end
  return next(result) and result or nil
end
return M
