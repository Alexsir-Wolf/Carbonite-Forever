-- Faixa de ferramentas na base da janela (#362): o minimapa leva as
-- ferramentas do mapa para baixo do mapa, num fundo na cor da faixa do título
-- do tema. O conteúdo termina acima da faixa. No quadro do jogo, a base vira
-- uma faixa igual à do título, com as peças do topo viradas para baixo (RN-10).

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

-- `pieces`: as peças do layout do jogo; sem elas, o layout vem vazio.
local function load(theme, pieces)
    local env = wow.lenientEnv({
        CreateFrame = function() return fake() end,
        GameFontNormal = {},
        NineSliceUtil = {
            ApplyLayoutByName = function(frame, name) frame.layout = name end,
            ApplyLayout = function(frame, layout) frame.nineSlice = layout end,
        },
        NineSliceLayouts = { ButtonFrameTemplateNoPortrait = pieces or {} },
        -- Os atlas do jogo: as bordas de cima e de baixo ladrilham na horizontal.
        C_Texture = { GetAtlasInfo = function(name)
            return ({ TL = {}, TR = {}, BL = {}, BR = {}, LE = { tilesVertically = true },
                      RE = { tilesVertically = true }, TE = { tilesHorizontally = true },
                      BE = { tilesHorizontally = true } })[name]
        end },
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

-- As peças do ButtonFrameTemplateNoPortrait do jogo, com nomes curtos no lugar dos atlas.
local function gamePieces()
    return {
        disableSharpening = true,
        TopLeftCorner = { layer = "OVERLAY", atlas = "TL", x = -8, y = 16 },
        TopRightCorner = { layer = "OVERLAY", atlas = "TR", x = 4, y = 16 },
        BottomLeftCorner = { layer = "OVERLAY", atlas = "BL", x = -8, y = -3 },
        BottomRightCorner = { layer = "OVERLAY", atlas = "BR", x = 4, y = -3 },
        TopEdge = { layer = "OVERLAY", atlas = "TE" },
        BottomEdge = { layer = "OVERLAY", atlas = "BE" },
        LeftEdge = { layer = "OVERLAY", atlas = "LE" },
        RightEdge = { layer = "OVERLAY", atlas = "RE" },
    }
end

describe("faixa de ferramentas na base da janela (#362)", function()
    it("no quadro compacto: a faixa tem a altura da faixa do título, de metal a metal, e o conteúdo termina acima dela", function()
        local Nx, Skin = load()
        local win, content = window(Nx)
        win:UseGameFrame({ compact = true })
        local _, compact = Skin:GetGameFrame("compact")
        win:SetToolBarBottom(true)
        win:ShowToolBar(true)

        local tb = win.ToolBar
        expect(tb.points[1][1]).toBe("BOTTOMLEFT")
        expect(tb.points[1][4]).toBe(win.BorderW)
        expect(tb.points[1][5]).toBe(0)
        expect(tb.points[2][1]).toBe("BOTTOMRIGHT")
        expect(tb.points[2][4]).toBe(-win.BorderW)
        expect(tb.height).toBe(compact.band)

        -- O título não ganha a altura da faixa; o conteúdo termina um gap acima
        -- dela, como começa um gap abaixo da faixa do título.
        expect(win.TopH).toBe(compact.band + compact.gap)
        expect(win.BorderH + win:GetFootH()).toBe(compact.band + compact.gap)
        expect(content.height).toBe(fullHeight(win) - win:GetFootH())
        expect(content.height).toBe(383 - 2 * (compact.band + compact.gap))
    end)

    it("no tema Blizzard, a base vira uma faixa igual à do título: as peças do topo viradas para baixo (RN-10)", function()
        local base = gamePieces()
        local Nx = load("Blizzard", base)
        local win = window(Nx)
        win:UseGameFrame({ compact = true })
        win:SetToolBarBottom(true)
        win:ShowToolBar(true)

        local band = win.GameFrame.nineSlice
        expect(win.FootBandOn).toBe(true)
        -- O topo fica como está.
        expect(band.TopLeftCorner).toBe(base.TopLeftCorner)
        expect(band.TopRightCorner).toBe(base.TopRightCorner)
        expect(band.TopEdge).toBe(base.TopEdge)
        expect(band.LeftEdge).toBe(base.LeftEdge)
        expect(band.disableSharpening).toBe(true)
        -- A base: cada canto e a borda vêm da peça de cima do mesmo lado,
        -- virados só na vertical, com os mesmos deslocamentos para baixo. Do
        -- canto de cima à esquerda espelhado, a lateral direita quebrou no teste.
        expect(band.BottomLeftCorner.atlas).toBe("TL")
        expect(band.BottomLeftCorner.x).toBe(-8)
        expect(band.BottomLeftCorner.y).toBe(-16)
        expect(band.BottomLeftCorner.flipV).toBe(true)
        expect(band.BottomLeftCorner.layer).toBe("OVERLAY")
        expect(band.BottomRightCorner.atlas).toBe("TR")
        expect(band.BottomRightCorner.x).toBe(4)
        expect(band.BottomRightCorner.y).toBe(-16)
        expect(band.BottomRightCorner.flipV).toBe(true)
        expect(band.BottomEdge.atlas).toBe("TE")
        expect(band.BottomEdge.flipV).toBe(true)
        expect(band.BottomEdge.layer).toBe("OVERLAY")
        -- O espelho do jogo viraria o canto direito também para o lado.
        expect(band.BottomRightCorner.mirrorLayout).toBeNil()
        expect(band.mirrorLayout).toBeNil()
        expect(type(band.setupPieceVisualsFunction)).toBe("function")
        -- O layout do jogo não muda.
        expect(base.BottomLeftCorner.atlas).toBe("BL")
        expect(base.BottomEdge.atlas).toBe("BE")
    end)

    it("as peças da faixa são pintadas como no jogo: viradas antes do atlas, com o ladrilho do atlas (RN-10)", function()
        local Nx = load("Blizzard", gamePieces())
        local win = window(Nx)
        win:UseGameFrame({ compact = true })
        win:SetToolBarBottom(true)
        win:ShowToolBar(true)
        local band = win.GameFrame.nineSlice
        local paint = band.setupPieceVisualsFunction

        -- Peça falsa que guarda as chamadas, em ordem.
        local function piece()
            local calls, p = {}, {}
            for _, k in ipairs({ "SetTexCoord", "SetHorizTile", "SetVertTile", "SetAtlas" }) do
                p[k] = function(_, ...) calls[#calls + 1] = { k, ... } end
            end
            return p, calls
        end

        -- A borda de baixo: de cabeça para baixo antes do atlas, ladrilhada na horizontal.
        local p, calls = piece()
        paint(win.GameFrame, p, {}, band.BottomEdge)
        expect(calls[1][1]).toBe("SetTexCoord")
        expect(calls[1][2]).toBe(0)
        expect(calls[1][3]).toBe(1)
        expect(calls[1][4]).toBe(1)
        expect(calls[1][5]).toBe(0)
        expect(calls[2][1]).toBe("SetHorizTile")
        expect(calls[2][2]).toBe(true)
        expect(calls[3][1]).toBe("SetVertTile")
        expect(calls[3][2]).toBe(false)
        expect(calls[4][1]).toBe("SetAtlas")
        expect(calls[4][2]).toBe("TE")
        expect(calls[4][3]).toBe(true)

        -- O canto de baixo à direita: só de cabeça para baixo, não de lado.
        p, calls = piece()
        paint(win.GameFrame, p, {}, band.BottomRightCorner)
        expect(calls[1][2]).toBe(0)
        expect(calls[1][3]).toBe(1)
        expect(calls[1][4]).toBe(1)
        expect(calls[4][2]).toBe("TR")

        -- Uma peça do topo fica de pé; a lateral ladrilha na vertical.
        p, calls = piece()
        paint(win.GameFrame, p, {}, band.TopLeftCorner)
        expect(calls[1][4]).toBe(0)
        expect(calls[1][5]).toBe(1)
        p, calls = piece()
        paint(win.GameFrame, p, {}, band.RightEdge)
        expect(calls[3][2]).toBe(true)

        -- Atlas que o jogo não tem: fica sem atlas, como no NineSlice.lua.
        p, calls = piece()
        paint(win.GameFrame, p, {}, { atlas = "nenhum" })
        expect(#calls).toBe(3)
    end)

    it("a base volta ao metal comum quando a faixa some ou sobe, e a faixa volta depois (RN-10)", function()
        local base = gamePieces()
        local Nx = load("Blizzard", base)
        local win = window(Nx)
        win:UseGameFrame({ compact = true })
        win:SetToolBarBottom(true)
        win:ShowToolBar(true)
        local band = win.GameFrame.nineSlice

        win:ShowToolBar(false)
        expect(win.GameFrame.nineSlice).toBe(base)
        expect(win.FootBandOn).toBe(false)
        win:ShowToolBar(true)
        expect(win.GameFrame.nineSlice).toBe(band)
        win:SetToolBarBottom(false)
        expect(win.GameFrame.nineSlice).toBe(base)
        expect(win.FootBandOn).toBe(false)
    end)

    it("sem as peças do jogo, a faixa mantém a altura sobre o metal comum (RN-10)", function()
        local Nx, Skin = load()
        local win = window(Nx)
        win:UseGameFrame({ compact = true })
        local _, compact = Skin:GetGameFrame("compact")
        win:SetToolBarBottom(true)
        win:ShowToolBar(true)
        expect(win.FootBandOn).toBe(false)
        expect(rawget(win.GameFrame, "nineSlice")).toBeNil()
        expect(win.ToolBar.height).toBe(compact.band)
        expect(win.FootBar.shown).toBe(true)
    end)

    it("na faixa da base do quadro, os ícones têm o tamanho dos botões do título e ficam centrados (RN-10)", function()
        local Nx, Skin = load()
        local win = window(Nx)
        win:UseGameFrame({ compact = true })
        local _, compact = Skin:GetGameFrame("compact")
        win:SetToolBarBottom(true)
        win:ShowToolBar(true)
        local a, b = button(), button()
        win:ArrangeToolBar({ { a, "toggle" }, { b, "toggle" } })
        expect(a.size[1]).toBe(compact.butSize)
        expect(a.size[2]).toBe(compact.butSize)
        expect(b.size[1]).toBe(compact.butSize)
        expect(a.Frm.points[1][1]).toBe("RIGHT")
        expect(a.Frm.points[1][2]).toBe(win.ToolBar)
        expect(a.Frm.points[1][5]).toBe(0)
        -- Na faixa do topo, o tamanho de sempre.
        win:SetToolBarBottom(false)
        win:ArrangeToolBar({ { a, "toggle" } })
        expect(a.size[1]).toBe(Nx.Window.ToolIconSize)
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
        -- A gêmea da faixa do título: a altura da faixa menos o recuo.
        expect(foot.height).toBe(compact.band - bottom)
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
