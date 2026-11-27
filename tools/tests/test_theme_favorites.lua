package.path="game/?.lua;game/?/init.lua;"..package.path
local saved,read="",""
package.loaded["lib.json"]={
 encode=function(t)
   assert(t["https://github.com/example/theme"]==true or next(t)==nil)
   return "encoded"
 end,
 decode=function(s)
   if s=="valid" then return {["https://github.com/example/theme"]=true,invalid=3,["bogus"]=false} end
   return nil
 end,
}
love={filesystem={
 read=function(path)assert(path=="es_theme_favorites.json");return read end,
 write=function(path,val)assert(path=="es_theme_favorites.json");saved=val;return true end,
}}
local M=require("core.theme_favorites")
local th={id="T1",name="Coração de Ação",author="Júlio",
 project_url="https://github.com/Example/THEME/"}
local th2={id="T2",name="Albedo",author="Author"}
assert(M.key(th)=="https://github.com/example/theme")
assert(M.key(th2)=="T2")
read="valid"
local f=M.load()
assert(f["https://github.com/example/theme"]==true)
assert(f["invalid"]==nil and f["bogus"]==nil)
assert(M.is_favorite(f,th))
assert(M.toggle(f,th)==false)
assert(saved=="encoded" and not M.is_favorite(f,th))
assert(M.toggle(f,th)==true and M.is_favorite(f,th))
local all={th,th2}
local matched=M.search(all,"ACAO")
assert(#matched==1 and matched[1]==th)
matched=M.search(all,"julio")
assert(#matched==1 and matched[1]==th)
matched=M.search(all,"")
assert(matched==all)
matched=M.search(all,"inexistente")
assert(#matched==0)
read="not-json"
assert(next(M.load())==nil)
print("THEME FAVORITES: OK - identificador estavel, persistencia e pesquisa sem acentos")
