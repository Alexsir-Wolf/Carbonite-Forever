-- Spanish of the esMX client: only what it words differently from esES.lua.
if GetLocale() ~= "esMX" then return end

local L = LibStub("AceLocale-3.0"):NewLocale("Carbonite.Quest", "esMX")
if not L then return end

L["Daily Dungeon"] = "Calabozo diario"
L["Show Only Non Dungeon Dailies"] = "Mostrar solo diarias fuera de calabozos"
L["(dungeon entrance)"] = "(entrada del calabozo)"
L["Knights of the Ebon Blade"] = "Caballeros Espada de Ébano"
L["The Wyrmrest Accord"] = "Acuerdo Reposo Dragón"
