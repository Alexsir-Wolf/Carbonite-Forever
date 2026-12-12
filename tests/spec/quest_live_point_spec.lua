-- O ponto do jogo vale quando está mais perto que o do catálogo (#336)
-- Carbonite.Quests/Tracking.lua

local ZONE, OTHER = 2548, 1428

local function resolve(opts)
    local env = wow.lenientEnv({
        IsInInstance = function() return false end,
        GetTime = function() return 1 end,
        C_QuestLog = {
            GetNextWaypoint = function()
                if opts.live then return opts.live[1], opts.live[2], opts.live[3] end
            end,
            GetQuestsOnMap = function() return {} end,
            GetQuestObjectives = function() return opts.objectives or { { finished = false } } end,
        },
    })
    env.Nx = wow.namespace({
        Map = wow.namespace({
            MapWorldInfo = { [ZONE] = { City = true }, [OTHER] = { City = true } },
            GetMap = function() return { PlyrX = 58, PlyrY = 46 } end,
            GetWorldPos = function(_, _, x, y) return x, y end,
        }),
    })
    loader.run(env, "Carbonite.Quests/Tracking.lua")
    local Q = env.Nx.Quest
    Q.UnpackObjectiveNew = function() return "Peixe do rio", ZONE, nil end
    Q.IsUsableObjective = function() return true end
    Q.IsKnownZone = function() return true end
    Q.IsInstanceZone = function() return false end
    Q.GetClosestObjectivePos = function() return 43, 48, ZONE, opts.inside end
    return Q.ResolveTrackTarget(Q, { Objectives = { { "peixe" } } }, 95955, 1, false)
end

describe("destino da missão: ponto do jogo e ponto do catálogo", function()
    it("o ponto do jogo mais perto vence, com o nome do objetivo", function()
        local res = resolve({ live = { ZONE, 0.54, 0.47 } })
        expect(res.source).toBe("live")
        expect(math.abs(res.x1 - 54) < 1e-9).toBe(true)
        expect(res.name).toBe("Peixe do rio")
    end)

    it("fica o catálogo quando ele está mais perto ou o jogo não tem ponto", function()
        expect(resolve({ live = { ZONE, 0.10, 0.90 } }).x1).toBe(43)
        expect(resolve({}).x1).toBe(43)
    end)

    it("com mais de um objetivo pendente, o ponto do jogo pode ser de outro", function()
        local two = { { finished = false }, { finished = false } }
        expect(resolve({ live = { ZONE, 0.54, 0.47 }, objectives = two }).x1).toBe(43)
        local oneDone = { { finished = true }, { finished = false } }
        expect(resolve({ live = { ZONE, 0.54, 0.47 }, objectives = oneDone }).source).toBe("live")
    end)

    it("ponto em outro mapa ou jogador já na área: não troca", function()
        expect(resolve({ live = { OTHER, 0.54, 0.47 } }).x1).toBe(43)
        expect(resolve({ live = { ZONE, 0.54, 0.47 }, inside = true }).x1).toBe(43)
    end)
end)
