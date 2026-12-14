-- The dungeon chart looks again for the dungeon while the map is drawn in an
-- instance no source knew yet (#316), and the HandyNotes and Questie icons
-- keep a fixed size on screen.

describe("Planta da masmorra: nova tentativa dentro da instância", function()
    local src = loader.read("Carbonite/Modules/Map/DungeonChart.lua")

    local function load(opts)
        local s = src:find("local RETRY_SECS", 1, true)
        local e = src:find("-- end RetryRefresh", 1, true)
        local chunk = assert(loadstring("local prefs = ...\n" .. src:sub(s, e - 1)))
        local clock = { t = 100 }
        local R = { loaded = opts.loaded, loads = 0, LoadTried = true }
        function R.InstanceID() return opts.inside and 36 or nil end
        function R:IsLoaded() return self.loaded end
        function R:Load() self.loads = self.loads + 1; if not self.LoadTried then self.loaded = true end end
        local DC = { refreshes = 0 }
        function DC:Refresh() self.refreshes = self.refreshes + 1 end
        local env = setmetatable({
            Nx = { DungeonRoutes = R },
            GetTime = function() return clock.t end,
            DC = DC,
        }, { __index = _G })
        setfenv(chunk, env)
        chunk(function() return { DungeonChartAuto = opts.auto ~= false } end)
        return DC, R, clock
    end

    it("refaz a busca a cada 2 s enquanto nenhuma fonte conhece a masmorra", function()
        local DC, _, clock = load({ inside = true, loaded = true })
        DC.Here = {}
        DC:RetryRefresh()
        DC:RetryRefresh()
        expect(DC.refreshes).toBe(1)
        clock.t = 102
        DC:RetryRefresh()
        expect(DC.refreshes).toBe(2)
    end)

    it("tenta carregar os dados das rotas uma vez por entrada", function()
        local DC, R, clock = load({ inside = true, loaded = false })
        DC:RetryRefresh()
        clock.t = 110
        DC:RetryRefresh()
        expect(R.loads).toBe(1)
        expect(R.loaded).toBe(true)
    end)

    it("não refaz quando já conhece a masmorra, fora da instância, escolhida à mão ou com o automático desligado", function()
        local DC = load({ inside = true, loaded = true })
        DC.Here = { routes = "deadmines" }
        DC:RetryRefresh()
        expect(DC.refreshes).toBe(0)
        DC = load({ inside = false, loaded = true })
        DC:RetryRefresh()
        expect(DC.refreshes).toBe(0)
        DC = load({ inside = true, loaded = true })
        DC.Browse = { src = "routes", value = "deadmines" }
        DC:RetryRefresh()
        expect(DC.refreshes).toBe(0)
        DC = load({ inside = true, loaded = true, auto = false })
        DC:RetryRefresh()
        expect(DC.refreshes).toBe(0)
    end)

    it("DC:Update chama a nova tentativa e os eventos de zona zeram o controle", function()
        expect(src:find("if not value then\r?\n%s+self:RetryRefresh%(%)") ~= nil).toBe(true)
        expect(src:find("DC.LoadRetried, DC.RetryAt = nil, nil", 1, true) ~= nil).toBe(true)
    end)
end)

describe("Ícones do HandyNotes e do Questie com tamanho fixo na tela", function()
    it("as camadas usam o modo navigation", function()
        local handy = loader.read("Carbonite.Notes/Integrations/HandyNotes.lua")
        local questie = loader.read("Carbonite.Notes/Integrations/Questie.lua")
        expect(handy:find('map:SetIconTypeScaleMode("!HANDY", "navigation")', 1, true) ~= nil).toBe(true)
        expect(questie:find('map:SetIconTypeScaleMode("!QUE", "navigation")', 1, true) ~= nil).toBe(true)
        expect(questie:find('map:SetIconTypeScaleMode("!QUE_T", "navigation")', 1, true) ~= nil).toBe(true)
        local rare = loader.read("Carbonite.Notes/Integrations/RareScanner.lua")   -- #332
        expect(rare:find('map:SetIconTypeScaleMode("!RSR", "navigation")', 1, true) ~= nil).toBe(true)
    end)

    it("IconTypes grava o modo na classe e o Renderer o respeita", function()
        local types = loader.read("Carbonite/Modules/Map/IconTypes.lua")
        local renderer = loader.read("Carbonite/Modules/Map/Renderer.lua")
        expect(types:find('Pin.SetClassField(name, "scaleMode", mode)', 1, true) ~= nil).toBe(true)
        expect(types:find("NxMap.SetIconTypeScaleMode", 1, true) ~= nil).toBe(true)
        expect(renderer:find('if cls.scaleMode == "navigation" then', 1, true) ~= nil).toBe(true)
    end)
end)
