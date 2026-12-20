-- Carbonite.Quests/Detection.lua: sons de missão concluída (#354)

-- As listas de sons como o jogo as carrega, do OptionsEngine.lua.
local function soundLists()
    local env = wow.lenientEnv()
    env.Nx = wow.namespace({ Opts = {} })
    loader.run(env, "Carbonite/Modules/Options/OptionsEngine.lua")
    return env.Nx.OptsDataSounds, env.Nx.OptsDataSoundsIDs
end

-- Carrega o Detection.lua com os sons marcados em `quest` (Snd1..Snd8) e
-- devolve Nx.Quest e a lista do que tocou.
local function load(quest)
    local names, ids = soundLists()
    local played = {}
    local env = wow.lenientEnv({ random = function(a) return a end })
    env.Nx = wow.namespace({
        OptsDataSounds = names,
        OptsDataSoundsIDs = ids,
        qdb = { profile = { Quest = quest or {} } },
    })
    env.Nx.PlaySoundFile = function(_, file) played[#played + 1] = file end
    loader.run(env, "Carbonite.Quests/Detection.lua")
    return env.Nx.Quest, played
end

describe("sons de missão concluída", function()
    it("a caixa do Peão toca o 'Serviço feito!' pelo ID do arquivo", function()
        local Quest, played = load()
        Quest:PlaySound(2)
        expect(played[1]).toBe(558132)
    end)

    it("o som do Carbonite continua tocando o arquivo do addon", function()
        local Quest, played = load()
        Quest:PlaySound(1)
        expect(played[1]).toBe("Interface\\AddOns\\Carbonite\\Snd\\QuestComplete.ogg")
    end)

    it("ao concluir a missão, o sorteio entre os marcados também usa o ID", function()
        local Quest, played = load({ Snd2 = true })
        Quest:PlaySound()
        expect(played[1]).toBe(558132)
    end)

    it("os sons do jogo (2 a 8) têm ID numérico, um para cada som da lista", function()
        local names, ids = soundLists()
        expect(#ids).toBe(#names)
        for n = 2, #ids do
            expect(type(ids[n]) == "number" and n or "sem ID: " .. n).toBe(n)
        end
    end)
end)
