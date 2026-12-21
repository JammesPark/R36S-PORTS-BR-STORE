require("love.filesystem")
local channel,root=...
require("config").PORTS_DIR=root
local ok,data=pcall(function()return require("core.sysinfo").collect_storage() end)
channel:push(ok and data or {storage={},mem={ok=false}})
