-- Quest log, Current tab in the game's layout (#300): a "watch all" check
-- box over the column of checks, a trash button per quest that abandons it,
-- and the confirmation in the theme's own dialog.

local W = wow

local window = loader.read("Carbonite.Quests/QuestWindow.lua")
local abandon = loader.read("Carbonite.Quests/CheckMapAndCom.lua")

-- AllWatched / SetAllWatched in a fake quest log.
local function loadWatchAll(quests)
    local s = window:find("local function CreateTrash", 1, true)
    local e = window:find("--- Lay the widgets of the game's layout", 1, true)
    local chunk = assert(loadstring(window:sub(s, e - 1)))
    local calls = { add = {}, remove = {}, updates = 0 }
    local status = {}
    for _, q in ipairs(quests) do status[q.QId] = q.watched and "W" or "c" end
    local Nx = { Quest = { CurQ = quests, List = {} } }
    function Nx.Quest:GetQuest(id) return status[id] end
    Nx.Quest.Watch = {
        Add = function(_, i) calls.add[#calls.add + 1] = i; status[quests[i].QId] = "W" end,
        RemoveWatch = function(_, qId, qi) calls.remove[#calls.remove + 1] = { qId, qi }; status[qId] = "c" end,
        Update = function() end,
    }
    local list = setmetatable({}, { __index = Nx.Quest.List })
    function list:Update() calls.updates = calls.updates + 1 end
    setfenv(chunk, setmetatable({ Nx = Nx, QList = {}, L = {} }, { __index = _G }))
    chunk()
    return list, calls
end

describe("diário de missões: acompanhar todas (#300)", function()
    it("marcada só quando todas as missões estão acompanhadas", function()
        local list = loadWatchAll({ { QId = 1, QI = 1, watched = true }, { QId = 2, QI = 2, watched = false } })
        expect(list:AllWatched()).toBe(false)
        local all = loadWatchAll({ { QId = 1, QI = 1, watched = true }, { QId = 2, QI = 2, watched = true } })
        expect(all:AllWatched()).toBe(true)
        expect(loadWatchAll({}):AllWatched()).toBe(false)
    end)

    it("acompanha só as que faltam", function()
        local list, calls = loadWatchAll({ { QId = 1, QI = 1, watched = true }, { QId = 2, QI = 2, watched = false } })
        list:SetAllWatched(true)
        expect(#calls.add).toBe(1)
        expect(calls.add[1]).toBe(2)
        expect(#calls.remove).toBe(0)
        expect(calls.updates).toBe(1)
        expect(list:AllWatched()).toBe(true)
    end)

    it("tira todas do acompanhamento", function()
        local list, calls = loadWatchAll({ { QId = 1, QI = 4, watched = true }, { QId = 2, QI = 5, watched = true } })
        list:SetAllWatched(false)
        expect(#calls.remove).toBe(2)
        expect(calls.remove[1][2]).toBe(4)
        expect(list:AllWatched()).toBe(false)
    end)

    it("a caixa geral fica no cabeçalho da lista, sobre a coluna das caixas", function()
        expect(window:find("local hdrH = game and QList.GAME_HDR_H or 6", 1, true) ~= nil).toBe(true)
        expect(window:find('all:SetPoint ("CENTER", list.Frm, "TOPRIGHT", -(sliderW + QList.GAME_CHECK_W / 2 + 2), -hdrH / 2)', 1, true) ~= nil).toBe(true)
    end)
end)

describe("diário de missões: lixeira (#300)", function()
    it("cada linha de missão ganha uma lixeira à esquerda da caixa", function()
        expect(window:find("local t = trashes[used] or CreateTrash (self, list.Frm)", 1, true) ~= nil).toBe(true)
        expect(window:find("-(sliderW + QList.GAME_CHECK_W + QList.GAME_TRASH_W / 2 + 2)", 1, true) ~= nil).toBe(true)
        expect(window:find("rightW = QList.GAME_CHECK_W + QList.GAME_TRASH_W", 1, true) ~= nil).toBe(true)
    end)

    it("a lixeira abandona pela confirmação do Carbonite", function()
        expect(window:find("Nx.Quest:Abandon (self.NxQi, self.NxQId)", 1, true) ~= nil).toBe(true)
        expect(abandon:find("Dialogs:Confirm ({", 1, true) ~= nil).toBe(true)
        expect(abandon:find('title = L["Abandon Quest"], text = msg,', 1, true) ~= nil).toBe(true)
    end)

    it("o caminho do ícone mantém as barras (\\A em Lua vira só A)", function()
        local chunk = assert(loadstring(window:match("QList%.TRASH_TEX = [^\r\n]+")))
        local env = { QList = {} }
        setfenv(chunk, env)
        chunk()
        expect(env.QList.TRASH_TEX).toBe("Interface\\AddOns\\Carbonite\\Gfx\\Skin\\ButTrash")
    end)

    it("o ícone da lixeira existe", function()
        local f = io.open("Carbonite/Gfx/Skin/ButTrash.tga", "rb")
        expect(f ~= nil).toBe(true)
        if f then f:close() end
    end)
end)

-- The theme's confirmation dialog.
local function loadDialogs()
    local function frame(name)
        local f = W.frame(name)
        -- The mock answers any missing key with a method; the dialog's own
        -- fields (NxDone, NxGameFrame, ...) must read nil until set.
        local mt = getmetatable(f)
        local base = mt.__index
        mt.__index = function(t, k)
            if type(k) == "string" and k:sub(1, 2) == "Nx" then return nil end
            return base(t, k)
        end
        rawset(f, "CreateFontString", function() return frame() end)
        rawset(f, "CreateTexture", function() return frame() end)
        rawset(f, "SetText", function(self, t) rawset(self, "text", t) end)
        rawset(f, "GetFrameLevel", function() return 1 end)
        return f
    end
    local painted = {}
    local env = W.env({
        CreateFrame = function(_, name) return frame(name) end,
        UIParent = frame("UIParent"),
        UISpecialFrames = {},
        YES = "Yes", NO = "No",
    })
    env.Carbonite.UI = {
        Skin = {
            Apply = function() painted.apply = true end,
            Paint = function() end,
            PaintText = function() end,
        },
    }
    env.Nx = {}
    loader.run(env, "Carbonite/Modules/UI/Dialogs.lua", "Carbonite")
    return env.Carbonite.UI.Dialogs, env, painted
end

describe("confirmação no padrão do tema (#300)", function()
    it("mostra título, texto e botões e chama a ação ao confirmar", function()
        local Dialogs, env, painted = loadDialogs()
        local done, cancelled = 0, 0
        local f = Dialogs:Confirm({
            title = "Abandonar missão", text = "Abandonar \"X\"?",
            accept = "Abandonar", cancel = "Cancelar",
            onAccept = function() done = done + 1 end,
            onCancel = function() cancelled = cancelled + 1 end,
        })
        expect(f.NxTitle.text).toBe("Abandonar missão")
        expect(f.NxAccept.text).toBe("Abandonar")
        expect(f.NxCancel.text).toBe("Cancelar")
        expect(painted.apply).toBe(true)
        expect(env.UISpecialFrames[1]).toBe("NxConfirmDialog")
        f.NxAccept.scripts.OnClick()
        expect(done).toBe(1)
        expect(cancelled).toBe(0)
        f.NxAccept.scripts.OnClick()
        expect(done).toBe(1)                  -- answered once
    end)

    it("cancelar não chama a ação", function()
        local Dialogs = loadDialogs()
        local done, cancelled = 0, 0
        local f = Dialogs:Confirm({
            onAccept = function() done = done + 1 end,
            onCancel = function() cancelled = cancelled + 1 end,
        })
        f.NxCancel.scripts.OnClick()
        expect(done).toBe(0)
        expect(cancelled).toBe(1)
    end)

    it("Esc ou fechar conta como cancelar", function()
        local Dialogs = loadDialogs()
        local cancelled = 0
        local f = Dialogs:Confirm({ onCancel = function() cancelled = cancelled + 1 end })
        f.scripts.OnHide()
        expect(cancelled).toBe(1)
    end)
end)
