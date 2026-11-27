package.path="game/?.lua;game/?/init.lua;"..package.path
local S=require("core.theme_archive_safety")
local tops,reason,n=S.check_names("theme-main/theme.xml\ntheme-main/assets/pic.png\n")
assert(tops and tops["theme-main"] and n==2 and reason==nil)
for _,input in ipairs({
 "../evil", "root/../evil", "root/./theme.xml", "./theme.xml",
 "/tmp/evil", "C:/evil", "root//evil", "root\\evil",
 "root/.", "root/..", ".", "..", "/",
 "root/theme.xml\nroot/theme.xml",
}) do
 local result=S.check_names(input)
 assert(result==nil, "ZIP inseguro aceito: "..input)
end
assert(S.check_names("")==nil)
local many={}
for i=1,20001 do many[#many+1]="folder/file"..i end
assert(S.check_names(table.concat(many,"\n"))==nil)
print("THEME ARCHIVE SAFETY: OK")
