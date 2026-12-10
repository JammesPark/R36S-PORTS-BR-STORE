-- Public labels only: retain IDs, versions and custom names; never change Lira themes.
local renamed={
  aurora={["Aurora Edition"]="Vertex Edition"},
  windowsvista={["Windows Vista Edition"]="Aurora Edition"},
  windows7={["Windows 7 Edition"]="Sabrina Edition"},
  windowsxp={["Windows XP Edition"]="Meadow Edition"},
  ubuntu={["Ubuntu Edition"]="Sunset Edition"},
  xbox360metro={["Xbox 360 Edition"]="Orbit Edition"},
  metro360={["Metro 360 Edition"]="Gridline Edition"},
  forcejedi={["Force Nexus — Jedi"]="Force Nexus — Light"},
  forcesith={["Force Nexus — Sith"]="Force Nexus — Dark"},
}
local M={}
function M.name(id,name)
  local choices=renamed[id]
  return choices and choices[name] or name
end
return M
