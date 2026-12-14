-- Carbonite/Modules/Map/Battleground.lua: bandeiras do campo de batalha (#349).
-- Clientes modernos só têm C_PvP.GetBattlefieldFlagPosition; chamar a global antiga
-- GetBattlefieldFlagPosition dava erro a cada atualização do mapa com bandeira em jogo.

local function load(overrides)
    local env = wow.env(overrides)
    loader.run(env, "Carbonite/Modules/Map/Battleground.lua")
    return env, env.Carbonite.Modules.Map.Battleground
end

-- Mapa falso: guarda os ícones pedidos e onde foram postos.
local function fakeMap()
    local map = { ScaleDraw = 1.5, icons = {}, placed = {} }
    function map:GetIcon(level)
        local icon = { level = level, texture = {} }
        function icon.texture.SetTexture(_, t) icon.tex = t end
        self.icons[#self.icons + 1] = icon
        return icon
    end
    function map.GetWorldPos(_, mapID, x, y) return mapID * 1000 + x, y end
    function map:ClipFrameWChop(icon, x, y, w, h)
        self.placed[#self.placed + 1] = { icon = icon, x = x, y = y, w = w, h = h }
    end
    return map
end

local function count(n) return function() return n end end

describe("Battleground: bandeiras com a API nova (#349)", function()
    it("desenha a bandeira com a textura do jogo, sem a global antiga", function()
        local asked = {}
        local _, BG = load({
            GetNumBattlefieldFlagPositions = count(1),
            C_PvP = { GetBattlefieldFlagPosition = function(i, mapID)
                asked[#asked + 1] = { i, mapID }
                return 0.25, 0.5, 136441
            end },
        })
        local map = fakeMap()
        expect(function() BG:DrawFlags(map, 1460) end).toNotThrow()
        expect(#map.icons).toBe(1)
        expect(map.icons[1].level).toBe(3)
        expect(map.icons[1].tex).toBe(136441)
        expect(map.placed[1].x).toBe(1460 * 1000 + 25)
        expect(map.placed[1].y).toBe(50)
        expect(map.placed[1].w).toBe(48)
        expect(map.placed[1].h).toBe(48)
        expect(asked[1][1]).toBe(1)
        expect(asked[1][2]).toBe(1460)
    end)

    it("desenha uma bandeira por posição", function()
        local _, BG = load({
            GetNumBattlefieldFlagPositions = count(2),
            C_PvP = { GetBattlefieldFlagPosition = function(i) return 0.1 * i, 0.2, 100 + i end },
        })
        local map = fakeMap()
        BG:DrawFlags(map, 1460)
        expect(#map.icons).toBe(2)
        expect(map.icons[1].tex).toBe(101)
        expect(map.icons[2].tex).toBe(102)
    end)

    it("não desenha a bandeira que não está no mapa mostrado", function()
        local _, BG = load({
            GetNumBattlefieldFlagPositions = count(1),
            C_PvP = { GetBattlefieldFlagPosition = function() return nil, nil, 136441 end },
        })
        local map = fakeMap()
        BG:DrawFlags(map, 1429)
        expect(#map.icons).toBe(0)
    end)

    it("falha da API (mapa inválido) não vira erro nem desenho", function()
        local _, BG = load({
            GetNumBattlefieldFlagPositions = count(1),
            C_PvP = { GetBattlefieldFlagPosition = function()
                error("Usage: C_PvP.GetBattlefieldFlagPosition(flagIndex, uiMapId)")
            end },
        })
        local map = fakeMap()
        expect(function() BG:DrawFlags(map, 900002) end).toNotThrow()
        expect(#map.icons).toBe(0)
    end)

    it("sem mapa numérico, não pergunta ao jogo", function()
        local asked = 0
        local _, BG = load({
            GetNumBattlefieldFlagPositions = count(1),
            C_PvP = { GetBattlefieldFlagPosition = function()
                asked = asked + 1
                return 0.5, 0.5, 1
            end },
        })
        local map = fakeMap()
        BG:DrawFlags(map, nil)
        expect(asked).toBe(0)
        expect(#map.icons).toBe(0)
    end)
end)

describe("Battleground: bandeiras em cliente antigo e sem API (#349)", function()
    it("usa a global antiga com a textura de Interface\\WorldStateFrame", function()
        local _, BG = load({
            GetNumBattlefieldFlagPositions = count(1),
            GetBattlefieldFlagPosition = function() return 0.3, 0.4, "AllianceFlag" end,
        })
        local map = fakeMap()
        BG:DrawFlags(map, 1460)
        expect(#map.icons).toBe(1)
        expect(map.icons[1].tex).toBe("Interface\\WorldStateFrame\\AllianceFlag")
    end)

    it("ignora a posição 0,0 da global antiga", function()
        local _, BG = load({
            GetNumBattlefieldFlagPositions = count(1),
            GetBattlefieldFlagPosition = function() return 0, 0, "HordeFlag" end,
        })
        local map = fakeMap()
        BG:DrawFlags(map, 1460)
        expect(#map.icons).toBe(0)
    end)

    it("sem nenhuma das duas APIs, não desenha nem dá erro", function()
        local _, BG = load({ GetNumBattlefieldFlagPositions = count(1) })
        local map = fakeMap()
        expect(function() BG:DrawFlags(map, 1460) end).toNotThrow()
        expect(#map.icons).toBe(0)
    end)

    it("sem GetNumBattlefieldFlagPositions, não desenha nem dá erro", function()
        local _, BG = load({ C_PvP = { GetBattlefieldFlagPosition = function() return 0.5, 0.5, 1 end } })
        local map = fakeMap()
        expect(function() BG:DrawFlags(map, 1460) end).toNotThrow()
        expect(#map.icons).toBe(0)
    end)
end)

describe("Battleground: ligação com o mapa (#349)", function()
    it("liga Nx.Map:DrawBattlefieldFlags ao carregar o Carbonite", function()
        local env = load({
            GetNumBattlefieldFlagPositions = count(1),
            C_PvP = { GetBattlefieldFlagPosition = function() return 0.5, 0.5, 7 end },
        })
        local map = fakeMap()
        env.Nx = { Map = map }
        env.Carbonite.Core.EventBus:Fire("CARBONITE_LOADED")
        expect(type(map.DrawBattlefieldFlags)).toBe("function")
        map:DrawBattlefieldFlags(1460)
        expect(#map.icons).toBe(1)
        expect(map.icons[1].tex).toBe(7)
    end)

    it("o MapEngine desenha as bandeiras só por ela, sem a global antiga", function()
        local src = loader.read("Carbonite/Modules/Map/MapEngine.lua")
        expect(src:find("GetBattlefieldFlagPosition", 1, true)).toBeNil()
        local _, uses = src:gsub("DrawBattlefieldFlags", "")
        expect(uses).toBe(2)  -- a guarda e a chamada, no Update
    end)
end)
