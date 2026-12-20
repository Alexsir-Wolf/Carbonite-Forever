-------------------------------------------------------------------------------
-- Carbonite - art the client's continent maps lack (#252)
--
-- Drawn by Modules/Map/ExtraArt.lua over the continent art, only while the
-- addon that ships the pictures is loaded; the pictures stay in its folder.
--
-- Data: MapUtils by D4KiR, GPL-3.0 like Carbonite (data/forever/extraart.lua
-- and the drawing in zonedetail.lua, DrawExtraTiles).
--
--   cont         Carbonite continent the art belongs to
--   region       { minX, maxX, minY, maxY } in world yards (x north, y west)
--   layerWidth, layerHeight, tile   picture size in pixels, cut in tiles
--   files        tiles row by row, left to right
--   mask         mask that keeps the land and drops the picture's border
-------------------------------------------------------------------------------

local MU = "Interface\\AddOns\\MapUtils\\media\\"

Nx.MapExtraArt = {
    -- Gilneas, south of Silverpine Forest.
    {
        addon = "MapUtils",
        cont = 2,
        region = { -2631.25, -533.333, 293.75, 3439.58 },
        layerWidth = 1002,
        layerHeight = 668,
        tile = 256,
        files = {
            MU .. "gilneas\\308492", MU .. "gilneas\\308496", MU .. "gilneas\\308497",
            MU .. "gilneas\\308498", MU .. "gilneas\\308499", MU .. "gilneas\\308500",
            MU .. "gilneas\\308501", MU .. "gilneas\\308502", MU .. "gilneas\\308503",
            MU .. "gilneas\\308493", MU .. "gilneas\\308494", MU .. "gilneas\\308495",
        },
        mask = MU .. "zonemasks\\gilneas_mask",
    },
}
