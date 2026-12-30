-- Spanish of the esMX client: only what it words differently from the esES files.
if GetLocale() ~= "esMX" then return end

local L = LibStub("AceLocale-3.0"):NewLocale("Carbonite", "esMX")
if not L then return end

L["Live minimap in dungeons: the map window shows Blizzard's minimap with the dungeon name instead of a blank or wrong map."] = "Minimapa en vivo en los calabozos: la ventana del mapa muestra el minimapa de Blizzard con el nombre del calabozo, en lugar de un mapa vacío o equivocado."
L["Dungeons"] = "Calabozos"
L["When enabled, records level ups, completed quests, first visits to zones, deaths and dungeons of each character (/carb jornada)."] = "Cuando está activado, registra las subidas de nivel, las misiones completadas, las primeras visitas a zonas, las muertes y los calabozos de cada personaje (/carb jornada)."
L["Dungeon maps with their bosses in the map window inside dungeons."] = "Mapas de calabozos con sus jefes en la ventana del mapa, dentro de los calabozos."
L["Dungeon Maps..."] = "Mapas de calabozos..."
L["Show In Dungeons"] = "Mostrar en calabozos"
L["Choose Dungeon..."] = "Elegir calabozo..."
L["No dungeon map addon is loaded"] = "No hay ningún addon de mapas de calabozos cargado"
L["The game now provides a map for this dungeon (map %d)"] = "El juego ya tiene un mapa para este calabozo (mapa %d)"
L["No boss data for this dungeon"] = "No hay datos de jefes para este calabozo"
L["Quests in this dungeon"] = "Misiones en este calabozo"
L["Dungeon Routes..."] = "Rutas de calabozo..."
L["Dungeon routes are not installed (Carbonite.Dungeons)"] = "Las rutas de calabozos no están instaladas (Carbonite.Dungeons)"
L["Enable Dungeon Finder Minimap Button"] = "Activar el botón del buscador de calabozos en el minimapa"
L["Shows the dungeon finder minimap button in the button panel"] = "Muestra el botón de minimapa del buscador de calabozos en el panel de botones"
L["Size of your arrow on dungeon maps."] = "Tamaño de tu flecha en los mapas de calabozo."
L["Size of your group members on dungeon maps."] = "Tamaño de los miembros del grupo en los mapas de calabozo."
L["Size of the other icons on dungeon maps."] = "Tamaño de los demás iconos en los mapas de calabozo."
L["Dungeon"] = "Calabozo"
L["Mythic Dungeon"] = "Calabozo mítico"
L["Broken Isles"] = "Islas Quebradas"
L["The Shadowlands"] = "Las Tierras de las Sombras"
