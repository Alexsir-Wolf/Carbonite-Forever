-- Diário de missões (#389): a tecla L abre e fecha a janela pelo que está na
-- tela. Antes, uma trava própria ficava errada quando a janela fechava pelo X
-- ou abria por um menu, e o L precisava de dois toques.

local function load()
    local env = wow.lenientEnv({
        IsAltKeyDown = function() return false end,
        GameMenuFrame = { IsShown = function() return false end },
    }, { "LightHeaded", "LightHeadedFrame" })
    env.Nx = wow.namespace({ Quest = wow.namespace(), List = {}, Window = {}, Button = {} })
    loader.run(env, "Carbonite.Quests/QuestWindow.lua")
    env.Nx.qdb = { profile = { Quest = { UseAltLKey = false } } }

    local Q = env.Nx.Quest
    Q.InShowUIPanel = false
    Q.IgnoreAlt = false
    Q.ExpandQuests = function() end
    Q.RestoreExpandQuests = function() end

    -- Janela falsa do diário: Show(false) é o que o X faz.
    local win = { shown = false }
    function win:Show(show) self.shown = show ~= false end
    function win:IsShown() return self.shown, self.shown end
    function win:Raise() end
    win.Frm = { Raise = function() end }
    Q.List = {
        Win = win,
        List = { ItemGetNum = function() return 0 end, Empty = function() end },
        Refresh = function() end,
        Update = function() end,
    }
    return Q, win
end

describe("diário: tecla L com um toque (#389)", function()
    it("L abre e o L seguinte fecha", function()
        local Q, win = load()
        Q:ToggleQuestWindow()
        expect(win.shown).toBe(true)
        Q:ToggleQuestWindow()
        expect(win.shown).toBe(false)
    end)

    it("fechada pelo X, o próximo L abre de primeira", function()
        local Q, win = load()
        Q:ToggleQuestWindow()
        win:Show(false)
        Q:ToggleQuestWindow()
        expect(win.shown).toBe(true)
    end)

    it("aberta por outro caminho, o L fecha de primeira", function()
        local Q, win = load()
        win:Show(true)
        Q:ToggleQuestWindow()
        expect(win.shown).toBe(false)
    end)

    it("Mostrar missão abre a janela fechada e mantém aberta a que já está", function()
        local Q, win = load()
        Q:ShowQuestWindow()
        expect(win.shown).toBe(true)
        Q:ShowQuestWindow()
        expect(win.shown).toBe(true)
    end)

    it("sem a janela criada, não quebra e conta como fechada", function()
        local Q = load()
        Q.List = {}
        expect(Q:IsQuestWindowShown()).toBe(false)
    end)
end)
