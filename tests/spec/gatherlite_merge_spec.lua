-- GatherLite nodes repeated a few thousandths apart: one icon per spot (#310)

local function notes()
    local env = wow.lenientEnv()
    local icons = {}
    local map = {
        AddIconPt = function(_, _, wx, wy, _, _, tex)
            local pin = { x = wx, y = wy, tex = tex }
            icons[#icons + 1] = pin
            return pin
        end,
    }
    setmetatable(map, { __index = function() return function() end end })
    env.Nx = {
        Notes = {},
        fdb = { profile = { Notes = { GatherLite = true, GatherLiteSkillColor = false } } },
        db = { profile = { Map = {} } },
        Map = {
            GetMap = function() return map end,
            GetWorldPos = function(_, _, x, y) return x, y end,
        },
    }
    loader.run(env, "Carbonite.Notes/Integrations/GatherLite.lua")
    return env.Nx.Notes, icons, env
end

-- A GatherLite with `nodes` (herbalism) on map 2548; objects by node.object.
local function gatherLite(nodes, objects)
    return {
        db = { global = { usePredefined = true } },
        IsLoaded = function() return true end,
        GetNodeTracking = function(_, _, kind) return kind == "herbalism" end,
        GetNodesForMap = function(_, kind) return kind == "herbalism" and nodes or {} end,
        GetNodeObject = function(_, id) return objects[id] end,
        IsIgnored = function() return false end,
        translate = function(_, key) return key end,
    }
end

local GOLDTHORN = { name = "goldthorn", icon = "Herb\\goldthorn" }
local KHADGAR = { name = "khadgars_whisker", icon = "Herb\\khadgars_whisker" }
local OBJECTS = { [2046] = GOLDTHORN, [9046] = GOLDTHORN, [2043] = KHADGAR }

local function draw(nodes)
    local N, icons, env = notes()
    env.GatherLite = gatherLite(nodes, OBJECTS)
    N.IsGatherLiteAvailable = function() return true end
    N:GatherLite(2548)
    return icons
end

describe("GatherLite: pontos repetidos viram um ícone (#310)", function()
    it("mesmo recurso a 0,002 vira um ícone", function()
        local icons = draw({
            { object = 2046, posX = 0.392, posY = 0.284 },
            { object = 2046, posX = 0.392, posY = 0.286 },
        })
        expect(#icons).toBe(1)
    end)

    it("variantes de ID do mesmo recurso também juntam", function()
        local icons = draw({
            { object = 2046, posX = 0.5, posY = 0.5 },
            { object = 9046, posX = 0.501, posY = 0.5 },
        })
        expect(#icons).toBe(1)
    end)

    it("mesmo recurso a 0,01 fica com dois ícones", function()
        local icons = draw({
            { object = 2046, posX = 0.5, posY = 0.5 },
            { object = 2046, posX = 0.51, posY = 0.5 },
        })
        expect(#icons).toBe(2)
    end)

    it("recursos diferentes no mesmo ponto ficam separados", function()
        local icons = draw({
            { object = 2046, posX = 0.5, posY = 0.5 },
            { object = 2043, posX = 0.5, posY = 0.5 },
        })
        expect(#icons).toBe(2)
    end)

    it("fica o primeiro da lista (a coleta do jogador vem antes)", function()
        local icons = draw({
            { object = 2046, posX = 0.3, posY = 0.3 },
            { object = 2046, posX = 0.303, posY = 0.3, predefined = true },
        })
        expect(#icons).toBe(1)
        expect(icons[1].x).toBe(30)
    end)
end)

describe("GatherLiteSpots", function()
    it("junta através da borda da célula da grade", function()
        local N = notes()
        local r = N.GL_MERGE_RANGE
        local spots = N:GatherLiteSpots()
        -- Just below and just above a cell edge, 0.001 apart.
        expect(spots:Seen("k", 10 * r - 0.0005, 0.5)).toBe(false)
        expect(spots:Seen("k", 10 * r + 0.0005, 0.5)).toBe(true)
        expect(spots:Seen("k", 0.5, 10 * r - 0.0005)).toBe(false)
        expect(spots:Seen("k", 0.5, 10 * r + 0.0005)).toBe(true)
    end)

    it("no limite do raio não junta", function()
        local N = notes()
        local spots = N:GatherLiteSpots()
        expect(spots:Seen("k", 0.2, 0.2)).toBe(false)
        expect(spots:Seen("k", 0.2 + N.GL_MERGE_RANGE, 0.2)).toBe(false)
    end)
end)
