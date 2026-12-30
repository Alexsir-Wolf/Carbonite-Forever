-- Tema "DaylightUI" (#394): moldura pela API.Skin, cores e fonte da API pública

-- Quadro ou textura falsa: guarda o que recebeu e aceita qualquer método.
local function fake(level, parent)
    local r = { level = level or 5, shown = true, alpha = 1, parent = parent, made = {} }
    return setmetatable(r, { __index = function(self, k)
        if type(k) ~= "string" or not k:find("^%u%l") or k:find("^Nx") then return nil end
        return function(_, ...)
            local a = { ... }
            if k == "Show" then self.shown = true
            elseif k == "Hide" then self.shown = false
            elseif k == "SetShown" then self.shown = a[1]
            elseif k == "SetAlpha" then self.alpha = a[1]
            elseif k == "SetFrameLevel" then self.level = a[1]
            elseif k == "GetFrameLevel" then return self.level
            elseif k == "GetEffectiveScale" then return 1
            elseif k == "SetBackdrop" then self.backdrop = a[1]
            elseif k == "SetBackdropColor" then self.bg = a
            elseif k == "SetBackdropBorderColor" then self.edge = a
            elseif k == "SetHeight" then self.height = a[1]
            elseif k == "CreateTexture" then
                local t = fake(0, self)
                self.made[#self.made + 1] = t
                return t
            end
        end
    end })
end

-- A API com as cores de fábrica do DaylightUI 3.5.
local function fakeApi(over)
    over = over or {}
    local d = { skinned = {}, painted = {}, handlers = {}, accent = { 0.8, 0.4, 0.2 }, font = "Fonts\\Daylight.ttf",
        general = { borderPx = 8, windowAlpha = 0.85, windowTint = "daylight", windowTintColor = { 0.1, 0.2, 0.3 } } }
    d.API = {
        major = over.major or 1, minor = 33, LINE = 2,
        For = function() return {} end,
        GetSetting = function(scope, key) return scope == "general" and d.general[key] or nil end,
        IsModuleEnabled = function() return true end,
        GetFrame = function() end,
        IsSetupShown = function() return false end,
        On = function(event, fn, owner) d.handlers[event] = fn; d.owner = owner end,
        Skin = function(frame, opts) d.skinned[#d.skinned + 1] = { frame = frame, opts = opts }; return {} end,
        PaintAccent = function(tex, alpha) d.painted[#d.painted + 1] = { tex, alpha } end,
        Accent = function() return d.accent[1], d.accent[2], d.accent[3] end,
        Font = function() return d.font end,
        Colors = function()
            return { TITLE = { 1, 1, 1 }, TEXT = { 0.949, 0.933, 0.902 }, LABEL = { 0.76, 0.71, 0.62 }, OFF = { 0.55, 0.51, 0.45 } }
        end,
        CardColors = function()
            local out = {}
            for _, k in ipairs({ "window", "sidebar", "list", "stage", "card", "cardEdge", "control", "controlHover", "track" }) do
                out[k] = { 0.08, 0.08, 0.09, 1 }
            end
            return out
        end,
    }
    for name in pairs(over.without or {}) do d.API[name] = nil end
    return d
end

local function load(dui, skinProfile)
    local frames = {}
    local env = wow.lenientEnv({
        DaylightUI = dui or false,
        UIParent = fake(0),
        GetPhysicalScreenSize = function() return 1366, 768 end,
        CreateFrame = function(_, _, parent)
            local f = fake(parent and parent.level or 0, parent)
            frames[#frames + 1] = f
            return f
        end,
        InCombatLockdown = function() return false end,
    }, { "NineSliceUtil", "NineSliceLayouts" })
    env._G = env
    env.Carbonite.UI = {}
    env.Nx = wow.namespace({ db = { profile = { Skin = skinProfile or {} } } })
    loader.run(env, "Carbonite/UI/Skin.lua")
    loader.run(env, "Carbonite/Modules/CombatLockdown/CombatLockdown.lua")
    loader.run(env, "Carbonite/Modules/Integrations/DaylightUI.lua")
    loader.run(env, "Carbonite/Modules/Integrations/DaylightTheme.lua")
    local Skin = env.Carbonite.UI.Skin
    return env.Carbonite.Modules.Integrations.DaylightTheme, Skin, env, frames
end

local function has(list, name)
    for _, v in ipairs(list) do if v == name then return true end end
    return false
end

describe("tema DaylightUI: na lista só com o addon (#394)", function()
    it("entra com a API em uso", function()
        local T, Skin = load(fakeApi())
        expect(has(Skin:ListThemes(), "DaylightUI")).toBe(false)
        expect(T:Register()).toBe(true)
        expect(has(Skin:ListThemes(), "DaylightUI")).toBe(true)
    end)

    it("fica fora sem o addon, com outro major ou sem uma função visual (CA-08)", function()
        for _, dui in ipairs({ false, fakeApi({ major = 2 }), fakeApi({ without = { Skin = true } }),
            fakeApi({ without = { CardColors = true } }) }) do
            local T, Skin = load(dui or nil)
            expect(T:Register()).toBe(false)
            expect(has(Skin:ListThemes(), "DaylightUI")).toBe(false)
        end
    end)

    it("erro na API não derruba o Carbonite", function()
        local dui = fakeApi()
        dui.API.Colors = function() error("quebrou") end
        local T = load(dui)
        expect(T:Register()).toBe(false)
    end)

    it("não troca o tema de ninguém sozinho", function()
        local T, Skin = load(fakeApi(), { Name = "Modern Dark" })
        T:Register()
        Skin:Set("Modern Dark", true)
        expect(Skin.activeName).toBe("Modern Dark")
    end)

    it("é registrado depois do login e antes de as opções listarem os temas", function()
        local src = loader.read("Carbonite/Modules/InitFlow/SetupPipeline.lua")
        local reg, opts = src:find("daylightTheme:Register()", 1, true), src:find("Nx.Opts:Init()", 1, true)
        expect(reg ~= nil and opts ~= nil and reg < opts).toBe(true)
    end)
end)

describe("tema DaylightUI: cores, fonte e fundo", function()
    it("usa a cor e a opacidade de janela do DaylightUI, e a cor personalizada se houver", function()
        local dui = fakeApi()
        local T, Skin = load(dui)
        T:Register(); Skin:Set("DaylightUI")
        local bg = Skin:GetBackgroundColor()
        expect(bg[1]).toBe(0.08); expect(bg[4]).toBe(0.85)
        expect(Skin:GetFixedBackgroundColor()[4]).toBe(0.85)
        dui.general.windowTint = "custom"
        T:Register()
        expect(Skin:GetBackgroundColor()[2]).toBe(0.2)
    end)

    it("uma cor escolhida nas opções do Carbonite continua valendo", function()
        local T, Skin, env = load(fakeApi())
        T:Register(); Skin:Set("DaylightUI")
        env.Nx.db.profile.Skin.WinSizedBgColor = "0|0|0|0.5"
        expect(Skin:GetBackgroundColor()[4]).toBe(0.5)
    end)

    it("define toda cor compartilhada que as janelas usam", function()
        local T, Skin = load(fakeApi())
        local theme = T:Build()
        for name in pairs(Skin.tokens) do
            expect(name .. "=" .. type(theme.tokens[name])).toBe(name .. "=string")
        end
        for name, value in pairs(theme.tokens) do
            expect(Skin.tokens[name] ~= nil).toBe(true)
            expect(select(2, value:gsub("|", ""))).toBe(3)
        end
    end)

    it("a fonte é a do DaylightUI, e só nesse tema", function()
        local T, Skin, env = load(fakeApi())
        loader.run(env, "Carbonite/UI/Font.lua")
        local Font = env.Carbonite.UI.Font
        T:Register(); Skin:Set("DaylightUI")
        expect(Font:GameFace()).toBe("Fonts\\Daylight.ttf")
        Skin:Set("Modern Dark")
        expect(Font:GameFace()).toBeNil()
        Skin:Set("Blizzard")
        expect(Font:GameFace()).toBe(Font.GAME_FACE)
    end)

    it("não usa as listas nem a moldura do tema Blizzard", function()
        local T, Skin = load(fakeApi())
        T:Register(); Skin:Set("DaylightUI")
        expect(Skin:GameStyle()).toBe(false)
        expect(Skin:GetGameFrame()).toBeNil()
    end)
end)

describe("tema DaylightUI: moldura", function()
    it("veste um quadro filho, sem o fundo do DaylightUI, com a linha de destaque", function()
        local dui = fakeApi()
        local T, Skin = load(dui)
        T:Register(); Skin:Set("DaylightUI")
        local win = fake(10)
        local holder = Skin:DressShell(win, { line = true })
        expect(holder ~= win and holder.parent == win).toBe(true)
        expect(holder.level).toBe(11)
        expect(dui.skinned[1].frame).toBe(holder)
        expect(dui.skinned[1].opts.noBackground).toBe(true)
        expect(#dui.painted).toBe(1)
        expect(Skin:DressShell(win, { line = true })).toBe(holder)
        expect(#holder.made).toBe(1)
    end)

    it("a borda nunca passa do espaço que as janelas reservam", function()
        local dui = fakeApi()
        local T, Skin, env = load(dui)
        T:Register(); Skin:Set("DaylightUI")
        Skin:DressShell(fake(1))
        expect(dui.skinned[1].opts.borderPx).toBe(7)
        dui.general.borderPx = 2
        Skin:DressShell(fake(1))
        expect(dui.skinned[2].opts.borderPx).toBe(2)
        local engine = loader.read("Carbonite/Modules/UI/UIEngine.lua")
        expect(engine:find("self.BORDERW = " .. T.BORDER_ROOM, 1, true) ~= nil).toBe(true)
        expect(env.Carbonite.UI.Skin:GetBackdrop().insets.left < T.BORDER_ROOM).toBe(true)
    end)

    it("trocar de tema esconde a moldura, e voltar a mostra (R11)", function()
        local T, Skin = load(fakeApi())
        T:Register(); Skin:Set("DaylightUI")
        local win = fake(10)
        local holder = Skin:DressShell(win)
        Skin:Set("Modern Dark")
        expect(Skin:DressShell(win)).toBeNil()
        expect(holder.shown).toBe(false)
        Skin:Set("DaylightUI")
        expect(Skin:DressShell(win)).toBe(holder)
        expect(holder.shown).toBe(true)
    end)

    it("outros temas não criam quadro nenhum", function()
        local _, Skin, _, frames = load(fakeApi())
        Skin:Set("Blizzard", true)
        expect(Skin:DressShell(fake(1))).toBeNil()
        expect(#frames).toBe(0)
    end)

    it("diálogos e assistente recebem a moldura pelo Skin:Apply", function()
        local dui = fakeApi()
        local T, Skin = load(dui)
        T:Register(); Skin:Set("DaylightUI")
        local f = fake(3)
        Skin:Apply(f)
        expect(#dui.skinned).toBe(1)
        expect(f.backdrop.edgeFile).toBeNil()
        expect(f.bg[4]).toBe(0.85)
    end)
end)

describe("tema DaylightUI: janelas e menus do Carbonite", function()
    local function engine()
        local dui = fakeApi()
        local T, Skin, env = load(dui)
        T:Register(); Skin:Set("DaylightUI")
        env.Nx.Skin = { GetBackdrop = function() return Skin:GetBackdrop() end,
            GetBorderCol = function() return Skin:GetBorderColor() end,
            GetBGCol = function() return Skin:GetBackgroundColor() end }
        loader.run(env, "Carbonite/Modules/UI/UIEngine.lua")
        env.Nx.Util_str2rgba = function(s) return s end
        return env.Nx, Skin, dui
    end

    local function window(Nx)
        return setmetatable({ Frm = fake(5), Border = true, TitleBar = false, HeaderRule = false, FootBar = false,
            GameFrame = false, WantGameFrame = false, NoEdgeInGameStyle = false, BackgndFadeTarget = 1,
            PlaceTitleBar = function() end, PlaceFootBar = function() end }, { __index = Nx.Window })
    end

    it("a moldura nasce com a janela e some e volta junto com a borda", function()
        local Nx = engine()
        local win = window(Nx)
        win:CreateBorders()
        expect(win.SkinShell ~= false).toBe(true)
        win:SetBordersFade(0)
        expect(win.SkinShell.alpha).toBe(0)
        -- Janela travada: refazer o tema não traz a borda de volta.
        win:DressSkinShell()
        expect(win.SkinShell.alpha).toBe(0)
        win:SetBordersFade(1)
        expect(win.SkinShell.alpha).toBe(1)
    end)

    it("ResetBackdrops troca a moldura das janelas abertas", function()
        local Nx, Skin = engine()
        local win = window(Nx)
        win:CreateBorders()
        local holder = win.SkinShell
        Nx.Window.Wins = { [win] = true }
        Skin.activeName = "Modern Dark"
        Nx.Window:ResetBackdrops()
        expect(win.SkinShell).toBe(false)
        expect(holder.shown).toBe(false)
        expect(win.Frm.backdrop.edgeFile ~= nil).toBe(true)
        Skin.activeName = "DaylightUI"
        Nx.Window:ResetBackdrops()
        expect(win.SkinShell).toBe(holder)
        expect(holder.shown).toBe(true)
    end)

    it("o menu ganha a moldura sem a linha de destaque, e a perde em outro tema", function()
        local Nx, Skin, dui = engine()
        local menu = setmetatable({ MainFrm = fake(5) }, { __index = Nx.Menu })
        menu:SetSkin()
        expect(#dui.skinned).toBe(1)
        expect(#dui.painted).toBe(0)
        local holder = dui.skinned[1].frame
        Skin.activeName = "Blizzard"
        menu:SetSkin()
        expect(holder.shown).toBe(false)
    end)
end)

describe("tema DaylightUI: acompanha o DaylightUI (CA-06)", function()
    it("StyleChanged refaz cores e fonte sem recarregar", function()
        local dui = fakeApi()
        local T, Skin = load(dui)
        T:Register(); Skin:Set("DaylightUI")
        expect(dui.owner).toBe("Carbonite")
        dui.accent, dui.font = { 0, 1, 0 }, "Fonts\\Outra.ttf"
        dui.handlers.StyleChanged()
        expect(select(2, Skin:GetToken("tabTextActive"))).toBe(1)
        expect(Skin:GetActive().fontFace).toBe("Fonts\\Outra.ttf")
    end)

    it("uma rajada de mudanças refaz uma vez; em combate, espera", function()
        local dui = fakeApi()
        local T, Skin, env = load(dui)
        T:Register(); Skin:Set("DaylightUI")
        local later, updates, queued = {}, 0, nil
        env.C_Timer = { After = function(_, fn) later[#later + 1] = fn end }
        Skin.Update = function() updates = updates + 1 end
        for _ = 1, 5 do dui.handlers.StyleChanged() end
        expect(#later).toBe(1)
        env.Carbonite.Modules.CombatLockdown.RunWhenSafe = function(_, fn) queued = fn end
        later[1]()
        expect(updates).toBe(0)
        queued()
        expect(updates).toBe(1)
    end)

    it("com outro tema em uso, só atualiza a tabela", function()
        local dui = fakeApi()
        local T, Skin = load(dui)
        T:Register(); Skin:Set("Modern Dark")
        local updates = 0
        Skin.Update = function() updates = updates + 1 end
        dui.handlers.StyleChanged()
        expect(updates).toBe(0)
    end)
end)

describe("tema DaylightUI: addon desligado (CA-07)", function()
    it("usa o Blizzard sem apagar a escolha nem as cores; ao voltar, o tema volta", function()
        local saved = { Name = "DaylightUI", WinSizedBgColor = "0|0|0|0.5" }
        local _, Skin = load(nil, saved)
        Skin:Set(saved.Name, true)
        expect(Skin.activeName).toBe("Blizzard")
        expect(saved.Name).toBe("DaylightUI")
        expect(saved.WinSizedBgColor).toBe("0|0|0|0.5")
        local T, Again = load(fakeApi(), saved)
        T:Register()
        Again:Set(saved.Name, true)
        expect(Again.activeName).toBe("DaylightUI")
    end)

    it("escolher outro tema com ele desligado vale como escolha nova", function()
        local saved = { Name = "DaylightUI" }
        local _, Skin = load(nil, saved)
        Skin:Set(saved.Name, true)
        Skin:Set("Glass")
        expect(saved.Name).toBe("Glass")
    end)

    it("um nome desconhecido continua virando Blizzard no perfil", function()
        local saved = { Name = "Tema Antigo" }
        local _, Skin = load(nil, saved)
        Skin:Set(saved.Name, true)
        expect(saved.Name).toBe("Blizzard")
    end)
end)

describe("assistente: tema DaylightUI", function()
    it("aparece como terceira escolha só com o tema registrado, sem repetir", function()
        local T, Skin, env = load(fakeApi())
        env.Nx.db.profile.Map, env.Nx.db.profile.MiniMap, env.Nx.db.profile.Version = {}, {}, {}
        env.Nx.db.profile.Track = {}
        loader.run(env, "Carbonite/Modules/Assistant/Assistant.lua")
        local A = env.Carbonite.Modules.Assistant
        local choices = A.PAGES[A:PageIndex("theme")].choices
        A:SyncPages()
        expect(#choices).toBe(2)
        T:Register()
        A:SyncPages(); A:SyncPages()
        expect(#choices).toBe(3)
        expect(choices[3].value).toBe("DaylightUI")
        Skin.themes.DaylightUI = nil
        A:SyncPages()
        expect(#choices).toBe(2)
    end)
end)
