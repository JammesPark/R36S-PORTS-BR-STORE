-- Native Files window with all three standard catalogue layouts.
local T=require("ui.theme")
local G=require("ui.gfx")
local X=require("ui.ubuntu_skin")
local I=require("ui.ubuntu_icons")
local L=require("lib.i18n").L
local M={}
local white=X.hex("#FFFFFF")
function M.settings(s,Defs)return require("ui.ubuntu_control").draw(s,Defs)end
function M.settings_action(s,act,Defs)return require("ui.ubuntu_control").action(s,act,Defs)end
return M
