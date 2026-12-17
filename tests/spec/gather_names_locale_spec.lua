-- Carbonite/Modules/Gather/GatherStorage.lua: a coleta reconhece, no idioma do jogo, a erva
-- que o Forever chama de Wintersbite (Boquinha-do-inverno, item 3819, nos dados com o nome
-- novo "Dragon's Teeth") e os veios cobertos de gosma, cuja ordem das palavras muda com o
-- idioma (#373).

local function load(lang)
    local env = wow.env()
    local L = wow.locale(lang, { "Main", "Guide", "HarvestNodes" })
    env.LibStub = function() return { GetLocale = function() return L end } end
    env.Nx = { db = { profile = { Debug = { DBGather = false } } } }
    loader.run(env, "Carbonite/Modules/Gather/GatherStorage.lua")
    return env.Nx, L
end

local function indexOf(list, name)
    for i, v in ipairs(list) do
        if v[3] == name then return i end
    end
end

local NEW = { "Wintersbite", "Ooze Covered Silver Vein", "Ooze Covered Gold Vein",
    "Ooze Covered Mithril Deposit", "Ooze Covered Truesilver Deposit", "Ooze Covered Thorium Vein",
    "Ooze Covered Rich Thorium Vein" }

describe("nomes de coleta no idioma do jogo (#373)", function()
    it("pt-BR: Boquinha-do-inverno é a erva Dragon's Teeth", function()
        local Nx, L = load("ptBR")
        expect(Nx:IsGathering("Boquinha-do-inverno")).toBe(L["Herb Gathering"])
        expect(Nx:HerbNameToId("Boquinha-do-inverno")).toBe(indexOf(Nx.GatherInfo.H, L["Dragon's Teeth"]))
    end)

    it("pt-BR: veio coberto de gosma é gravado como o veio sem gosma", function()
        local Nx, L = load("ptBR")
        local M = Nx.GatherInfo.M
        expect(Nx:IsGathering("Veio de Tório Abundante e Coberto de Gosma")).toBe(L["Mining"])
        expect(Nx:MineNameToId("Veio de Tório Abundante e Coberto de Gosma")).toBe(indexOf(M, "Veio de Tório Abundante"))
        expect(Nx:MineNameToId("Veio de Tório Coberto de Gosma")).toBe(indexOf(M, "Veio de Tório Escasso"))
        expect(Nx:MineNameToId("Veio de Prata Coberto de Gosma")).toBe(indexOf(M, "Veio de Prata"))
        expect(Nx:MineNameToId("Veio de Ouro Coberto de Gosma")).toBe(indexOf(M, "Veio de Ouro"))
        expect(Nx:MineNameToId("Depósito de Mithril Coberto de Gosma")).toBe(indexOf(M, "Depósito de Mithril"))
        expect(Nx:MineNameToId("Depósito de Veraprata Coberto de Gosma")).toBe(indexOf(M, "Depósito de Veraprata"))
    end)

    it("en-US: os mesmos nós no cliente em inglês", function()
        local Nx = load("enUS")
        local M = Nx.GatherInfo.M
        expect(Nx:IsGathering("Wintersbite")).toBe("Herb Gathering")
        expect(Nx:HerbNameToId("Wintersbite")).toBe(indexOf(Nx.GatherInfo.H, "Dragon's Teeth"))
        expect(Nx:IsGathering("Ooze Covered Thorium Vein")).toBe("Mining")
        expect(Nx:MineNameToId("Ooze Covered Thorium Vein")).toBe(indexOf(M, "Small Thorium Vein"))
        expect(Nx:MineNameToId("Ooze Covered Rich Thorium Vein")).toBe(indexOf(M, "Rich Thorium Vein"))
        expect(Nx:MineNameToId("Ooze Covered Silver Vein")).toBe(indexOf(M, "Silver Vein"))
    end)

    it("os outros nomes continuam como antes", function()
        local Nx = load("ptBR")
        expect(Nx:MineNameToId("Veio de Cobre")).toBe(indexOf(Nx.GatherInfo.M, "Veio de Cobre"))
        expect(Nx:HerbNameToId("Botão-da-paz")).toBe(indexOf(Nx.GatherInfo.H, "Botão-da-paz"))
        expect(Nx:IsGathering("Javali")).toBeNil()
    end)

    it("os nomes novos estão no enUS e no ptBR", function()
        local en = loader.read("Carbonite/Locales/enUS/HarvestNodes.lua")
        local pt = loader.read("Carbonite/Locales/ptBR/HarvestNodes.lua")
        for _, key in ipairs(NEW) do
            expect(en).toContain('L["' .. key .. '"] = true')
            expect(pt).toContain('L["' .. key .. '"] = "')
        end
        expect(wow.locale("ptBR", { "HarvestNodes" })["Wintersbite"]).toBe("Boquinha-do-inverno")
    end)
end)
