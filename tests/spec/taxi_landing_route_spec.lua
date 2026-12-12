-- No voo, a rota da missão passa pelo ponto de pouso (#323).
-- Carbonite/Modules/Map/MapEngine.lua

describe("rota no voo passa pelo pouso", function()
    local src = loader.read("Carbonite/Modules/Map/MapEngine.lua")

    local function load(opts)
        local s = src:find("function Nx.Map:TaxiLanding", 1, true)
        local e = src:find("-- end TaxiLanding", 1, true)
        local chunk = assert(loadstring(src:sub(s, e - 1)))
        local Nx = { Map = { TaxiX = opts.x, TaxiY = opts.y, TaxiName = opts.name } }
        setfenv(chunk, setmetatable({
            Nx = Nx,
            UnitOnTaxi = function() return opts.taxi end,
        }, { __index = _G }))
        chunk()
        return Nx.Map
    end

    local quest = { TargetType = "Q", TargetName = "Missão", TargetMX = 500, TargetMY = 600 }

    it("em voo, com o pouso conhecido, o primeiro trecho é amarelo até o pouso", function()
        local Map = load({ taxi = true, x = 100, y = 200, name = "Vila" })
        local stop = Map:TaxiLanding(quest)
        expect(stop.Mode).toBe("F")
        expect(stop.TargetMX).toBe(100)
        expect(stop.TargetMY).toBe(200)
        expect(stop.TargetName).toBe("Vila")
        expect(stop.TargetType).toBe("Q")
        expect(stop.GroundStep).toBe(nil)
    end)

    it("fora do voo, sem pouso conhecido ou sem alvo, nada muda", function()
        expect(load({ taxi = false, x = 1, y = 2 }):TaxiLanding(quest)).toBe(nil)
        expect(load({ taxi = true }):TaxiLanding(quest)).toBe(nil)
        expect(load({ taxi = true, x = 1, y = 2 }):TaxiLanding(nil)).toBe(nil)
    end)

    it("CalcTracking põe o pouso antes dos alvos e parte dele", function()
        local a = src:find("local landing = not spfSteps and self:TaxiLanding(self.Targets[1])", 1, true)
        local b = src:find("srcX, srcY = landing.TargetMX, landing.TargetMY", 1, true)
        local loop = src:find("for n, tar in ipairs(self.Targets) do", a or 1, true)
        expect(a ~= nil and b ~= nil and loop ~= nil and a < b and b < loop).toBe(true)
    end)
end)
