-- Code that only served Retail, missing addons or nothing at all (#24)

local function tickers(isRetail)
    local env = wow.lenientEnv()
    local count = 0
    env.C_Timer = { After = function() end, NewTicker = function() count = count + 1 end }
    env.C_TaskQuest = { GetQuestsOnMap = function() return {} end }
    env.Nx = wow.namespace({ isRetail = isRetail, Quest = {}, Map = {} })
    loader.run(env, "Carbonite.Quests/MapIcons.lua")
    return count
end

describe("cache de world quests", function()
    it("não cria o timer de 1 s fora do Retail", function()
        expect(tickers(false)).toBe(0)
    end)

    it("cria o timer no Retail", function()
        expect(tickers(true)).toBe(1)
    end)
end)

describe("funções sem uso", function()
    it("Info.Combat não tem mais OnUpdate vazio", function()
        local src = loader.read("Carbonite.Info/NxInfo.lua")
        expect(src:find("Combat:OnUpdate", 1, true)).toBeNil()
        expect(src:find('"OnUpdate", self.OnUpdate', 1, true)).toBeNil()
    end)

    it("Api.Unit não tem mais GetPosition", function()
        expect(loader.read("Carbonite/Compat/Api.lua"):find("Unit:GetPosition", 1, true)).toBeNil()
    end)

    it("Notes não usa mais o WorldMapBlobFrame inexistente", function()
        expect(loader.read("Carbonite.Notes/WindowEngine.lua"):find("WorldMapBlobFrame", 1, true)).toBeNil()
    end)

    it("Quests não procura mais o NXQuestDB, que nunca existe (#91)", function()
        expect(loader.read("Carbonite.Quests/Plugin.lua"):find("NXQuestDB", 1, true)).toBeNil()
        for _, flavor in ipairs({ "Camelot", "Classic", "Tbc", "Wrath", "Cata", "Mists" }) do
            local toc = loader.read("Carbonite.Quests/Carbonite.Quests-" .. flavor .. ".toc")
            expect(toc:find("QuestDataLoader", 1, true)).toBeNil()
        end
    end)
end)

describe("prints de depuração no chat", function()
    it("o envio de posição não escreve NetSend no chat (#23)", function()
        local src = loader.read("Carbonite/Modules/MainUpdater/NXOnUpdate.lua")
        expect(src:find('"NetSend', 1, true)).toBeNil()
    end)
end)

-- Files nothing called, frames that only told missing listeners, debug-only
-- modules and the "free edition" branches (#358).
describe("limpeza do código morto (#358)", function()
    local GONE = {
        "Carbonite/Modules/AchievementHelper/AchievementHelper.lua",
        "Carbonite/Modules/Comm/AddonPrefix.lua",
        "Carbonite/Modules/Comm/CommQueue.lua",
        "Carbonite/Modules/CurrencyTracker/CurrencyTracker.lua",
        "Carbonite/Modules/DebugFlags/UnitDataCapture.lua",
        "Carbonite/Modules/EventDispatcher/EventDispatcher.lua",
        "Carbonite/Modules/HotkeyBindings/HotkeyBindings.lua",
        "Carbonite/Modules/Map/DragonRiding.lua",
        "Carbonite/Modules/Map/Pins/QuestPin.lua",
        "Carbonite/Modules/Map/TaxiCapture.lua",
        "Carbonite.Quests/QuestRouting.lua",
        "Carbonite.Quests/QuestWatchSurface.lua",
    }

    local function exists(relPath)
        local fh = io.open(loader.root .. "/" .. relPath, "rb")
        if fh then fh:close() end
        return fh ~= nil
    end

    it("os arquivos sem uso saíram e nada os carrega", function()
        local xml = loader.read("Carbonite/Modules/Modules.xml")
        local toc = loader.read("Carbonite.Quests/Carbonite.Quests-Camelot.toc")
        for _, path in ipairs(GONE) do
            expect(exists(path)).toBe(false)
            local name = path:match("([^/]+)%.lua$")
            expect(xml:find(name .. ".lua", 1, true)).toBeNil()
            expect(toc:find(name .. ".lua", 1, true)).toBeNil()
        end
    end)

    it("o MAP_REFRESH, que nunca era disparado, saiu", function()
        for _, path in ipairs({ "Carbonite/Modules/Map/Map.lua", "Carbonite.Quests/Plugin.lua",
                "Carbonite.Notes/Plugin.lua" }) do
            expect(loader.read(path):find("MAP_REFRESH", 1, true)).toBeNil()
        end
    end)

    it("não sobra ramo da versão grátis (Nx.Free)", function()
        for _, path in ipairs({ "Carbonite/Modules/Map/MapEngine.lua", "Carbonite/Modules/HUD/HUDEngine.lua",
                "Carbonite/Modules/Comm/CommEngine.lua", "Carbonite/Modules/Options/OptionsEngine.lua" }) do
            expect(loader.read(path):find("Nx.Free", 1, true)).toBeNil()
        end
    end)

    it("o menu do mapa não tem mais os chefes de raide, e a arqueologia some no Forever", function()
        local src = loader.read("Carbonite/Modules/Map/MapEngine.lua")
        expect(src:find('L["Show Instance Raid Bosses"]', 1, true)).toBeNil()
        expect(src:find("ShowRaidBoss", 1, true)).toBeNil()
        expect(src:find('if not Nx.isCamelot then%s+local item = showMenu:AddItem%(0, L%["Show Archaeology Blobs"%]')).toBeTruthy()
    end)

    it("sem janela de Com, canal global nem comandos de debug quebrados", function()
        local slash = loader.read("Carbonite/Modules/SlashHandler/SlashCommandEngine.lua")
        for _, cmd in ipairs({ '"com"', '"comt"', '"unitc"' }) do
            expect(slash:find(cmd, 1, true)).toBeNil()
        end
        expect(loader.read("Carbonite/Modules/Map/MinimapButtonEngine.lua"):find("Menu_OnShowCom", 1, true)).toBeNil()
        local com = loader.read("Carbonite/Modules/Comm/CommEngine.lua")
        expect(com:find("Comm.Global", 1, true)).toBeNil()
        expect(com:find("SendSecG", 1, true)).toBeNil()
        expect(com:find("OnJoinChanATimer", 1, true)).toBeNil()
        expect(loader.read("Carbonite/Modules/Options/OptionsEngine.lua"):find("commDisG", 1, true)).toBeNil()
    end)
end)
