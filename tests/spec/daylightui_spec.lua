-- Carbonite/Modules/Integrations/DaylightUI.lua: convivência com o DaylightUI (#394)

-- DaylightUI de mentira com a parte da API que o Carbonite usa.
local function fakeDui(over)
    over = over or {}
    local d = {
        modules = { InfoPanel = true, Quests = true },
        settings = { ["InfoPanel.map.enabled"] = true, ["InfoPanel.map.drawer"] = true, ["Quests.tracker"] = true },
        frames = { questtracker = {} },
        overrides = {}, saved = {}, handlers = {}, owners = {}, setup = false,
    }
    for k, v in pairs(over) do d[k] = v end
    d.API = {
        major = over.major or 1, minor = over.minor or 33,
        GetSetting = function(scope, path)
            if not d.modules[scope] then return nil end
            return d.settings[scope .. "." .. path]
        end,
        IsModuleEnabled = function(name) return d.modules[name] == true end,
        GetFrame = function(name) return d.frames[name] end,
        IsSetupShown = function() return d.setup end,
        For = function(name)
            d.owners[#d.owners + 1] = name
            return {
                Override = function(scope, path, value)
                    d.overrides[#d.overrides + 1] = { scope, path, value }
                    return over.noOverride == nil and { override = true } or nil
                end,
                SetSetting = function(scope, path, value)
                    if over.refuse then return false, over.refuse end
                    d.saved[#d.saved + 1] = { scope, path, value }
                    d.settings[scope .. "." .. path] = value
                    return true
                end,
                On = function(event, fn) d.handlers[event] = fn return {} end,
            }
        end,
    }
    return d
end

-- A janela do Monitor com Show e IsShown de verdade (UIEngine.lua), para o
-- teste não aceitar um método que a janela do jogo não tem.
local windowSource = loader.read("Carbonite/Modules/UI/UIEngine.lua"):gsub("\r\n", "\n")
local function watchWin(hidden)
    local s = windowSource:find("function Nx.Window:Show (show)", 1, true)
    local e = windowSource:find("--[[\nfunction Nx.Window:ShowRestore()", s, true)
    local chunk = assert(loadstring(windowSource:sub(s, e - 1)))
    local Nx = { Window = {} }
    setfenv(chunk, { Nx = Nx })
    chunk()
    local frm = { shown = not hidden, shows = 0 }
    function frm:Show() self.shown = true; self.shows = self.shows + 1 end
    function frm:Hide() self.shown = false end
    function frm:IsShown() return self.shown end
    function frm:Raise() end
    return setmetatable({ Frm = frm, SaveData = { Hide = hidden or nil } }, { __index = Nx.Window })
end

local function isHidden(win) return not win.Frm.shown and win.SaveData.Hide == true end

local function load(over)
    over = over or {}
    local env = wow.env({ DaylightUI = over.dui })
    env.InCombatLockdown = function() return env.fighting == true end
    env.CreateFrame = function(_, name)
        local frame = wow.frame(name)
        frame.SetScript = function(self, event, fn) env.scripts = env.scripts or {}; env.scripts[event] = fn end
        env.lastFrame = frame
        return frame
    end
    -- O CombatLockdown cria o quadro dele no CARBONITE_ENABLE.
    env.Carbonite.Core.EventBus = { Subscribe = function(_, _, fn) env.enable = fn end, Fire = function() end }
    loader.run(env, "Carbonite/Modules/CombatLockdown/CombatLockdown.lua")
    env.enable()
    env.messages = {}
    env.Nx = {
        db = { profile = over.profile or { MiniMap = { Own = true }, Track = {}, Version = {} } },
        ShowMessage = function(_, text) env.messages[#env.messages + 1] = text end,
    }
    if over.win ~= false then
        env.Nx.Quest = { Enabled = true, Watch = { Win = over.win or watchWin() } }
    end
    loader.run(env, "Carbonite/Modules/Integrations/DaylightUI.lua")
    return env.Carbonite.Modules.Integrations.DaylightUI, env.Nx.db.profile, env
end

describe("DaylightUI: API (#394)", function()
    it("sem o addon, nada acontece nem dá erro (CA-08)", function()
        local D, profile = load()
        expect(D:Api()).toBeNil()
        expect(D:HoldMinimap()).toBe(false)
        expect(D:CollectsButtons()).toBe(false)
        expect(D:TrackerAvailable()).toBe(false)
        expect(D:Tracker()).toBeNil()
        expect(D:SetTracker("daylightui")).toBe(false)
        expect(D:ShouldAsk()).toBe(false)
        expect(D:AfterSetup(function() end)).toBe(false)
        expect(profile.Track.QuestTracker).toBeNil()
    end)

    it("recusa outro major, um minor antigo e uma API incompleta (CA-08)", function()
        expect(load({ dui = fakeDui({ major = 2 }) }):Api()).toBeNil()
        expect(load({ dui = fakeDui({ minor = 25 }) }):Api()).toBeNil()
        expect(load({ dui = fakeDui({ minor = 26 }) }):Api() ~= nil).toBe(true)
        local broken = fakeDui()
        broken.API.GetSetting = nil
        expect(load({ dui = broken }):Api()).toBeNil()
        expect(load({ dui = {} }):Api()).toBeNil()
    end)

    it("um erro do DaylightUI não passa para o Carbonite", function()
        local dui = fakeDui()
        dui.API.For = function() error("quebrou") end
        local D = load({ dui = dui })
        expect(D:HoldMinimap()).toBe(false)
        expect(D:SetTracker("carbonite")).toBe(false)
    end)
end)

describe("DaylightUI: minimapa (#394)", function()
    it("combinado: segura o minimapa do painel, uma vez só (CA-01)", function()
        local dui = fakeDui()
        local D = load({ dui = dui })
        expect(D:HoldMinimap()).toBe(true)
        expect(D:HoldMinimap()).toBe(true)
        expect(#dui.overrides).toBe(1)
        expect(table.concat({ dui.overrides[1][1], dui.overrides[1][2], tostring(dui.overrides[1][3]) }, " "))
            .toBe("InfoPanel map.enabled false")
        expect(dui.owners[1]).toBe("Carbonite")
        -- Não grava como escolha do jogador (CA-02).
        expect(#dui.saved).toBe(0)
    end)

    it("separado, ou só o da Blizzard: não mexe no DaylightUI (CA-03)", function()
        for _, mm in ipairs({ { Own = false }, { Own = true, BlizzOnly = true } }) do
            local dui = fakeDui()
            local D = load({ dui = dui, profile = { MiniMap = mm, Track = {}, Version = {} } })
            expect(D:HoldMinimap()).toBe(false)
            expect(#dui.overrides).toBe(0)
        end
    end)

    it("sem o painel do DaylightUI (Override devolve nil) fica como está", function()
        local D = load({ dui = fakeDui({ noOverride = true }) })
        expect(D:HoldMinimap()).toBe(false)
    end)

    it("a gaveta dele junta os botões só com o minimapa e a gaveta ligados", function()
        local dui = fakeDui()
        local D = load({ dui = dui })
        expect(D:CollectsButtons()).toBe(true)
        dui.settings["InfoPanel.map.drawer"] = false
        expect(D:CollectsButtons()).toBe(false)
        dui.settings["InfoPanel.map.drawer"] = true
        dui.settings["InfoPanel.map.enabled"] = false      -- segurado pelo Carbonite
        expect(D:CollectsButtons()).toBe(false)
        dui.settings["InfoPanel.map.enabled"] = true
        dui.modules.InfoPanel = nil
        expect(D:CollectsButtons()).toBe(false)
    end)

    it("o pedido sai no OnInitialize, antes do login, com o DaylightUI já carregado", function()
        local src = loader.read("Carbonite/Modules/InitFlow/AceAddonLifecycle.lua"):gsub("\r\n", "\n")
        local db = src:find('Nx.db = LibStub("AceDB-3.0"):New', 1, true)
        local hold = src:find("daylight:HoldMinimap()", 1, true)
        expect(db ~= nil and hold ~= nil and hold > db).toBe(true)
        expect(hold < src:find("function Nx:OnProfileChanged", 1, true)).toBe(true)
        local toc = loader.read("Carbonite/Carbonite-Camelot.toc")
        expect(toc:find("## OptionalDeps: DaylightUI, DaylightUI_InfoPanel, DaylightUI_Quests", 1, true) ~= nil).toBe(true)
        -- Exigir o addon obrigaria o Carbonite a usar o nome de plugin dele.
        expect(toc:find("RequiredDeps", 1, true)).toBeNil()
        expect(toc:find("## Dependencies", 1, true)).toBeNil()
        local xml = loader.read("Carbonite/Modules/Modules.xml")
        expect(xml:find('Integrations\\DaylightUI.lua', 1, true) ~= nil).toBe(true)
    end)
end)

describe("DaylightUI: Dock de botões (#394)", function()
    local src = loader.read("Carbonite/Modules/Map/MapEngine.lua"):gsub("\r\n", "\n")
    local s = src:find("function Nx.Map.Dock:OtherCollector()", 1, true)
    local e = src:find("function Nx.Map.Dock:Create()", s, true)

    local function dock(mbb, collects)
        local chunk = assert(loadstring(src:sub(s, e - 1)))
        local Nx = { Map = { Dock = {} } }
        setfenv(chunk, {
            Nx = Nx,
            C_AddOns = { IsAddOnLoaded = function(name) return mbb and name == "MinimapButtonButton" end },
            Carbonite = { Modules = { Integrations = collects ~= nil and {
                DaylightUI = { CollectsButtons = function() return collects end } } or nil } },
        })
        chunk()
        return Nx.Map.Dock:OtherCollector()
    end

    it("deixa os botões com a gaveta do DaylightUI ou com o MinimapButtonButton", function()
        expect(dock(true, false)).toBe(true)
        expect(dock(false, true)).toBe(true)
        expect(dock(false, false)).toBe(false)
        expect(dock(false, nil)).toBe(false)
    end)
end)

describe("DaylightUI: rastreador de missões (#394)", function()
    it("diz qual está na tela; com os dois ou nenhum, nil", function()
        local dui, win = fakeDui(), watchWin()
        local D = load({ dui = dui, win = win })
        expect(D:TrackerAvailable()).toBe(true)
        expect(D:Tracker()).toBeNil()
        win:Show(false)
        expect(D:Tracker()).toBe("daylightui")
        dui.settings["Quests.tracker"] = false
        expect(D:Tracker()).toBeNil()
        win:Show(true)
        expect(D:Tracker()).toBe("carbonite")
    end)

    it("não há escolha sem o módulo de missões de um dos dois", function()
        expect(load({ dui = fakeDui(), win = false }):TrackerAvailable()).toBe(false)
        expect(load({ dui = fakeDui({ modules = { InfoPanel = true } }) }):TrackerAvailable()).toBe(false)
    end)

    it("Monitor: desliga o do DaylightUI na opção dele e mostra o Monitor (CA-04)", function()
        local dui, win = fakeDui(), watchWin(true)
        local D, profile = load({ dui = dui, win = win })
        expect(D:SetTracker("carbonite")).toBe(true)
        expect(dui.settings["Quests.tracker"]).toBe(false)
        expect(isHidden(win)).toBe(false)
        expect(profile.Track.QuestTracker).toBeNil()
        -- Override não vale para esta chave: o DaylightUI a lê ao carregar.
        expect(#dui.overrides).toBe(0)
    end)

    it("DaylightUI: esconde o Monitor e guarda a escolha (CA-05)", function()
        local dui, win = fakeDui({}), watchWin()
        dui.settings["Quests.tracker"] = false
        local D, profile = load({ dui = dui, win = win })
        expect(D:SetTracker("daylightui")).toBe(true)
        expect(dui.settings["Quests.tracker"]).toBe(true)
        expect(isHidden(win)).toBe(true)
        expect(profile.Track.QuestTracker).toBe("daylightui")
    end)

    it("não grava de novo o que o DaylightUI já tem", function()
        local dui = fakeDui()
        local D = load({ dui = dui })
        D:SetTracker("daylightui")
        expect(#dui.saved).toBe(0)
    end)

    it("recusado pelo DaylightUI: avisa e não muda nada no Carbonite", function()
        local dui, win = fakeDui({ refuse = "disabled" }), watchWin()
        local D, profile, env = load({ dui = dui, win = win })
        expect(D:SetTracker("carbonite")).toBe(false)
        expect(#env.messages).toBe(1)
        expect(win.Frm.shows).toBe(0)
        expect(profile.Track.QuestTracker).toBeNil()
    end)

    it("valor desconhecido é ignorado", function()
        local dui = fakeDui()
        local D = load({ dui = dui })
        expect(D:SetTracker("questie")).toBe(false)
        expect(#dui.saved).toBe(0)
    end)

    it("em combate, a janela espera o fim (CA-09)", function()
        local dui, win = fakeDui(), watchWin()
        local D, _, env = load({ dui = dui, win = win })
        env.fighting = true
        expect(D:SetTracker("daylightui")).toBe(true)
        expect(isHidden(win)).toBe(false)
        env.fighting = false
        -- O fim do combate, como o CombatLockdown o recebe.
        env.scripts.OnEvent(env.lastFrame, "PLAYER_REGEN_ENABLED")
        expect(isHidden(win)).toBe(true)
    end)

    it("o Monitor volta se o rastreador escolhido não existe mais", function()
        for _, dui in ipairs({ false, fakeDui({ modules = {} }), fakeDui({ settings = { ["Quests.tracker"] = false } }) }) do
            local win = watchWin(true)
            local D, profile = load({ dui = dui or nil, win = win,
                profile = { MiniMap = {}, Track = { QuestTracker = "daylightui" }, Version = {} } })
            expect(D:RestoreWatch()).toBe(true)
            expect(isHidden(win)).toBe(false)
            expect(profile.Track.QuestTracker).toBeNil()
        end
    end)

    it("não mostra um Monitor escondido por outro motivo, nem com o do DaylightUI ativo", function()
        local win = watchWin(true)
        expect(load({ win = win }):RestoreWatch()).toBe(false)
        local D = load({ dui = fakeDui(), win = win,
            profile = { MiniMap = {}, Track = { QuestTracker = "daylightui" }, Version = {} } })
        expect(D:RestoreWatch()).toBe(false)
        expect(isHidden(win)).toBe(true)
    end)

    it("pergunta uma vez, e só com os dois na tela", function()
        local dui, win = fakeDui(), watchWin()
        local D = load({ dui = dui, win = win })
        expect(D:ShouldAsk()).toBe(true)
        dui.frames.questtracker = nil       -- cedeu a outro addon
        expect(D:ShouldAsk()).toBe(false)
        dui.frames.questtracker = {}
        win:Show(false)
        expect(D:ShouldAsk()).toBe(false)
        win:Show(true)
        D:MarkAsked()
        expect(D:ShouldAsk()).toBe(false)
    end)

    it("espera o guia inicial do DaylightUI fechar", function()
        local dui = fakeDui({ setup = true })
        local D = load({ dui = dui })
        local ran = 0
        expect(D:AfterSetup(function() ran = ran + 1 end)).toBe(true)
        expect(ran).toBe(0)
        dui.handlers.SetupClosed()
        dui.handlers.SetupClosed()
        expect(ran).toBe(1)
        dui.setup = false
        expect(D:AfterSetup(function() end)).toBe(false)
    end)
end)

describe("assistente: página do rastreador (#394)", function()
    local function assistant(over)
        over = over or {}
        local win = over.win == nil and watchWin() or over.win
        local _, profile, env = load({ dui = over.dui, win = win, profile = over.profile or
            { MiniMap = {}, Track = {}, Map = {}, Skin = {}, Version = over.version or { Assistant = 1 } } })
        env.Nx.Opts = { NXCmdReload = function() end }
        loader.run(env, "Carbonite/Modules/Assistant/Assistant.lua")
        local A = env.Carbonite.Modules.Assistant
        A.CurrentVersion = function() return nil end
        A.Build = function(self) self.frame = wow.frame("CarboniteAssistant") end
        A.Render = function() end
        return A, env, profile, win
    end

    it("só existe com o DaylightUI, depois de quem dá quests, e não se repete", function()
        local A = assistant()
        A:Open(1)
        expect(A:PageIndex("tracker")).toBeNil()
        A = assistant({ dui = fakeDui() })
        local before = #A.PAGES
        A:Open(1); A:Finish(false); A:Open(1)
        expect(#A.PAGES).toBe(before + 1)
        expect(A.PAGES[A:PageIndex("tracker") - 1].id).toBe("givers")
        expect(A.PAGES[#A.PAGES].id).toBe("integrations")
    end)

    it("abre uma vez direto na página, mesmo depois do Não exibir novamente", function()
        local A, _, profile = assistant({ dui = fakeDui(), version = { Assistant = 1, AssistantNever = true } })
        expect(A:AutoShow()).toBe(false)
        A:QuestWatchReady()
        expect(A.PAGES[A.page].id).toBe("tracker")
        A:Finish(false)                                    -- fechou sem escolher
        expect(profile.Version.DaylightTracker).toBe(true)
        A:QuestWatchReady()
        expect(A.active).toBe(false)
    end)

    it("as missões iniciam com o assistente já aberto: a página entra sem trocar a atual", function()
        local A, env = assistant({ dui = fakeDui(), win = false, version = {} })
        expect(A:AutoShow()).toBe(true)
        expect(A:PageIndex("tracker")).toBeNil()
        A:GoTo(#A.PAGES)
        env.Nx.Quest = { Enabled = true, Watch = { Win = watchWin() } }
        A:QuestWatchReady()
        expect(A:PageIndex("tracker") ~= nil).toBe(true)
        expect(A.PAGES[A.page].id).toBe("integrations")
    end)

    it("as missões iniciam antes do assistente: ele abre do começo, já com a página", function()
        local A = assistant({ dui = fakeDui(), version = {} })
        A:QuestWatchReady()
        expect(A.active).toBeNil()
        expect(A:AutoShow()).toBe(true)
        expect(A.page).toBe(1)
        expect(A:PageIndex("tracker") ~= nil).toBe(true)
        A:Finish(false)
        A:QuestWatchReady()
        expect(A.active).toBe(false)
    end)

    it("com o guia do DaylightUI aberto, abre depois dele", function()
        local dui = fakeDui({ setup = true })
        local A = assistant({ dui = dui })
        A:QuestWatchReady()
        expect(A.active).toBeNil()
        dui.setup = false
        dui.handlers.SetupClosed()
        expect(A.PAGES[A.page].id).toBe("tracker")
    end)

    it("as Novidades abertas dão lugar à pergunta e voltam depois", function()
        local A, env = assistant({ dui = fakeDui() })
        local open = true
        env.Nx.Whatsnew = { Win = { IsShown = function() return open end }, ToggleShow = function() open = not open end }
        A:QuestWatchReady()
        expect(A.active).toBe(true)
        expect(open).toBe(false)
        A:Finish(false)
        expect(open).toBe(true)
    end)

    it("traz o Monitor de volta quando o DaylightUI foi removido", function()
        local A, _, _, win = assistant({ win = watchWin(true), profile = { MiniMap = {}, Map = {}, Skin = {},
            Track = { QuestTracker = "daylightui" }, Version = { Assistant = 1 } } })
        A:QuestWatchReady()
        expect(isHidden(win)).toBe(false)
        expect(A.active).toBeNil()
    end)

    it("quem avisa é o fim do início das missões, com a janela já criada", function()
        local src = loader.read("Carbonite.Quests/Init.lua"):gsub("\r\n", "\n")
        local s = src:find("function CarboniteQuest:OnInitialize()", 1, true)
        local e = src:find("\nend\n", s, true)
        local init = src:find("Nx.Quest:Init()", s, true)
        local ready = src:find("Assistant:QuestWatchReady()", s, true)
        expect(init ~= nil and ready ~= nil and init < ready and ready < e).toBe(true)
    end)

    it("a escolha só vai ao DaylightUI ao concluir", function()
        local dui = fakeDui()
        local A, _, _, win = assistant({ dui = dui })
        A:QuestWatchReady()
        expect(A:Get("tracker")).toBeNil()
        A:Choose("tracker", "daylightui")
        A:Choose("tracker", "carbonite")
        expect(A:Get("tracker")).toBe("carbonite")
        expect(#dui.saved).toBe(0)
        A:Done(false)
        expect(#dui.saved).toBe(1)
        expect(dui.settings["Quests.tracker"]).toBe(false)
        expect(isHidden(win)).toBe(false)
        expect(A:Get("tracker")).toBe("carbonite")
    end)

    it("lista o DaylightUI nas integrações", function()
        local A = assistant()
        local found
        for _, item in ipairs(A:Integrations()) do if item.addon == "DaylightUI" then found = item end end
        expect(found ~= nil and found.active == false).toBe(true)
    end)
end)

describe("Monitor escondido continua escondido (#394)", function()
    -- Roda a função real do arquivo com a janela de verdade.
    local function runner(path, header)
        local src = loader.read(path):gsub("\r\n", "\n")
        local s = src:find(header, 1, true)
        local e = src:find("\nend\n", s, true)
        return assert(loadstring(src:sub(s, e + 4)))
    end

    it("mudança no grupo, com Esconder em raide ligado, respeita o que foi salvo", function()
        local raid = false
        local Nx = { Quest = { Watch = {} }, qdb = { profile = { QuestWatch = { HideRaid = true } } } }
        local chunk = runner("Carbonite.Quests/WatchWindow.lua", "function Nx.Quest.Watch:ShowUpdate()")
        setfenv(chunk, { Nx = Nx, IsInRaid = function() return raid end })
        chunk()
        local watch = Nx.Quest.Watch
        watch.Win = watchWin(true)
        watch:ShowUpdate()
        expect(isHidden(watch.Win)).toBe(true)
        watch.Win = watchWin()
        raid = true
        watch:ShowUpdate()
        expect(watch.Win.Frm.shown).toBe(false)
        expect(watch.Win.RaidHid).toBe(true)
        raid = false
        watch:ShowUpdate()
        expect(watch.Win.Frm.shown).toBe(true)
    end)

    it("mexer na opção Esconder em raide também respeita", function()
        local Nx = { Opts = {}, Quest = { Watch = { Win = watchWin(true) } } }
        local chunk = runner("Carbonite/Modules/Options/OptionsEngine.lua", "function Nx.Opts:NXCmdQWHideRaid()")
        setfenv(chunk, { Nx = Nx })
        chunk()
        Nx.Opts:NXCmdQWHideRaid()
        expect(isHidden(Nx.Quest.Watch.Win)).toBe(true)
        Nx.Quest.Watch.Win = watchWin()
        Nx.Quest.Watch.Win.Frm:Hide()
        Nx.Opts:NXCmdQWHideRaid()
        expect(Nx.Quest.Watch.Win.Frm.shown).toBe(true)
    end)
end)
