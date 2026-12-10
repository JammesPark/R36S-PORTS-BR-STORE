-- Teste de troca repetida de idioma com categorias e ferramentas.
dofile("tests/test_spanish_i18n.lua")
local I = require("lib.i18n")
-- categories so usa U.slug fora da inicializacao; stub suficiente para este teste.
package.loaded["lib.util"] = {slug = function(s) return s end}
local C = require("core.categories")
local T = require("core.tools")
local function check(list)
  for _, item in ipairs(list) do
    assert(item._i18n_source)
    for field, key in pairs(item._i18n_source) do
      assert(item[field] == I.L(key), I.lang .. ": " .. field .. ": " .. key)
    end
  end
end
for _, lang in ipairs({"ru","es","en","pt-BR","ru","pt-BR","es"}) do
  I.set(lang)
  C.relocalize()
  T.relocalize()
  check(C.SECTIONS); check(C.LIST); check(C.TEST_TYPES); check(T.LIST)
  assert(C.BY_ID.acao.id == "acao")
  assert(C.BY_ID.acao._i18n_source.name == "Ação")
  assert(C.BY_ID.acao.name == I.L("Ação"))
end
print("PASS repeated language changes without losing source keys")
