-- Nx.Quest:TellPartyOfChanges in Carbonite.Quests/Detection.lua (#365): what goes to
-- the party chat when a quest objective changes.

-- One quest (id 100) at log index 3. `old` holds its objectives at the last reading,
-- { text, done } each; `now` holds what the log gives now. `logIds` says which quest
-- each log index holds now.
local function broadcast(case)
    local env = wow.lenientEnv()
    local sent = {}
    local logIds = case.logIds or { [3] = 100 }
    local now = case.now or {}
    env.Nx = wow.namespace({
        Quest = {},
        Compat = { Api = { Quest = {
            GetNumEntries = function() return 5, 3 end,
            GetQuestIDForLogIndex = function(_, qi) return logIds[qi] end,
            GetObjectiveForLogIndex = function(_, n, qi)
                local o = qi == 3 and now[n]
                if o then return o[1], "item", o[2] end
            end,
        } } },
        Com = { Send = function(_, chan, msg) sent[#sent + 1] = chan .. ":" .. msg end },
        qdb = { profile = { Quest = {
            BroadcastQChanges = case.on ~= false,
            BroadcastQChangesNum = case.num or 999,
        } } },
    })
    loader.run(env, "Carbonite.Quests/Detection.lua")
    local Quest = env.Nx.Quest
    local old = case.old or {}
    local cur = { QI = 3, QId = 100, LBCnt = #old }
    for n, o in ipairs(old) do
        cur[n] = o[1]
        cur[n + 100] = o[2]
    end
    Quest.RealQEntries = 5
    Quest.CurQ = { cur }
    Quest:TellPartyOfChanges()
    return sent
end

describe("anúncio de missões no chat do grupo (#365)", function()
    it("manda o objetivo que acabou de ser concluído", function()
        local sent = broadcast({ old = { { "Carne de Lobo: 7/8", false } },
                                 now = { { "Carne de Lobo: 8/8", true } } })
        expect(sent).toEqual({ "P:Carne de Lobo: 8/8" })
    end)

    it("com a opção desligada, não manda nada", function()
        local sent = broadcast({ on = false,
                                 old = { { "Carne de Lobo: 7/8", false } },
                                 now = { { "Carne de Lobo: 8/8", true } } })
        expect(#sent).toBe(0)
    end)

    it("não manda nada quando o índice agora é de outra missão (diário reordenado ao mudar de zona)", function()
        local sent = broadcast({ logIds = { [3] = 200 },
                                 old = { { "Carne de Lobo: 7/8", false }, { "Fale com Grull", false } },
                                 now = { { "Presas de Javali: 8/8", true }, { "Explore a mina", true } } })
        expect(#sent).toBe(0)
    end)

    it("com o limite padrão, a contagem que sobe sem concluir não manda", function()
        local sent = broadcast({ old = { { "Carne de Lobo: 3/8", false } },
                                 now = { { "Carne de Lobo: 4/8", false } } })
        expect(#sent).toBe(0)
    end)

    it("com limite 1, cada aumento da contagem manda", function()
        local sent = broadcast({ num = 1,
                                 old = { { "Carne de Lobo: 3/8", false } },
                                 now = { { "Carne de Lobo: 4/8", false } } })
        expect(sent).toEqual({ "P:Carne de Lobo: 4/8" })
    end)

    it("com limite 4, manda só ao passar de um múltiplo", function()
        expect(#broadcast({ num = 4, old = { { "Carne de Lobo: 1/8", false } },
                            now = { { "Carne de Lobo: 3/8", false } } })).toBe(0)
        expect(broadcast({ num = 4, old = { { "Carne de Lobo: 3/8", false } },
                           now = { { "Carne de Lobo: 5/8", false } } })).toEqual({ "P:Carne de Lobo: 5/8" })
    end)

    it("não manda quando a contagem desce", function()
        local sent = broadcast({ num = 1,
                                 old = { { "Carne de Lobo: 5/8", false } },
                                 now = { { "Carne de Lobo: 4/8", false } } })
        expect(#sent).toBe(0)
    end)

    it("não manda na primeira leitura de um objetivo", function()
        for _, first in ipairs({ "?", "" }) do
            expect(#broadcast({ num = 1, old = { { first } },
                                now = { { "Carne de Lobo: 0/8", false } } })).toBe(0)
            expect(#broadcast({ old = { { first } },
                                now = { { "Carne de Lobo: 8/8", true } } })).toBe(0)
        end
    end)

    it("não manda quando o jogo ainda não tem o texto", function()
        local sent = broadcast({ old = { { "Carne de Lobo: 7/8", false } }, now = { { "", true } } })
        expect(#sent).toBe(0)
    end)

    it("não manda objetivo sem contagem que muda sem ser concluído", function()
        local sent = broadcast({ num = 1,
                                 old = { { "Investigue o acampamento", false } },
                                 now = { { "Investigue o acampamento ao norte", false } } })
        expect(#sent).toBe(0)
    end)

    it("não manda objetivo que já estava concluído", function()
        local sent = broadcast({ old = { { "Carne de Lobo: 8/8", true } },
                                 now = { { "Carne de Lobo: 8/8 (Concluído)", true } } })
        expect(#sent).toBe(0)
    end)

    it("manda só o objetivo que mudou", function()
        local sent = broadcast({ old = { { "Carne de Lobo: 7/8", false }, { "Presas: 2/6", false } },
                                 now = { { "Carne de Lobo: 8/8", true }, { "Presas: 2/6", false } } })
        expect(sent).toEqual({ "P:Carne de Lobo: 8/8" })
    end)

    it("vem desligado", function()
        local env = wow.lenientEnv()
        env.Nx = wow.namespace({ Quest = {}, MaxPlayerLevel = 60 })
        loader.run(env, "Carbonite.Quests/NxQuest.lua")
        local quest = env.Nx.Quest.defaults.profile.Quest
        expect(quest.BroadcastQChanges).toBe(false)
        expect(quest.BroadcastQChangesNum).toBe(999)
    end)
end)
