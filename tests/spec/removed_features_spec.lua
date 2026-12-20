-- Funcionalidades removidas por decisão do usuário (#359): Eventos, missões de
-- mundo no Forever, câmera e grifos e a tela de abertura.

local function exists(relPath)
    local fh = io.open(loader.root .. "/" .. relPath, "rb")
    if fh then fh:close() end
    return fh ~= nil
end

describe("Eventos saíram (#359)", function()
    it("os arquivos saíram e nada os carrega", function()
        local xml = loader.read("Carbonite/Modules/Modules.xml")
        for _, name in ipairs({ "UEventsEngine", "EventLog", "UserEvents" }) do
            expect(exists("Carbonite/Modules/UserEvents/" .. name .. ".lua")).toBe(false)
            expect(xml:find("UserEvents\\" .. name .. ".lua", 1, true)).toBeNil()
        end
    end)

    it("ninguém mais chama Nx.UEvents", function()
        for _, path in ipairs({ "Carbonite/Carbonite.lua", "Carbonite/Modules/Map/MapEngine.lua",
                "Carbonite/Modules/Map/MinimapButtonEngine.lua", "Carbonite/Modules/Integrations/LDBEngine.lua",
                "Carbonite/Modules/Comm/CommEngine.lua", "Carbonite/Modules/InitFlow/SetupPipeline.lua",
                "Carbonite/Modules/SlashHandler/SlashCommandEngine.lua", "Carbonite.Info/NxInfo.lua" }) do
            expect(loader.read(path):find("UEvents", 1, true)).toBeNil()
        end
    end)

    it("sem ícones de abates no mapa nem opções de marcadores no Info", function()
        expect(loader.read("Carbonite/Modules/Map/MapEngine.lua"):find("KillShow", 1, true)).toBeNil()
        expect(loader.read("Carbonite.Info/NxInfo.lua"):find("KillIcon", 1, true)).toBeNil()
    end)

    it("a troca de mapa continua atualizando o guia", function()
        local src = loader.read("Carbonite/Modules/Map/MapEngine.lua")
        expect(src:find("guideMap.Guide:Update()", 1, true)).toBeTruthy()
    end)

    it("a lista antiga de cada personagem é apagada no login", function()
        local src = loader.read("Carbonite/Modules/PlayerCharacter/CharacterData.lua")
        expect(src:find("for _, c in pairs(Nx.db.global.Characters) do c.E = nil end", 1, true)).toBeTruthy()
        expect(src:find("ch.E = {}", 1, true)).toBeNil()
    end)
end)

describe("missões de mundo fora do Forever (#359)", function()
    it("o TOC do Forever carrega o stub no lugar da janela", function()
        local toc = loader.read("Carbonite.Quests/Carbonite.Quests-Camelot.toc")
        expect(toc:find("WorldQuestWindow.lua", 1, true)).toBeNil()
        expect(toc:find("WorldQuestNone.lua", 1, true)).toBeTruthy()
    end)

    it("os outros clientes mantêm a janela", function()
        for _, suffix in ipairs({ "", "-Classic", "-Tbc", "-Wrath", "-Cata", "-Mists" }) do
            local toc = loader.read("Carbonite.Quests/Carbonite.Quests" .. suffix .. ".toc")
            expect(toc:find("WorldQuestWindow.lua", 1, true)).toBeTruthy()
        end
    end)

    it("as ofertas de quest no mapa continuam em todos os clientes", function()
        for _, suffix in ipairs({ "", "-Classic", "-Tbc", "-Wrath", "-Cata", "-Mists", "-Camelot" }) do
            local toc = loader.read("Carbonite.Quests/Carbonite.Quests" .. suffix .. ".toc")
            expect(toc:find("QuestOffers.lua", 1, true)).toBeTruthy()
        end
        local wq = loader.read("Carbonite.Quests/WorldQuestWindow.lua")
        local offers = loader.read("Carbonite.Quests/QuestOffers.lua")
        for _, name in ipairs({ "GetRelatedQuestOffersForHub", "AddQuestHubTooltipData", "ClearQuestOfferCache",
                "GetQuestOffersForMap", "UpdateQuestOfferIcons" }) do
            expect(wq:find("function Nx.Quest:" .. name, 1, true)).toBeNil()
            expect(offers:find("function Nx.Quest:" .. name, 1, true)).toBeTruthy()
        end
    end)

    it("as ofertas carregam sozinhas e respeitam a opção desligada", function()
        local env = wow.env()
        env.Nx = { Quest = {}, qdb = { profile = { Quest = { ShowQuestOffers = false } } } }
        loader.run(env, "Carbonite.Quests/QuestOffers.lua")
        local Q = env.Nx.Quest
        Q.QuestOfferCache, Q.QuestOfferCacheMapID = {}, 1429
        Q:UpdateQuestOfferIcons({ MapId = 1429 })
        expect(Q.QuestOfferCache).toBeTruthy()
        Q:ClearQuestOfferCache()
        expect(Q.QuestOfferCache).toBeNil()
        expect(Q.QuestOfferCacheMapID).toBeNil()
    end)

    it("o stub responde aos chamadores sem abrir nada", function()
        local env = wow.env()
        env.Nx = { Quest = {} }
        loader.run(env, "Carbonite.Quests/WorldQuestNone.lua")
        local wq = env.Nx.Quest.WQList
        expect(wq:IsAvailable()).toBe(false)
        wq:Open()
        wq:Show()
        wq:Update()
    end)
end)

describe("câmera, grifos e tela de abertura saíram (#359)", function()
    it("as opções e as funções saíram, com o gancho na barra de ações", function()
        local src = loader.read("Carbonite/Modules/Options/OptionsEngine.lua")
        for _, name in ipairs({ "maxCamera", "hideGriff", "loginWin", "loginSnd",
                "NXCmdGryphonsUpdate", "NXCmdCamForceMaxDist", "MainActionBar" }) do
            expect(src:find(name, 1, true)).toBeNil()
        end
    end)

    it("a tela de abertura e o agendador que só ela usava saíram", function()
        expect(exists("Carbonite/Modules/TitleScreen/TitleScreenEngine.lua")).toBe(false)
        expect(exists("Carbonite/Modules/MainUpdater/ProcScheduler.lua")).toBe(false)
        local setup = loader.read("Carbonite/Modules/InitFlow/SetupPipeline.lua")
        expect(setup:find("Nx.Title", 1, true)).toBeNil()
        expect(setup:find("Nx.Proc", 1, true)).toBeNil()
        expect(loader.read("Carbonite/Modules/MainUpdater/NXOnUpdate.lua"):find("Nx.Proc", 1, true)).toBeNil()
    end)
end)
