-- Tempo até o alvo no HUD (#371): sem tempo em voo de pouso desconhecido e
-- em minutos e segundos, no lugar do minuto decimal ("2.3 min").
-- Carbonite/Modules/HUD/HUDEngine.lua

local function load(state)
    local env = wow.lenientEnv({
        UnitOnTaxi = function() return state.taxi end,
    })
    local HUD = {}
    env.Carbonite.GetModule = function() return HUD end
    env.Nx = wow.namespace({ Map = { TaxiX = state.taxiX } })
    loader.run(env, "Carbonite/Modules/HUD/HUDEngine.lua")
    return HUD
end

local PT = { secs = "s", mins = "min" }

describe("formato do tempo do HUD (#371)", function()
    local HUD = load({})

    it("abaixo de um minuto, só segundos", function()
        expect(HUD.FormatETA(45, PT)).toBe("45 s")
        expect(HUD.FormatETA(0.4, PT)).toBe("0 s")
    end)

    it("abaixo de dez minutos, minutos e segundos", function()
        expect(HUD.FormatETA(138, PT)).toBe("2 min 18 s")
        expect(HUD.FormatETA(59.6, PT)).toBe("1 min 0 s")
        expect(HUD.FormatETA(599.4, PT)).toBe("9 min 59 s")
    end)

    it("a partir de dez minutos, só minutos arredondados", function()
        expect(HUD.FormatETA(599.6, PT)).toBe("10 min")
        expect(HUD.FormatETA(725, PT)).toBe("12 min")
        expect(HUD.FormatETA(755, PT)).toBe("13 min")
    end)

    it("as unidades vêm das traduções", function()
        expect(HUD.FormatETA(138, { secs = "secs", mins = "mins" })).toBe("2 mins 18 secs")
        local ptBR = loader.read("Carbonite/Locales/ptBR/Main.lua")
        expect(ptBR:find('L["secs"] = "s"', 1, true) ~= nil).toBe(true)
        expect(ptBR:find('L["mins"] = "min"', 1, true) ~= nil).toBe(true)
    end)
end)

describe("quando o HUD mostra o tempo (#371)", function()
    local moving = { PlyrSpeed = 26 }

    it("em movimento fora do voo, mostra", function()
        expect(load({ taxi = false }).ShowsETA(moving)).toBe(true)
    end)

    it("em voo com pouso conhecido, mostra", function()
        expect(load({ taxi = true, taxiX = 1500 }).ShowsETA(moving)).toBe(true)
    end)

    it("em voo sem pouso conhecido, não mostra", function()
        expect(load({ taxi = true }).ShowsETA(moving)).toBe(false)
    end)

    it("parado, não mostra", function()
        expect(load({ taxi = false }).ShowsETA({ PlyrSpeed = 0 })).toBe(false)
    end)

    it("o Update usa as duas e não monta mais o minuto decimal", function()
        local src = loader.read("Carbonite/Modules/HUD/HUDEngine.lua")
        expect(src:find("if HUD.ShowsETA(map) then", 1, true) ~= nil).toBe(true)
        expect(src:find("HUD.FormatETA(eta, ", 1, true) ~= nil).toBe(true)
        expect(src:find('%.1f " .. L["mins"]', 1, true)).toBe(nil)
    end)
end)
