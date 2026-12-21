-- =============================================================================
--  Central de Downloads em Segundo Plano (START ou menu principal)
--  Mostra a fila, o progresso real (download, extracao, instalacao) e o
--  historico salvo. A mesma tela e os mesmos dados para os dois acessos.
--  A: ver progresso (ativo) / tirar da fila (aguardando) | X: limpar historico
--  B: voltar
-- =============================================================================
local I18N = require("lib.i18n")
local L = I18N.L
local T = require("ui.theme")
local G = require("ui.gfx")
local U = require("lib.util")
local Downloads = require("core.downloads")
local Runtimes = require("core.runtimes")
local Catalog = require("core.catalog")
local Covers = require("core.covers")
local Icons = require("ui.icons")
local lg = love.graphics

local S = {}
local ROW_H, LIST_Y, VISIBLE = 92, 48, 4

local STATE = {
  paused={"PAUSADO",T.c.yellow},
  waiting = { "AGUARDANDO", T.c.dim }, downloading = { L("BAIXANDO"), T.c.accent2 },
  extracting = { L("EXTRAINDO"), T.c.yellow }, installing = { L("INSTALANDO"), T.c.orange },
  done = { "CONCLUÍDO", T.c.green }, error = { "ERRO", T.c.red }, cancelled = { "CANCELADO", T.c.faint },
}
local STAGE_LABEL = { download = L("DOWNLOAD"), extract = L("EXTRAÇÃO"), install = L("INSTALAÇÃO") }

