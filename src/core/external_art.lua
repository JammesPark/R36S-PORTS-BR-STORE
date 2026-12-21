-- Read-only index for the selected card. Never add image paths to removal lists.
local U=require("lib.util")
local E={}
local function clean(s)
  return (s:gsub("&amp;","&"):gsub("&apos;","'"):gsub("&quot;",'"'):gsub("&lt;","<"):gsub("&gt;",">"))
end
function E.index(root,script_root)
  local roots={root}
  local base,leaf=root:match("^(.*)/([^/]+)$")
  if script_root and script_root~=root then
    roots[2]=script_root
  elseif leaf and leaf:lower()=="ports" then
    roots[2]=base.."/port-scripts"
    roots[3]=base.."/ports_script"
  elseif leaf and (leaf:lower()=="port-scripts" or leaf:lower()=="ports_script") then roots[2]=base.."/ports" end
  local files,xml={},{}
  for _,dir in ipairs(roots) do
    local output=U.capture("cd "..U.shq(dir).." 2>/dev/null && find . -maxdepth 3 -type f \\( -iname '*.png' -o -iname '*.jp*g' -o -iname '*.bmp' -o -iname '*.tga' \\) -size +0c -print0 2>/dev/null") or ""
    for rel in output:gmatch("%./([^%z]+)%z") do
      local ext=rel:lower():match("%.([a-z]+)$")
      if ext and ({png=true,jpg=true,jpeg=true,bmp=true,tga=true})[ext] and not rel:find("%c") then
        local path=dir.."/"..rel
        files[path]=path
        files[path:lower()]=files[path:lower()] or path
      end
    end
    local f=io.open(dir.."/gamelist.xml","rb")
    if f then
      local text=f:read(4194304) or ""
      f:close()
      for game in text:gmatch("<game[%s>].-</game>") do
        local path=clean(game:match("<path>%s*(.-)%s*</path>") or "")
        local key=path:match("([^/]+%.[sS][hH])$")
        if key then
          for _,tag in ipairs({"image","thumbnail","boxart"}) do
            local img=game:match("<"..tag..">%s*(.-)%s*</"..tag..">")
            if img then
              img=clean(img):gsub("^%./","")
              if img:sub(1,1)~="/" then img=dir.."/"..img end
              xml[key]=xml[key] or {}
              table.insert(xml[key],img)
            end
          end
        end
      end
    end
  end
  local function get(p) return files[p] or files[p:lower()] end
  return function(p,metadata)
    if metadata then
      local found=get(root.."/"..metadata)
      if found then return found end
    end
    for _,path in ipairs(xml[p.script] or {}) do if get(path) then return get(path) end end
    for _,dir in ipairs(roots) do
      for _,name in ipairs({p.script:sub(1,-4),p.script,p.title,p.dir}) do
        if name and name~="" and not name:find("/") then
          for _,folder in ipairs({"images","image","media/box2dfront","media/images","downloaded_images","covers","port-scripts/images"}) do
            for _,suffix in ipairs({"","-image","-boxart","-thumb","-cover","-mix"}) do
              for _,ext in ipairs({".png",".jpg",".jpeg"}) do
                local found=get(dir.."/"..folder.."/"..name..suffix..ext)
                if found then return found end
              end
            end
          end
        end
      end
      if p.dir then
        for _,name in ipairs({"cover.png","cover.jpg","boxart.png","screenshot.png"}) do
          local found=get(dir.."/"..p.dir.."/"..name)
          if found then return found end
        end
      end
    end
  end
end
return E
