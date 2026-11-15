-- SPDX-License-Identifier: GPL-3.0-only
-- Read-only access to Linux card mounts. Paths are fixed by the program.
local M = {}
local roots = {"/roms", "/roms2"}

local function run(command)
    local ok, pipe = pcall(io.popen, command .. " 2>/dev/null")
    if not ok or not pipe then return "" end
    local success, output = pcall(function() return pipe:read("*a") end)
    pcall(function() pipe:close() end)
    return success and output or ""
end

local function directory_exists(path)
    return run("[ -d " .. path .. " ] && printf 'ok'") == "ok"
end

local function device_id(path)
    local id = run("stat -c %d " .. path):match("(%d+)")
    return id
end

function M.cards()
    local result = {}
    for i, root in ipairs(roots) do
        local valid = directory_exists(root)
        result[i] = {name = "SD" .. i, root = root, ports = root .. "/ports", available = valid, reason = ""}
        if not valid then
            result[i].reason = "Caminho nao encontrado"
        end
    end
    if result[1].available and result[2].available then
        local d1, d2 = device_id(result[1].root), device_id(result[2].root)
        if not d1 or not d2 or d1 == d2 then
            result[2].available = false
            result[2].reason = "SD2 nao esta montado separadamente"
        end
    end
    return result
end

function M.space(card)
    if not card or not card.available then return nil end
    local output = run("df -Pk " .. card.root)
    local line = output:match("\n([^\n]+)")
    if not line then return nil end
    local total, used, free = line:match("^%S+%s+(%d+)%s+(%d+)%s+(%d+)")
    total, used, free = tonumber(total), tonumber(used), tonumber(free)
    if not total or not used or not free then return nil end
    local convert = 1024 * 1024
    return {total = total / convert, used = used / convert, free = free / convert}
end

function M.ports(cards)
    local found = {}
    for index, card in ipairs(cards) do
        if card.available and directory_exists(card.ports) then
            -- Enumerate immediate child directories and launcher .sh files only.
            -- The shell paths here come exclusively from the fixed roots table.
            local output = run("find " .. card.ports .. " -mindepth 1 -maxdepth 1 \\( -type d -o -name '*.sh' \\) -printf '%f\\n'")
            for name in output:gmatch("[^\r\n]+") do
                local clean = name:gsub("%.sh$", "")
                local key = clean:lower()
                if #clean > 0 and not found[key] then
                    found[key] = {name = clean, sd1 = false, sd2 = false}
                end
                if found[key] then
                    if index == 1 then found[key].sd1 = true else found[key].sd2 = true end
                end
            end
        end
    end
    local list = {}
    for _, entry in pairs(found) do list[#list + 1] = entry end
    table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
    return list
end

return M
