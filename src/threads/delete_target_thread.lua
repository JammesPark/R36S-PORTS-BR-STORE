-- Dedicated worker: no legacy base or arbitrary path fallback.
require("love.filesystem")
local job=...
local out=love.thread.getChannel(job.out_channel)
local ok,result=pcall(function()
  return require("core.delete_target").execute(job.port,job.confirmed)
end)
if not ok then result={t="done",failed={"Falha interna na desinstalação por cartão"},removed={}} end
out:push(result)
