-- Global shortcuts must not cover a screen that needs a response or
-- suspend its timeout: only the top screen receives update(dt).
local M={}
function M.protected_screen(s)
  if not s then return true end
  local n=s.name
  if n=="disclaimer" or n=="splash" or n=="padtest" or n=="tester" or n=="analog" then return true end
  if n=="language" and s.first then return true end
  if n=="birthday" and s.p and s.p.first then return true end
  if n=="textinput" and s.p and s.p.first then return true end
  if n=="avatar_pick" and s.required then return true end
  if n=="resolution" and (s.first or s.confirm or s.rotation_confirm) then return true end
  return false
end
function M.assistant(s,dialog,installer,runtimes,uninstall)
  if M.protected_screen(s) or dialog or runtimes or uninstall or (installer and not installer.background) then return false end
  return s.name~="textinput" and s.name~="assistant"
end
return M
