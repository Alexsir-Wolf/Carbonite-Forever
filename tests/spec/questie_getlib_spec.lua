-- Carbonite.Quests/QuestieSource.lua pede o QuestieDB por GetLibQuestieDB, contrato 6 (#312).
-- A global LibQuestieDB fica só para o QuestieDB anterior ao 1.1.12.

local ADDON = "Carbonite.Quests"

-- QuestieDB falso: a missão 100 que o Carbonite tem pela metade, XP da missão 2, a missão 300
-- que pede Mineração 50 e a 400, de evento.
local function fakeLib(opts)
    opts = opts or {}
    local questie = {
        [100] = { "Velha", { { 50 } }, { { 51 } }, 1, 5, 0, 0, nil, nil, nil, nil, 0, 215 },
    }
    local npcs = {
        [50] = { name = "Quem Dá", spawns = { [215] = { { 47, 61 } } } },
        [51] = { name = "Quem Recebe", spawns = { [215] = { { 33, 44 } } } },
    }
    return {
        RequireContract = opts.requireContract or function() return true end,
        Quest = {
            Get = function() end,
            GetAll = function(id, keys)
                if keys and keys[1] == "requiredSkill" then return id == 300 and { { 186, 50 } } or {} end
                if keys and keys[1] == "questFlags" then return id == 400 and { 0, 2, 0 } or {} end
                return questie[id]
            end,
            GetAllIds = function() return { 100 } end,
        },
        Npc = { Get = function(id, key) return npcs[id] and npcs[id][key] end },
        Object = { Get = function() end },
        Item = { Get = function() end },
        Support = { Get = function(name)
            if name == "QuestXP" then return { db = { [2] = { 20, 2450 } } } end
            return { private = { areaIdToUiMapId = { [215] = 1412 }, subZoneToParentZone = {} } }
        end },
        EraToForeverByUiMapId = function(_, x, y) return x, y end,
    }
end

-- Uma global LibQuestieDB que anota cada campo lido.
local function trap(reads)
    return setmetatable({}, { __index = function(_, k) reads[#reads + 1] = k end })
end

local function load(set, missing)
    local env = wow.lenientEnv(nil, missing)
    local printed = {}
    env.hooksecurefunc = function() end
    env.UnitLevel = function() return 10 end
    env.GetMaxPlayerLevel = function() return 60 end
    env.Carbonite.Compat = { Api = { Skill = { GetRank = function() return 0 end } } }
    env.Nx = wow.namespace({
        Quests = { [100] = { Quest = "Velha|1|5|1|0|0|0", End = "7|1412|32|11|22" } },
        Map = { MapWorldInfo = { [1412] = {} } },
        qdb = { profile = { Quest = { LevelsToLoad = 99 } } },
        PlFactionNum = 0,
        prt = function(...) printed[#printed + 1] = { ... } end,
        Quest = {
            IdToCurQ = {},
            Unpack = function(_, info)
                local name, side, lvl = info:match("^([^|]*)|([^|]*)|([^|]*)")
                return name, tonumber(side), tonumber(lvl)
            end,
            GetSEPos = function(_, s)
                if not s then return end
                local name, zone, _, x, y = s:match("^([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)")
                return name, tonumber(zone), tonumber(x), tonumber(y)
            end,
        },
    })
    function env.Nx.Quest:GetQuest() return nil end
    set(env)
    loader.run(env, "Carbonite.Quests/QuestieSource.lua", ADDON)
    return env.Nx.Quest, printed
end

describe("QuestieDB pelo GetLibQuestieDB (#312)", function()
    it("pede uma vez só, com o contrato 6 e o nome do addon, e usa o que ele devolve", function()
        local calls = {}
        local Quest = load(function(env)
            env.GetLibQuestieDB = function(...)
                calls[#calls + 1] = { ... }
                return fakeLib()
            end
        end)
        Quest.QuestieSource:Start()
        expect(Quest.QuestieSource.filled[1]).toBe(100)
        expect(Quest:GetXP(2)).toBe(2450)
        expect(Quest:MeetsQuestieRequirements(300)).toBe(false)
        expect(Quest:QuestieQuestKind(400)).toBe("event")
        Quest.QuestieSource:Start()
        expect(#calls).toBe(1)
        expect(calls[1]).toEqual({ 6, ADDON })
    end)

    it("com o GetLibQuestieDB, não lê a global nem chama RequireContract", function()
        local reads, contracts = {}, 0
        local Quest = load(function(env)
            env.LibQuestieDB = trap(reads)
            env.GetLibQuestieDB = function()
                return fakeLib({ requireContract = function() contracts = contracts + 1; return true end })
            end
        end)
        Quest.QuestieSource:Start()
        Quest:GetXP(2)
        Quest:MeetsQuestieRequirements(300)
        Quest:QuestieQuestKind(400)
        expect(Quest.QuestieSource.filled[1]).toBe(100)
        expect(#reads).toBe(0)
        expect(contracts).toBe(0)
    end)

    it("recusado: sem missões do QuestieDB, sem linha no chat e sem ler a global", function()
        local reads = {}
        local Quest, printed = load(function(env)
            env.LibQuestieDB = trap(reads)
            env.GetLibQuestieDB = function() return nil, "QuestieDB contract mismatch" end
            env.QuestieLoader = { ImportModule = function(_, name)
                return name == "QuestXP" and { db = { [2] = { 20, 900 } } } or nil
            end }
        end)
        Quest.QuestieSource:Start()
        expect(#Quest.QuestieSource.filled).toBe(0)
        expect(Quest:GetXP(2)).toBe(900)
        expect(Quest:MeetsQuestieRequirements(300)).toBe(true)
        expect(Quest:QuestieQuestKind(400)).toBeNil()
        expect(#printed).toBe(0)
        expect(#reads).toBe(0)
    end)

    it("erro no GetLibQuestieDB: nada quebra e sai uma linha no chat", function()
        local calls = 0
        local Quest, printed = load(function(env)
            env.GetLibQuestieDB = function()
                calls = calls + 1
                error("falhou")
            end
        end)
        Quest.QuestieSource:Start()
        Quest.QuestieSource:Start()
        expect(#Quest.QuestieSource.filled).toBe(0)
        expect(#printed).toBe(1)
        expect(calls).toBe(1)
    end)

    it("QuestieDB anterior ao 1.1.12: usa a global e confere o contrato 4", function()
        local contracts = {}
        local Quest = load(function(env)
            env.LibQuestieDB = fakeLib({ requireContract = function(c)
                contracts[#contracts + 1] = c
                return true
            end })
        end, { "GetLibQuestieDB" })
        Quest.QuestieSource:Start()
        expect(Quest.QuestieSource.filled[1]).toBe(100)
        expect(contracts[1]).toBe(4)
        expect(Quest:GetXP(2)).toBe(2450)
    end)

    it("sem QuestieDB: não faz nada e não escreve no chat", function()
        local Quest, printed = load(function() end, { "GetLibQuestieDB", "LibQuestieDB" })
        Quest.QuestieSource:Start()
        expect(#Quest.QuestieSource.filled).toBe(0)
        expect(#printed).toBe(0)
    end)

    it("o assistente reconhece o QuestieDB pela global GetLibQuestieDB", function()
        local src = loader.read("Carbonite/Modules/Assistant/Assistant.lua")
        expect(src:find('{ addon = "QuestieDB", global = "GetLibQuestieDB",', 1, true) ~= nil).toBe(true)
    end)
end)
