-- Faixa de ferramentas na base da janela (#362): o minimapa leva as
-- ferramentas do mapa para baixo do mapa, num fundo na cor da faixa do título
-- do tema. O conteúdo termina acima da faixa.

-- Frame, textura ou font string falsa: guarda o que recebeu e aceita qualquer método.
local function fake(width, height)
    local r = { points = {}, level = 5, width = width, height = height }
    return setmetatable(r, { __index = function(_, k)
        return function(self, ...)
            local a = { ... }
            if k == "SetPoint" then table.insert(self.points, a)
            elseif k == "ClearAllPoints" then self.points = {}
            elseif k == "SetBackdrop" then self.backdrop = a[1]
            elseif k == "SetShown" then self.shown = a[1]
            elseif k == "Show" then self.shown = true
            elseif k == "Hide" then self.shown = false
            elseif k == "SetHeight" then self.height = a[1]
            elseif k == "SetWidth" then self.width = a[1]
            elseif k == "GetHeight" then return self.height
            elseif k == "GetWidth" then return self.width
            elseif k == "SetAlpha" then self.alpha = a[1]
            elseif k == "GetAlpha" then return self.alpha or 1
            elseif k == "SetColorTexture" then self.color = a
            elseif k == "SetParent" then self.parent = a[1]
            elseif k == "SetFrameLevel" then self.level = a[1]
            elseif k == "GetFrameLevel" then return self.level
            elseif k == "IsProtected" then return false
            elseif k == "GetFont" then return "font", 12
            elseif k == "CreateTexture" then
                local t = fake()
                t.layer = a[2]        -- (name, layer, inherits, sublevel)
                return t
            elseif k == "CreateFontString" then return fake()
            end
        end
    end })
end

local function button()
    local b = { Frm = fake() }
    function b:SetSize(w, h) self.size = { w, h } end
    function b:SetPos(side, x, y) self.pos = { side, x, y } end
    return b
end

local function load(theme)
    local env = wow.lenientEnv({
        CreateFrame = function() return fake() end,
        GameFontNormal = {},
        NineSliceUtil = { ApplyLayoutByName = function(frame, name) frame.layout = name end },
        NineSliceLayouts = { ButtonFrameTemplateNoPortrait = {} },
    })
    env.Carbonite.UI = {}
    env.Nx = wow.namespace({ db = { profile = { Skin = {}, Map = {} } } })
    loader.run(env, "Carbonite/UI/Skin.lua")
    local Skin = env.Carbonite.UI.Skin
    Skin:Set(theme or "Blizzard", true)
    env.Carbonite.UI.Font = {
        SetRole = function(_, fs, role) fs.role = role end,
        GetRole = function() return "NxFontTitle" end,
    }
    env.Nx.Skin = { GetBackdrop = function() return Skin:GetBackdrop() end,
                    GetBorderCol = function() return Skin:GetBorderColor() end }
    env.InCombatLockdown = function() return false end
    loader.run(env, "Carbonite/Modules/UI/UIEngine.lua")
    return env.Nx, Skin
end

-- Janela do mapa com o conteúdo (o mapa) preso nela, de 533 x 383. Campos que
-- o namespace falso criaria sozinhos ficam em false.
local function window(Nx)
    local content = fake(1, 1)
    content.NxInst = false
    content.NxSetSize = false
    local win = setmetatable({
        Frm = fake(533, 383), TitleFStr = { fake() }, TitleLineH = 10, TitleLines = 1,
        BorderW = 7, BorderH = 7, Border = true, Sizeable = true, NoButs = false,
        ButClose = button(), ButMaxer = false, ButMiner = false, ButW = 0,
        TitleBar = false, HeaderRule = false, HeaderCounter = false,
        GameFrame = false, GameFrameOn = false, GameFrameSpec = false, GameFrameFailed = false,
        WantGameFrame = false, TitleFrm = false, ToolBar = false,
        PlainBorderW = false, PlainBorderH = false, NoEdgeInGameStyle = false,
        TitleXOff = 0, TitleYOff = 0, BackgndFadeTarget = 0,
        ChildFrms = { { Frm = content, PosX1 = 0, PosX2 = 1, PosY1 = 0, PosY2 = 1 } },
    }, { __index = Nx.Window })
    win.TitleH = win.TitleLines * win.TitleLineH + 2
    win.TopH = win.TitleH + win.BorderH
    Nx.Window.Wins = { [win] = true }
    return win, content
end

-- Altura do conteúdo sem faixa nenhuma na base.
local function fullHeight(win)
    return 383 - win.TitleH - win.BorderH * 2
end

describe("faixa de ferramentas na base da janela (#362)", function()
    it("no quadro compacto: a faixa fica na base, dentro do metal, e o conteúdo termina acima dela", function()
        local Nx, Skin = load()
        local win, content = window(Nx)
        win:UseGameFrame({ compact = true })
        local _, compact = Skin:GetGameFrame("compact")
        win:SetToolBarBottom(true)
        win:ShowToolBar(true)

        local tb = win.ToolBar
        expect(tb.points[1][1]).toBe("BOTTOMLEFT")
        expect(tb.points[1][4]).toBe(win.BorderW)
        expect(tb.points[1][5]).toBe(win.BorderH)
        expect(tb.points[2][1]).toBe("BOTTOMRIGHT")
        expect(tb.height).toBe(compact.toolBarH)

        -- O título não ganha a altura da faixa; o conteúdo perde.
        expect(win.TopH).toBe(compact.band + compact.gap)
        expect(win:GetFootH()).toBe(compact.toolBarH + compact.gap)
        expect(content.height).toBe(fullHeight(win) - compact.toolBarH - compact.gap)
    end)

    it("o fundo da faixa tem a cor da faixa do título e vai da borda até o conteúdo", function()
        local Nx, Skin = load()
        local win = window(Nx)
        win:UseGameFrame({ compact = true })
        local _, compact = Skin:GetGameFrame("compact")
        win:SetToolBarBottom(true)
        win:ShowToolBar(true)

        local foot = win.FootBar
        expect(foot.shown).toBe(true)
        expect(foot.layer).toBe("BACKGROUND")
        local r, g, b, a = Skin:GetToken("titleBar")
        expect(foot.color[1] == r and foot.color[2] == g and foot.color[3] == b and foot.color[4] == a).toBe(true)
        local bottom = compact.backdrop.insets.bottom
        expect(foot.points[1][1]).toBe("BOTTOMLEFT")
        expect(foot.points[1][5]).toBe(bottom)
        expect(foot.height).toBe(win.BorderH - bottom + win:GetFootH())
    end)

    it("o fundo esmaece com a borda, como a faixa do título", function()
        local Nx = load()
        local win = window(Nx)
        win:UseGameFrame({ compact = true })
        win:SetToolBarBottom(true)
        win:ShowToolBar(true)
        win.Frm.SetBackdropBorderColor = function() end
        win:SetBordersFade(.3)
        expect(win.FootBar.alpha).toBe(.3)
        expect(win.TitleBar.alpha).toBe(.3)
    end)

    it("esconder a faixa devolve a altura ao conteúdo e some com o fundo", function()
        local Nx = load()
        local win, content = window(Nx)
        win:UseGameFrame({ compact = true })
        win:SetToolBarBottom(true)
        win:ShowToolBar(true)
        win:ShowToolBar(false)
        expect(win:GetFootH()).toBe(0)
        expect(win.FootBar.shown).toBe(false)
        expect(content.height).toBe(fullHeight(win))
    end)

    it("de volta ao topo, a faixa vai para baixo da faixa do título e o fundo some", function()
        local Nx, Skin = load()
        local win, content = window(Nx)
        win:UseGameFrame()
        local _, full = Skin:GetGameFrame()
        win:SetToolBarBottom(true)
        win:ShowToolBar(true)
        win:SetToolBarBottom(false)
        expect(win.ToolBar.points[1][1]).toBe("TOPLEFT")
        expect(win.TopH).toBe(full.band + full.gap + full.toolBarH)
        expect(win:GetFootH()).toBe(0)
        expect(win.FootBar.shown).toBe(false)
        expect(content.height).toBe(fullHeight(win))
    end)

    it("num tema sem quadro do jogo, a faixa tem 26 de altura e também tira a altura do conteúdo", function()
        local Nx = load("Modern Dark")
        local win, content = window(Nx)
        win:SetToolBarBottom(true)
        win:ShowToolBar(true)
        expect(win.GameFrameOn).toBe(false)
        expect(Nx.Window.ToolBarBottomH).toBe(26)
        expect(win.ToolBar.height).toBe(26)
        expect(win:GetFootH()).toBe(26)
        expect(win.TopH).toBe(win.TitleH + win.BorderH)
        expect(content.height).toBe(fullHeight(win) - 26)
        expect(win.FootBar.shown).toBe(true)
    end)

    it("SetSize conta a faixa da base fora do conteúdo", function()
        local Nx = load("Modern Dark")
        local win = window(Nx)
        win:SetToolBarBottom(true)
        win:ShowToolBar(true)
        win:SetSize(400, 300)
        expect(win.Frm.height).toBe(300 + win.TitleH + win.BorderH * 2 + 26)
    end)

    it("a linha sob a faixa do título fecha só a faixa do topo", function()
        local Nx = load()
        local win = window(Nx)
        win.HeaderRule = fake()
        win:UseGameFrame()
        win:ShowToolBar(true)
        expect(win.HeaderRule.shown).toBe(true)
        win:SetToolBarBottom(true)
        expect(win.HeaderRule.shown).toBe(false)
    end)
end)
