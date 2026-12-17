-- Quem dá missões no mapa: só as que o personagem pode pegar (#337). O QuestieDB decide os
-- pré-requisitos quando os lista, a missão concluída vem do próprio jogo e o nível mínimo do
-- QuestieDB também conta. Regras do QuestieDB.IsDoable do Questie.

-- QuestieDB falso: cada missão é uma tabela pelos nomes dos campos.
local function fakeLib(quests)
    return {
        Quest = {
            GetAll = function(id, keys)
                local q = quests[id] or {}
                local out = {}
                for i, k in ipairs(keys or {}) do out[i] = q[k] end
                return out
            end,
        },
        Support = { Get = function() return nil end },
    }
end

-- opts: quests (QuestieDB), done (concluídas pelo jogo), history (concluídas no histórico do
-- Carbonite), inLog (no diário), prev (Nx.QuestPrev), noQuestie (sem QuestieDB).
local function env(opts)
    opts = opts or {}
    local e = wow.lenientEnv(nil, opts.noQuestie and { "GetLibQuestieDB", "LibQuestieDB" } or nil)
    e.UnitLevel = function() return 30 end
    e.GetMaxPlayerLevel = function() return 60 end
    if not opts.noQuestie then
        local lib = fakeLib(opts.quests or {})
        e.GetLibQuestieDB = function() return lib end
    end
    e.C_QuestLog = { IsQuestFlaggedCompleted = function(q) return (opts.done or {})[q] == true end }
    e.Nx = wow.namespace({
        QuestPrev = opts.prev or {},
        Quest = wow.namespace({ IdToCurQ = opts.inLog or {} }),
    })
    function e.Nx.Quest:GetQuest(qId) return (opts.history or {})[qId] and "C" or nil end
    return e
end

-- Carbonite.Quests como no jogo: BlizzardLog.lua (PrereqMet) e QuestieSource.lua.
local function quest(opts)
    local e = env(opts)
    loader.run(e, "Carbonite.Quests/BlizzardLog.lua", "Carbonite.Quests")
    loader.run(e, "Carbonite.Quests/QuestieSource.lua", "Carbonite.Quests")
    return e.Nx.Quest
end

describe("pré-requisitos do QuestieDB (#337)", function()
    it("exemplo do relato: a 92749 espera a 92748", function()
        local quests = { [92749] = { preQuestSingle = { 92748 } } }
        expect(quest({ quests = quests }):PrereqMet(92749)).toBe(false)
        expect(quest({ quests = quests, done = { [92748] = true } }):PrereqMet(92749)).toBe(true)
        expect(quest({ quests = quests, history = { [92748] = true } }):PrereqMet(92749)).toBe(true)
    end)

    it("preQuestSingle: basta uma", function()
        local quests = { [100] = { preQuestSingle = { 1, 2 } } }
        expect(quest({ quests = quests, done = { [2] = true } }):PrereqMet(100)).toBe(true)
        expect(quest({ quests = quests }):PrereqMet(100)).toBe(false)
    end)

    it("preQuestGroup: todas, e a excludente concluída vale pela outra", function()
        local quests = { [100] = { preQuestGroup = { 1, 2 } }, [1] = { exclusiveTo = { 3 } } }
        expect(quest({ quests = quests, done = { [1] = true } }):PrereqMet(100)).toBe(false)
        expect(quest({ quests = quests, done = { [1] = true, [2] = true } }):PrereqMet(100)).toBe(true)
        expect(quest({ quests = quests, done = { [3] = true, [2] = true } }):PrereqMet(100)).toBe(true)
    end)

    it("preQuestGroup: número negativo pede a própria missão", function()
        local quests = { [100] = { preQuestGroup = { -1, 2 } }, [1] = { exclusiveTo = { 3 } } }
        expect(quest({ quests = quests, done = { [3] = true, [2] = true } }):PrereqMet(100)).toBe(false)
        expect(quest({ quests = quests, done = { [1] = true, [2] = true } }):PrereqMet(100)).toBe(true)
    end)

    it("com preQuestSingle, o preQuestGroup não conta", function()
        local quests = { [100] = { preQuestSingle = { 1 }, preQuestGroup = { 2 } } }
        expect(quest({ quests = quests, done = { [1] = true } }):PrereqMet(100)).toBe(true)
        expect(quest({ quests = quests, done = { [2] = true } }):PrereqMet(100)).toBe(false)
    end)

    it("o QuestieDB decide no lugar do Nx.QuestPrev", function()
        local quests = { [100] = { preQuestSingle = { 1, 2 } } }
        expect(quest({ quests = quests, prev = { [100] = 1 }, done = { [2] = true } }):PrereqMet(100)).toBe(true)
    end)

    it("sem pré-requisito no QuestieDB, ou sem QuestieDB, vale o Nx.QuestPrev", function()
        expect(quest({ quests = { [100] = {} }, prev = { [100] = 1 } }):PrereqMet(100)).toBe(false)
        expect(quest({ quests = { [100] = {} }, prev = { [100] = 1 }, done = { [1] = true } }):PrereqMet(100)).toBe(true)
        expect(quest({ noQuestie = true, prev = { [100] = 1 } }):PrereqMet(100)).toBe(false)
        expect(quest({ noQuestie = true, prev = { [100] = 1 }, history = { [1] = true } }):PrereqMet(100)).toBe(true)
        expect(quest({ noQuestie = true }):PrereqMet(100)).toBe(true)
    end)
end)

describe("missão seguinte e nível do QuestieDB (#337)", function()
    it("a seguinte da cadeia concluída ou no diário tira a missão", function()
        local quests = { [100] = { nextQuestInChain = 101 } }
        expect(quest({ quests = quests }):MeetsQuestieRequirements(100)).toBe(true)
        expect(quest({ quests = quests, done = { [101] = true } }):MeetsQuestieRequirements(100)).toBe(false)
        expect(quest({ quests = quests, inLog = { [101] = 1 } }):MeetsQuestieRequirements(100)).toBe(false)
    end)

    it("dá o nível mínimo do QuestieDB", function()
        local Q = quest({ quests = { [92749] = { requiredLevel = 9 }, [100] = {} } })
        expect(Q:QuestieRequiredLevel(92749)).toBe(9)
        expect(Q:QuestieRequiredLevel(100)).toBeNil()
        expect(quest({ noQuestie = true }):QuestieRequiredLevel(92749)).toBeNil()
    end)
end)

-- Nx.Map.Guide:QuestGiverAvailable com o Nx.Quest de verdade (BlizzardLog + QuestieSource).
local function guide(opts)
    local e = env(opts)
    loader.run(e, "Carbonite.Quests/BlizzardLog.lua", "Carbonite.Quests")
    loader.run(e, "Carbonite.Quests/QuestieSource.lua", "Carbonite.Quests")
    e.Nx.QuestFreq = opts.freq or {}
    e.Nx.Map = wow.namespace({ Guide = {} })
    loader.run(e, "Carbonite/Data/Shared/NxMapGuide.lua")
    return e.Nx.Map.Guide
end

describe("quem dá missões no mapa (#337)", function()
    it("a missão concluída pelo jogo some, mesmo fora do histórico", function()
        expect(guide({ done = { [100] = true } }):QuestGiverAvailable(100, 1, 20)).toBe(false)
        expect(guide({}):QuestGiverAvailable(100, 1, 20)).toBe(true)
    end)

    it("diária marcada pelo jogo some; a que só o histórico tem continua", function()
        expect(guide({ done = { [100] = true }, freq = { [100] = 1 } }):QuestGiverAvailable(100, 1, 20)).toBe(false)
        expect(guide({ history = { [100] = true }, freq = { [100] = 1 } }):QuestGiverAvailable(100, 1, 20)).toBe(true)
    end)

    it("nível mínimo do QuestieDB acima do personagem", function()
        local quests = { [92749] = { requiredLevel = 9 } }
        expect(guide({ quests = quests }):QuestGiverAvailable(92749, 0, 5)).toBe(false)
        expect(guide({ quests = quests }):QuestGiverAvailable(92749, 0, 9)).toBe(true)
    end)

    it("pré-requisito do QuestieDB e missão seguinte", function()
        local quests = { [92750] = { preQuestSingle = { 92748 } }, [100] = { nextQuestInChain = 101 } }
        expect(guide({ quests = quests }):QuestGiverAvailable(92750, 0, 20)).toBe(false)
        expect(guide({ quests = quests, done = { [92748] = true } }):QuestGiverAvailable(92750, 0, 20)).toBe(true)
        expect(guide({ quests = quests, done = { [101] = true } }):QuestGiverAvailable(100, 0, 20)).toBe(false)
    end)

    it("com o filtro desligado, a concluída pelo jogo fica em cinza", function()
        local src = loader.read("Carbonite/Data/Shared/NxMapGuide.lua")
        expect(src:find('elseif status == "C" or FlaggedDone (qId) then', 1, true) ~= nil).toBe(true)
    end)
end)