local function display_list()
  local j = Runtimes.job
  if not j or not j.background or j.finished then return Downloads.list end
  local list = {}
  local phase = j.phase
  local stage = phase == "install" and 3 or ((phase == "validate" or phase == "extract") and 2 or 1)
  local stages = {}
  for i,k in ipairs(Downloads.STAGES) do
    stages[k] = {state=i<stage and "ok" or i==stage and "active" or "pending"}
  end
  -- This row reflects the live, independent PortMaster job, not a queue entry.
  local name = j.selected_name or (j.mode == "popular" and L("Pacote popular") or L("Pacote completo"))
  list[1] = {runtime=true, job=j, name=L("Runtimes").." • "..name,
    op="PortMaster", section="tools", phase=phase,
    state=stage==3 and "installing" or stage==2 and "extracting" or "downloading",
    done=j.done or 0,total=j.total,speed=j.speed,eta=j.eta,stages=stages}
  for _,e in ipairs(Downloads.list) do list[#list+1]=e end
  return list
end

function S:enter() self.sel, self.scroll = 1, 0 end

function S:clamp()
  local n = #display_list()
  self.sel = U.clamp(self.sel, 1, math.max(1, n))
  if self.sel <= self.scroll then self.scroll = self.sel - 1 end
  if self.sel > self.scroll + VISIBLE then self.scroll = self.sel - VISIBLE end
  self.scroll = U.clamp(self.scroll, 0, math.max(0, n - VISIBLE))
end

function S:update() self:clamp() end

--- port do catalogo (para capa e para conferir se esta instalado)
local function port_of(e) return e.port or (e.pid and Catalog.by_id[e.pid]) end

--- linha de numeros reais da etapa atual / resultado final
local function detail_line(e)
  if e.runtime and e.phase=="validate" then return L("Verificando o pacote") end
  if e.runtime and e.phase=="extract" then return L("Validando runtimes (md5)") end
  if e.state=="paused" then
    return I18N.tr(e.error or "Parcial preservada").." • "..U.format_bytes(e.done or 0).." / "..U.format_bytes(e.total or 0)
  end
  if e.job and e.job.pausing and e.job.phase=="download" then return L("Pausando...") end
  if e.state == "error" then return (e.error and (require("lib.i18n").tr(e.error):gsub("\n", " "))) or L("Erro desconhecido.") end
  if e.state == "cancelled" then return L("Cancelado") .. (e.date and (L(" em ") .. e.date) or "") end
  if e.state == "waiting" then return L("Na fila: começa quando a operação atual terminar.") end
  if e.state == "done" then
    local parts = { L("Concluído") .. (e.date and (L(" em ") .. e.date) or "") }
    if e.dl_total and e.dl_total > 0 then parts[#parts + 1] = U.format_bytes(e.dl_total) end
    if e.avg and e.avg > 0 then parts[#parts + 1] = L("média ") .. U.format_speed(e.avg) end
    if e.elapsed then parts[#parts + 1] = L("tempo ") .. U.format_time(e.elapsed) end
    return table.concat(parts, "  •  ")
  end
  local parts = {}
  if e.phase == "download" then
    if e.total and e.total > 0 then
      parts[#parts + 1] = U.format_bytes(e.done) .. L(" de ") .. U.format_bytes(e.total)
    else
      parts[#parts + 1] = U.format_bytes(e.done or 0) .. L(" baixados (tamanho total desconhecido)")
    end
    if e.speed and e.speed > 0 then parts[#parts + 1] = U.format_speed(e.speed) end
    if e.eta then parts[#parts + 1] = L("faltam ") .. U.format_time(e.eta) end
  elseif e.phase == "extract" and e.total and e.total > 0 then
    parts[#parts + 1] = string.format(L("%d de %d itens extraídos"), e.done or 0, e.total)
  elseif e.phase == "install" and e.total and e.total > 0 then
    parts[#parts + 1] = string.format(L("%d de %d itens instalados"), e.done or 0, e.total)
  elseif e.phase == "verify" then parts[#parts + 1] = L("Verificando o arquivo baixado")
  elseif e.phase == "analyze" then parts[#parts + 1] = L("Analisando a estrutura do pacote")
  else parts[#parts + 1] = L("Preparando") end
  return table.concat(parts, "  •  ")
end

--- tres etapas lado a lado: pendente / em andamento (%) / concluida / pulada / falhou
local function draw_stages(e, x, y, w)
  local gap = 6
  local sw = math.floor((w - gap * 2) / 3)
  for i, k in ipairs(Downloads.STAGES) do
    local st = e.stages and e.stages[k]
    local sx = x + (i - 1) * (sw + gap)
    local label, c, txt
    local s = st and st.state or (e.state == "waiting" and "pending" or nil)
    if s == "ok" then c, txt = T.c.green, st.pct and (st.pct .. "%") or "OK"
    elseif s == "active" then c, txt = STATE[e.state] and STATE[e.state][2] or T.c.accent2, st.pct and (st.pct .. "%") or "..."
    elseif s == "skip" then c, txt = T.c.faint, L("PULADA")
    elseif s == "fail" then c, txt = T.c.red, L("FALHOU")
    elseif s == "cancel" then c, txt = T.c.faint, L("PARADA")
    else c, txt = T.c.faint, "—" end
    label = e.runtime and k=="extract" and L("Validação") or STAGE_LABEL[k]
    G.rect(sx, y, sw, 18, T.c.bg0, 4)
    if s == "active" and st.pct then G.rect(sx, y, sw * st.pct / 100, 18, c, 4, 0.35) end
    if s == "ok" then G.rect(sx, y, sw, 18, c, 4, 0.18) end
    G.frame(sx, y, sw, 18, s and s ~= "pending" and c or T.c.line, 4)
    G.text(T.f.pix8, label, sx + 6, y + 5, c)
    G.text(T.f.pix8, txt, sx + sw - 6 - T.f.pix8:getWidth(txt), y + 5, c)
  end
end

function S:draw()
  local active = Downloads.active() or (Runtimes.job and Runtimes.job.background and not Runtimes.job.finished)
  local right = active and L("1 em andamento") or L("nada em andamento")
  local w = Downloads.waiting_count()
  if w > 0 then right = right .. string.format(L("  •  %d na fila"), w) end
  G.header(L("Downloads em segundo plano"), right)
  local list = display_list()
  if #list == 0 then
    G.panel(12, LIST_Y + 4, T.W - 24, 380, { bg = T.c.bg1 })
    G.text(T.f.pix16, L("NENHUM DOWNLOAD"), 12, LIST_Y + 150, T.c.dim, "center", T.W - 24)
    G.text(T.f.body, L("Downloads, extrações e instalações feitos pelo hub aparecem aqui.\nPressione START em qualquer tela para voltar a esta central."),
      30, LIST_Y + 180, T.c.faint, "center", T.W - 60)
    G.hints({ { "b", L("Voltar") } })
    return
  end
  for i = self.scroll + 1, math.min(#list, self.scroll + VISIBLE) do
    local e = list[i]
    local y = LIST_Y + 4 + (i - self.scroll - 1) * (ROW_H + 4)
    local on = i == self.sel
    local st = STATE[e.state] or { e.state, T.c.dim }
    local c = st[2]
    G.panel(12, y, T.W - 24, ROW_H, { bg = on and T.c.bg3 or T.c.bg1, border = on and T.c.accent or T.c.line, lw = on and 2 or 1 })
    G.rect(12, y + 8, 4, ROW_H - 16, c, 2)
    -- capa ou icone
    local p = port_of(e)
    if p and (p.cover or "") ~= "" then
      G.cover(Covers.get(p), p, 24, y + 8, 40, 54, false, App.t)
    else
      G.rect(24, y + 8, 40, 54, T.c.bg0, 5)
      G.frame(24, y + 8, 40, 54, e.section == "tools" and T.c.green or T.c.accent, 5)
      Icons.draw(e.section == "tools" and "tools" or "download", 32, y + 23, e.section == "tools" and T.c.green or T.c.accent, 1)
    end
    -- nome + tipo de operacao
    local tx = 74
    G.text_fit(T.f.bodyb, e.name, tx, y + 5, T.W - 230, T.c.text)
    local op=I18N.tr(e.op or Downloads.op_label(nil,e.section))
    if e.scoped then op=op.." • "..I18N.tr(e.target_slot or "Volume selecionado") end
    G.text_fit(T.f.small, op, tx, y + 23, T.W - 230, T.c.faint)
    -- estado + porcentagem real
    local pct = Downloads.percent(e)
    local state_label=I18N.tr(st[1])
    local lbl = pct and (e.job or e.state=="paused") and (state_label .. " — " .. pct .. "%") or state_label
    G.text(T.f.pix8, lbl, T.W - 26 - T.f.pix8:getWidth(lbl), y + 9, c)
    -- selo INSTALADO so depois da instalacao concluida e validada
    if not e.scoped and e.state == "done" and p and (e.op or ""):find("instala") and App.status(p) ~= "none" then
      G.tag(L("INSTALADO"), T.W - 26 - T.f.pix8:getWidth("INSTALADO") - 12, y + 24, T.c.green, T.c.bg0)
    end
    -- barra da etapa atual
    if e.job then
      if pct then G.progress(tx, y + 44, T.W - tx - 26, 8, pct / 100, c)
      else G.progress_busy(tx, y + 44, T.W - tx - 26, 8, App.t, c) end
      G.text_fit(T.f.small, detail_line(e), tx, y + 54, T.W - tx - 26, T.c.dim)
      draw_stages(e, tx, y + 70, T.W - tx - 26)
    else
      G.text_fit(T.f.small, detail_line(e), tx, y + 46, T.W - tx - 26, e.state == "error" and T.c.red or T.c.dim)
      if e.stages and next(e.stages) then draw_stages(e, tx, y + 66, T.W - tx - 26) end
    end
  end
  -- barra de rolagem
  if #list > VISIBLE then
    local track = VISIBLE * (ROW_H + 4) - 4
    local h = math.max(20, track * VISIBLE / #list)
    G.rect(T.W - 8, LIST_Y + 4 + (track - h) * (self.scroll / (#list - VISIBLE)), 3, h, T.c.accent2, 1, 0.7)
  end
  local sel = list[self.sel]
  local hints = { { "dpad", L("Navegar") } }
  if sel and sel.runtime then
    hints[#hints+1]={"a",L("Ver progresso")}
  elseif sel and sel.state=="paused" then
    hints[#hints+1]={"a","Retomar"}
    hints[#hints+1]={"y","Cancelar"}
  elseif sel and sel.job and sel.record and sel.job.phase=="download" then
    hints[#hints+1]={"y","Pausar"}
    hints[#hints+1]={"a","Progresso"}
  elseif sel and sel.job then
    hints[#hints+1]={"a",L("Ver progresso")}
    if sel.ext and sel.cancel_fn and (not sel.can_cancel or sel.can_cancel()) then hints[#hints+1]={"y",L("Cancelar")} end
  elseif sel and sel.state == "waiting" then hints[#hints + 1] = { "a", L("Tirar da fila") } end
  if sel and (sel.state=="error" or sel.state=="cancelled") and sel.pid and sel.pid:match("^es%-theme:") then hints[#hints+1]={"a",L("Tentar novamente")} end
  if Downloads.history_count() > 0 then hints[#hints + 1] = { "x", L("Limpar histórico") } end
  hints[#hints + 1] = { "b", L("Voltar") }
  G.hints(hints)
end

function S:action(act)
  local list = display_list()
  local n = #list
  local e = list[self.sel]
  if act == "up" and n > 0 then self.sel = math.max(1, self.sel - 1)
  elseif act == "down" and n > 0 then self.sel = math.min(n, self.sel + 1)
  elseif act == "b" then App.pop()
  elseif e and e.runtime and (act=="a" or act=="y") then
    if act=="a" then e.job.background=false end -- B na janela original cancela com confirmação
  elseif act=="y" and e and e.job and e.ext then
    if e.cancel_fn and (not e.can_cancel or e.can_cancel()) then
      App.show_dialog({title=L("Cancelar download?"),kind="warn",body=e.name,sel=2,buttons={{label=L("CANCELAR"),fn=function() Downloads.cancel(e) end},{label=L("VOLTAR")}}})
    end
  elseif act=="y" and e and e.job then Downloads.pause(e)
  elseif act=="a" and e and e.state=="paused" then
    local ok,msg=Downloads.resume(e)
    if not ok then App.toast(msg,"warn") end
  elseif act=="y" and e and e.state=="paused" then
    App.show_dialog({title=L("Cancelar download?"),kind="warn",sel=2,
      body=L("Excluir apenas a transferência parcial de ")..e.name.."?",
      buttons={{label="EXCLUIR",fn=function() if Downloads.cancel(e)==false then App.toast(L("Aguarde a transferência encerrar"),"warn") end end},{label="VOLTAR"}}})
  elseif act == "a" and e and e.job and e.ext then
    -- operacao externa (Gerenciador do PortMaster ou BIOS): abre a tela dela
    App.push(e.opts and e.opts.screen or "pmmanager",e.pid and e.pid:match("^es%-theme:") and {download_key=e.pid:sub(10)} or nil)
  elseif act == "a" and e and e.job then
    -- traz a janela de progresso para a frente (B nela permite cancelar)
    e.job.background = false
    Downloads.background = false
  elseif act == "a" and e and e.state == "waiting" then
    App.show_dialog({
      title = L("Tirar da fila?"), kind = "warn",
      body = e.name .. L(" será retirado da fila. A parcial será excluída."),
      buttons = { { label = L("TIRAR DA FILA"), fn = function() Downloads.cancel(e) end }, { label = "VOLTAR" } },
      sel = 2,
    })
  elseif act=="a" and e and (e.state=="error" or e.state=="cancelled") and e.pid and e.pid:match("^es%-theme:") then
    App.push("esthemes",{download_key=e.pid:sub(10),download_retry=true})
  elseif act == "x" then
    local h = Downloads.history_count()
    if h == 0 then App.toast(L("O histórico já está vazio."), "info"); return end
    App.show_dialog({
      title = L("Limpar histórico?"), kind = "warn",
      body = string.format(L("%d registro(s) de downloads finalizados serão apagados desta lista.\n\n")
        .. L("Somente o histórico é limpo: jogos instalados e arquivos não são apagados, e downloads em andamento ou na fila continuam."), h),
      buttons = { { label = "LIMPAR", fn = function()
        Downloads.clear_history()
        self.sel, self.scroll = 1, 0
        App.toast(L("Histórico de downloads limpo."), "ok")
      end }, { label = "VOLTAR" } },
      sel = 2,
    })
  end
  self:clamp()
end

return S
