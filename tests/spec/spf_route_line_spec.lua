-- Com o Shortest Path Forever guiando, a linha do mapa é a jornada dele (#333).
-- Carbonite/Modules/Map/MapEngine.lua

describe("linha do mapa com o Shortest Path Forever guiando", function()
    local src = loader.read("Carbonite/Modules/Map/MapEngine.lua"):gsub("\r\n", "\n")

    local function chunk(from, to, env)
        local s = assert(src:find(from, 1, true))
        local e = assert(src:find(to, s, true))
        local fn = assert(loadstring(src:sub(s, e - 1)))
        setfenv(fn, env)
        fn()
    end

    local function load(journey)
        local Nx = { Map = {}, db = { profile = { Map = { RouteUse = true } } } }
        local built = {}
        local env = setmetatable({
            Nx = Nx,
            tinsert = table.insert,
            wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
            UnitOnTaxi = function() return false end,
            IsInInstance = function() return false end,
        }, { __index = _G })
        env.Carbonite = { Modules = {
            Map = {
                GroundRoute = {
                    PlaceToWorld = function(_, p) if p then return p.map, p.x * 100, p.y * 100 end end,
                    Expand = function(_, _, tr) return tr end,
                },
                Pathing = { BuildPath = function(_, _, _, _, _, _, x) built[#built + 1] = x end },
            },
            Integrations = { Navigator = {
                SPFLeads = function() return true end,
                SPFDrawsMinimap = function() return true end,
                SPFJourney = function() if journey then return journey.legs, journey.target end end,
            } },
        } }
        chunk("function Nx.Map:CalcTracking()", "\n---\n-- Shortest Path Forever's journey", env)
        chunk("function Nx.Map:SPFSteps(navigator)", "-- end SPFSteps", env)
        Nx.Map.TaxiLanding = function() end
        Nx.Map.GetDisplayableMapForPlayer = function() return 1411 end
        Nx.Map.PlyrX, Nx.Map.PlyrY = 0, 0
        return Nx.Map, built
    end

    local A = { TargetName = "A", MapId = 1411, TargetMX = 10, TargetMY = 10 }
    local B = { TargetName = "B", MapId = 1411, TargetMX = 90, TargetMY = 90 }
    local C = { TargetName = "C", MapId = 1411, TargetMX = 95, TargetMY = 95 }

    it("desenha as etapas até a parada atual e tira as que já passaram", function()
        local map, built = load({ target = B, legs = {
            { mode = "walk", text = "Mestre de voo", to = { map = 1411, x = .2, y = .2 } },
            { mode = "flight", text = "Voo", to = { map = 1411, x = .8, y = .8 } },
            { mode = "walk", text = "B", to = { map = 1411, x = .9, y = .9 } },
        } })
        map.Targets = { A, B, C }
        map:CalcTracking()
        local names = {}
        for i, t in ipairs(map.Tracking) do names[i] = t.TargetName end
        expect(table.concat(names, ",")).toBe("Mestre de voo,Voo,B,C")
        expect(map.Tracking[1].Mode).toBeNil()
        expect(map.Tracking[2].Mode).toBe("F")
        expect(map.Tracking[2].TargetMX).toBe(80)
        expect(map.SPFMinimapLine).toBe(true)
        expect(#built).toBe(0)                      -- no path of Carbonite's mixed in
        expect(map.Tracking[4].Mode).toBe("T")      -- later stop: marker, no trail
        expect(C.Mode).toBeNil()
    end)

    it("teleporte não desenha trilha; etapa sem lugar conhecido é pulada", function()
        local map = load({ target = A, legs = {
            { mode = "teleport", text = "Pedra", to = { map = 1411, x = .5, y = .5 } },
            { mode = "boat", text = "Barco" },
            { mode = "walk", text = "A", to = { map = 1411, x = .1, y = .1 } },
        } })
        map.Targets = { A }
        map:CalcTracking()
        expect(#map.Tracking).toBe(2)
        expect(map.Tracking[1].Mode).toBe("T")
        expect(map.Tracking[2]).toBe(A)
    end)

    it("sem plano do SPF ainda, só o marcador: nenhuma rota do Carbonite", function()
        local map, built = load(nil)
        map.Targets = { A }
        map:CalcTracking()
        expect(#built).toBe(0)
        expect(#map.Tracking).toBe(1)
        expect(map.Tracking[1].Mode).toBe("T")
        expect(map.Tracking[1].TargetMX).toBe(10)
        map.Tracking[1].dist = 5                    -- the target list reads it
        expect(A.dist).toBe(5)
        A.dist = nil
    end)
end)
