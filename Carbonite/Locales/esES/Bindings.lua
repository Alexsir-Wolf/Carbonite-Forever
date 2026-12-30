-- Spanish of both clients, esES and esMX.
local locale = GetLocale()
if locale ~= "esES" and locale ~= "esMX" then return end

local L = LibStub("AceLocale-3.0"):NewLocale("Carbonite", locale)
if not L then return end

L["NxMAPTOGORIGINAL"] = "Mostrar/ocultar el mapa de Blizzard"
L["NxMAPTOGNORMMAX"] = "Cambiar el tamaño del mapa"
L["NxMAPTOGNONEMAX"] = "Mostrar/ocultar el mapa completo"
L["NxMAPTOGNONENORM"] = "Mostrar/ocultar el mapa"
L["NxMAPSCALERESTORE"] = "Restaurar la escala del mapa"
L["NxMAPTOGMINIFULL"] = "Alternar entre minimapa y mapa completo"
L["NxMAPTOGHERB"] = "Mostrar/ocultar hierbas"
L["NxMAPTOGMINE"] = "Mostrar/ocultar minerales"
L["NxTOGGLEGUIDE"] = "Mostrar/ocultar la guía"
L["NxMAPSKIPTARGET"] = "Saltar el destino del mapa"
L["NxMAPCLEARTARGET"] = "Borrar los destinos del mapa"
L["NxOPENOPTIONS"] = "Abrir las opciones"
L["NxTOGGLEHUD"] = "Mostrar/ocultar el HUD de rastreo"
L["NxTOGGLEINFO"] = "Mostrar/ocultar la información"
L["NxTOGGLETARGETS"] = "Mostrar/ocultar los destinos"
