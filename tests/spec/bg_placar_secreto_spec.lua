-- Campos de batalha (#385): o placar é secreto com a partida em andamento.
-- Ler ou fazer conta com ele não pode virar erro a cada atualização, e a
-- vida de um membro do grupo no tooltip do mapa também não.

-- Um valor secreto: qualquer conta, comparação ou junção dá erro, como no
-- cliente.
local SECRET_MT = {}
local function boom() error("attempt to perform arithmetic on a secret value") end
for _, op in ipairs({ "__add", "__sub", "__mul", "__div", "__mod", "__unm", "__lt", "__le", "__concat" }) do
    SECRET_MT[op] = boom
end
local function secret() return setmetatable({}, SECRET_MT) end
local function issecretvalue(v) return type(v) == "table" and getmetatable(v) == SECRET_MT end

-- CombatStats num cliente falso. `opts.legacy` é a linha da global antiga
-- GetBattlefieldScore; `opts.info` é a tabela de C_PvP.GetScoreInfoByPlayerGuid.
local function loadStats(opts)
    opts = opts or {}
    local mod = { log = { info = function() end } }
    local missing = {}
    if not opts.legacy then
        missing = { "GetBattlefieldScore", "GetNumBattlefieldScores" }
    end
    local env = wow.lenientEnv({}, missing)
    env.Carbonite.Core.Module = { New = function() return mod end }
    env.issecretvalue = issecretvalue
    env.UnitName = function() return "Eu" end
    env.UnitGUID = function() return "Player-1-0001" end
    if opts.legacy then
        env.GetNumBattlefieldScores = function() return #opts.legacy end
        env.GetBattlefieldScore = function(n) return unpack(opts.legacy[n]) end
    end
    if opts.info ~= nil or opts.scores then
        env.C_PvP = {
            GetScoreInfoByPlayerGuid = function(guid)
                if opts.infoFails then error("blocked") end
                return guid == "Player-1-0001" and opts.info or nil
            end,
            GetScoreInfo = opts.scores and function(n) return opts.scores[n] end or nil,
        }
        if opts.scores then
            env.GetNumBattlefieldScores = function() return #opts.scores end
        end
    else
        env.C_PvP = {}
    end
    env.Nx = {}
    loader.run(env, "Carbonite/Modules/CombatStats/CombatStats.lua")
    return mod, env
end

describe("campos de batalha: placar secreto (#385)", function()
    it("placar antigo secreto: não dá erro e mantém os números", function()
        local S = secret()
        local mod = loadStats({ legacy = { { "Eu", S, S, S, S, 0, 0, 0, 0, S, S } } })
        local ok, changed = pcall(mod.Refresh, mod)
        expect(ok).toBe(true)
        expect(changed).toBe(false)
        expect(mod:GetStats().KBs).toBe(0)
    end)

    it("nome secreto no placar antigo: não dá erro", function()
        local mod = loadStats({ legacy = { { secret(), 3, 5, 1, 120 } } })
        local ok = pcall(mod.Refresh, mod)
        expect(ok).toBe(true)
    end)

    it("lê a linha do jogador pela API nova", function()
        local mod = loadStats({ info = {
            killingBlows = 3, honorableKills = 5, deaths = 1, honorGained = 120.4,
            damageDone = 900, healingDone = 50,
        } })
        expect(mod:Refresh()).toBe(true)
        local s = mod:GetStats()
        expect(s.KBs).toBe(3)
        expect(s.HKs).toBe(5)
        expect(s.Deaths).toBe(1)
        expect(s.Honor).toBe(120)
        expect(s.DamDone).toBe(900)
        expect(s.HealDone).toBe(50)
    end)

    it("API nova com valores secretos: não dá erro e mantém os números", function()
        local S = secret()
        local mod = loadStats({ info = {
            killingBlows = S, honorableKills = S, deaths = S, honorGained = S, damageDone = S, healingDone = S,
        } })
        local ok, changed = pcall(mod.Refresh, mod)
        expect(ok).toBe(true)
        expect(changed).toBe(false)
    end)

    it("API nova com erro: não propaga", function()
        local mod = loadStats({ info = {}, infoFails = true })
        local ok, changed = pcall(mod.Refresh, mod)
        expect(ok).toBe(true)
        expect(changed).toBe(false)
    end)

    it("sem nenhuma API de placar: não dá erro", function()
        local mod = loadStats({})
        local ok, changed = pcall(mod.Refresh, mod)
        expect(ok).toBe(true)
        expect(changed).toBe(false)
    end)

    it("posição de golpes de misericórdia com os dos outros secretos: nil, sem erro", function()
        local mod = loadStats({ info = { killingBlows = 1 }, scores = {
            { name = "Eu", killingBlows = 1 }, { name = secret(), killingBlows = secret() },
        } })
        local ok, rank = pcall(mod.GetKBRank, mod)
        expect(ok).toBe(true)
        expect(rank).toBeNil()
    end)

    it("posição de golpes de misericórdia legível pela API nova", function()
        local mod = loadStats({ info = { killingBlows = 2, honorableKills = 2, deaths = 0, honorGained = 10 }, scores = {
            { name = "Eu", killingBlows = 2 }, { name = "Grom", killingBlows = 5 }, { name = "Thrall", killingBlows = 1 },
        } })
        mod:Refresh()
        expect(mod:GetKBRank()).toBe(2)
    end)
end)

describe("campos de batalha: resumo no chat (#385)", function()
    local function loadHandlers(show)
        local env = wow.lenientEnv()
        local said = {}
        env.Nx = {
            db = { profile = { Battleground = { ShowStats = show } } },
            prt = function(fmt, ...) said[#said + 1] = string.format(fmt, ...) end,
            Compat = {},
        }
        env.GetNumBattlefieldScores = function() error("não deve ler o placar") end
        env.GetBattlefieldScore = function() error("não deve ler o placar") end
        local rank
        env.Carbonite.Core.Module = { Get = function() return { GetKBRank = function() return rank end } end }
        loader.run(env, "Carbonite/Modules/UserEvents/EventHandlers.lua")
        return env, said, function(r) rank = r end
    end

    it("o evento do placar não é tratado fora do CombatStats", function()
        local src = loader.read("Carbonite/Modules/InitFlow/EventRegistration.lua")
        expect(src:find('"UPDATE_BATTLEFIELD_SCORE"', 1, true)).toBeNil()
    end)

    it("com a opção ligada, o resumo sai do COMBAT_STATS_UPDATED", function()
        local env, said, setRank = loadHandlers(true)
        setRank(2)
        env.Carbonite.Core.EventBus:Fire("COMBAT_STATS_UPDATED",
            { KBs = 3, Deaths = 1, HKs = 5, Honor = 120, DamDone = 0, HealDone = 0 })
        expect(#said).toBe(1)
        expect(said[1]).toContain("3 KB (#2)")
        expect(said[1]).toContain("5 HK")
    end)

    it("sem posição legível, o resumo sai sem ela", function()
        local env, said = loadHandlers(true)
        env.Carbonite.Core.EventBus:Fire("COMBAT_STATS_UPDATED",
            { KBs = 3, Deaths = 1, HKs = 5, Honor = 120, DamDone = 0, HealDone = 0 })
        expect(#said).toBe(1)
        expect(said[1]:find("#", 1, true)).toBeNil()
    end)

    it("com a opção desligada, não fala nada", function()
        local env, said = loadHandlers(false)
        env.Carbonite.Core.EventBus:Fire("COMBAT_STATS_UPDATED",
            { KBs = 3, Deaths = 1, HKs = 5, Honor = 120, DamDone = 0, HealDone = 0 })
        expect(#said).toBe(0)
    end)
end)

describe("campos de batalha: vida no tooltip do mapa (#385)", function()
    local src = loader.read("Carbonite/Modules/Map/MapEngine.lua")
    local body = src:match("\n(function Nx%.Map:UnitHealthPct%s*%(.-\nend)\r?\n")

    local function healthPct(api)
        expect(body ~= nil).toBe(true)
        local env = wow.env(api)
        env.issecretvalue = issecretvalue
        env.Nx = { Map = {} }
        local fn = assert(loadstring(body))
        setfenv(fn, env)
        fn()
        return env.Nx.Map:UnitHealthPct("raid1")
    end

    it("vida legível: a porcentagem", function()
        expect(healthPct({ UnitHealth = function() return 50 end, UnitHealthMax = function() return 200 end })).toBe(25)
    end)

    it("vida secreta: nil, sem erro", function()
        expect(healthPct({ UnitHealth = function() return secret() end, UnitHealthMax = function() return secret() end })).toBeNil()
    end)

    it("porcentagem do jogo, quando existe", function()
        expect(healthPct({ UnitHealthPercent = function() return 40 end })).toBe(40)
        expect(healthPct({ UnitHealthPercent = function() return secret() end })).toBeNil()
    end)

    it("o tooltip usa a leitura protegida", function()
        expect(src:find("local health = UnitHealth(groupUnit)", 1, true)).toBeNil()
        expect(src:find("UnitHealthPct(groupUnit)", 1, true) ~= nil).toBe(true)
    end)
end)
