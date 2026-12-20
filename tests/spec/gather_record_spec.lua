-- Carbonite/Modules/Gather/Gather.lua: a coleta gravada onde o jogador está.
-- Vinha do módulo de Eventos, que saiu do addon (#359).

local function load(opts)
    opts = opts or {}
    local calls = { herb = {}, mine = {}, timber = {}, misc = {}, guide = 0 }
    local map = {
        PlyrRZX = not opts.noPos and 40 or nil, PlyrRZY = 50,
        Guide = { Update = function() calls.guide = calls.guide + 1 end },
    }
    local env = wow.env()
    env.Nx = {
        db = { profile = { Guide = { GatherEnabled = opts.enabled ~= false } } },
        Map = {
            DungeonLevel = 0,
            GetRealMapId = function() return 1429 end,
            GetMap = function() return map end,
        },
        HerbNameToId = function(_, name) return name == "Peacebloom" and 2 or nil end,
        MineNameToId = function(_, name) return name == "Copper Vein" and 1 or nil end,
        GatherHerb = function(_, ...) calls.herb[#calls.herb + 1] = { ... } end,
        GatherMine = function(_, ...) calls.mine[#calls.mine + 1] = { ... } end,
        GatherTimber = function(_, ...) calls.timber[#calls.timber + 1] = { ... } end,
        Gather = function(_, ...) calls.misc[#calls.misc + 1] = { ... } end,
    }
    loader.run(env, "Carbonite/Modules/Gather/Gather.lua")
    return env.Carbonite.Modules.Gather, calls, env
end

describe("coleta gravada onde o jogador está (#359)", function()
    it("erva: grava com o id, o mapa e a posição, e atualiza o guia", function()
        local G, calls, env = load()
        G:GatheredHerb("Peacebloom")
        expect(#calls.herb).toBe(1)
        local c = calls.herb[1]
        expect(c[1]).toBe(2)
        expect(c[2]).toBe(1429)
        expect(c[3]).toBe(40)
        expect(c[4]).toBe(50)
        expect(calls.guide).toBe(1)
        expect(env.Carbonite.Core.EventBus.fired[1][1]).toBe("GATHER_RECORDED")
    end)

    it("minério: grava com o id do minério", function()
        local G, calls = load()
        G:GatheredMine("Copper Vein")
        expect(#calls.mine).toBe(1)
        expect(calls.mine[1][1]).toBe(1)
    end)

    it("nome desconhecido não grava nem mexe no guia", function()
        local G, calls = load()
        G:GatheredHerb("Pedra qualquer")
        expect(#calls.herb).toBe(0)
        expect(calls.guide).toBe(0)
    end)

    it("com a coleta desligada, não grava", function()
        local G, calls = load({ enabled = false })
        G:GatheredHerb("Peacebloom")
        G:GatheredOpen("Art")
        expect(#calls.herb).toBe(0)
        expect(#calls.misc).toBe(0)
    end)

    it("sem a posição do jogador, não grava", function()
        local G, calls = load({ noPos = true })
        G:GatheredMine("Copper Vein")
        expect(#calls.mine).toBe(0)
    end)

    it("madeira: o tamanho vem do nome", function()
        local G, calls = load()
        G:GatheredTimber("Small Timber")
        G:GatheredTimber("Medium Timber")
        G:GatheredTimber("Large Timber")
        G:GatheredTimber("Galho")
        expect(#calls.timber).toBe(3)
        expect(calls.timber[1][1]).toBe(1)
        expect(calls.timber[2][1]).toBe(2)
        expect(calls.timber[3][1]).toBe(3)
    end)

    it("objetos abertos vão para a lista Misc", function()
        local G, calls = load()
        G:GatheredOpen("Gas")
        expect(calls.misc[1][1]).toBe("Misc")
        expect(calls.misc[1][2]).toBe("Gas")
        expect(calls.misc[1][3]).toBe(1429)
        expect(calls.misc[1][7]).toBe("ShowGatherA")
    end)

    it("o lançamento de coleta grava pelo módulo Gather", function()
        local src = loader.read("Carbonite/Modules/UserEvents/EventHandlers.lua")
        expect(src:find("Gather:GatheredHerb(NxL.GatherTarget)", 1, true)).toBeTruthy()
        expect(src:find("Gather:GatheredMine(NxL.GatherTarget)", 1, true)).toBeTruthy()
        expect(src:find("UEvents", 1, true)).toBeNil()
        -- EventHandlers.lua carrega antes do Gather.lua: o módulo é buscado
        -- na hora do lançamento, não guardado num local na carga do arquivo.
        expect(src:find("\nlocal Gather = ", 1, true)).toBeNil()
        expect(src:find("        local Gather = Carbonite.Modules.Gather", 1, true)).toBeTruthy()
    end)
end)
