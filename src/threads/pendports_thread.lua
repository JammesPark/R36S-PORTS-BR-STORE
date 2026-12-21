require("love.filesystem")
local channel,job=...
require("config").PORTS_DIR=job.root
local PP=require("core.pendports")
PP.cache=job.cache or {}
local ok,result=pcall(PP.scan)
channel:push({generation=job.generation,failed=not ok,list=ok and result or {},cache=ok and PP.cache or {}})
