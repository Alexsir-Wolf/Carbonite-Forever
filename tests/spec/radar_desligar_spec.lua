-- Radar de inimigos (#377): o botão da barra do mapa liga e desliga o radar
-- inteiro, a mesma chave da opção "Ligar o radar de inimigos". Desligado: sem
-- som, sem aviso na tela e sem janela.

local ME = { name = "Eu", faction = "Alliance" }

local function horde(name)
    return { name = name, faction = "Horde", level = 60, class = "Guerreiro", classFile = "WARRIOR", pvp = true }
end

-- Radar e janela num mundo falso, com um botão falso da barra num mapa.
-- Com `opts.grouped`, os avisos esperam w:flush() (o C_Timer.After guarda).
local function load(opts)
    opts = opts or {}
    local w = { units = { player = ME }, time = 100, sounds = {}, notices = {}, timers = {} }
    function w:flush()
        local timers = self.timers
        self.timers = {}
        for _, fn in ipairs(timers) do fn() end
    end
    local function u(unit) return w.units[unit] end
    local env = wow.env({
        GetTime = function() return w.time end,
        UnitExists = function(unit) return u(unit) ~= nil end,
        UnitIsPlayer = function(unit) return u(unit) ~= nil end,
        UnitIsUnit = function(a, b) return u(a) ~= nil and u(a) == u(b) end,
        UnitFactionGroup = function(unit) return u(unit) and u(unit).faction end,
        UnitIsEnemy = function(_, unit) return u(unit) ~= nil and u(unit).faction ~= ME.faction end,
        UnitCanAttack = function() return false end,
        UnitIsPVP = function(unit) return u(unit) ~= nil and u(unit).pvp == true end,
        UnitIsPVPFreeForAll = function() return false end,
        UnitName = function(unit) if u(unit) then return u(unit).name end end,
        UnitLevel = function(unit) return u(unit) and u(unit).level end,
        UnitClass = function(unit) if u(unit) then return u(unit).class, u(unit).classFile end end,
        UnitRace = function() return nil end,
        GetGuildInfo = function() return nil end,
        IsInInstance = function() return false end,
        C_PvP = { GetZonePVPInfo = function() return "contested" end },
        IsInRaid = function() return false end,
        IsInGroup = function() return false end,
        RaidWarningFrame = {},
        RaidNotice_AddMessage = function(_, text) w.notices[#w.notices + 1] = text end,
        ChatTypeInfo = { RAID_WARNING = { r = 1, g = .28, b = 0 } },
        SOUNDKIT = { RAID_WARNING = 8959 },
        PlaySound = function(kit) w.sounds[#w.sounds + 1] = kit end,
    })
    if opts.grouped then
        env.C_Timer = { After = function(_, fn) w.timers[#w.timers + 1] = fn end }
    end
    local settings = {}
    for k, v in pairs(opts.settings or {}) do settings[k] = v end
    env.Nx = { db = { profile = { Radar = settings } }, Map = { Maps = {} } }
    loader.run(env, "Carbonite/Modules/Radar/EnemyRadar.lua")
    loader.run(env, "Carbonite/Modules/Radar/RadarWindow.lua")
    local Radar = env.Carbonite.Modules.Radar

    local W = Radar.Window
    W.Win = {
        shown = false,
        Show = function(self, on) self.shown = on ~= false end,
        IsShown = function(self) return self.shown end,
        SetTitle = function() end,
    }
    W.List = {
        Frm = { IsMouseOver = function() return false end },
        Empty = function() end, ItemAdd = function() end, ItemSet = function() end, Update = function() end,
    }
    W.EmptyHint = { SetText = function() end, Show = function() end, Hide = function() end }

    local but = { Frm = {} }
    function but:SetPressed(on) self.Pressed = on end
    env.Nx.Map.Maps[1] = { ButRadar = but }

    if opts.start ~= false then Radar:Apply() end
    return Radar, w, settings, but, env
end

local function fire(Radar, event, unit)
    Radar.Frame.scripts.OnEvent(Radar.Frame, event, unit)
end

local OFF_TIP = "Enemy Radar\nOff: click to turn it on."
local ON_TIP = "Enemy Radar\nOn: click to turn it off."

describe("radar: o botão da barra liga e desliga o radar inteiro (#377)", function()
    it("ligado, o clique desliga tudo: eventos, lista e janela, e o botão apaga", function()
        local Radar, w, settings, but = load()
        expect(but.Pressed).toBe(true)
        w.units.nameplate1 = horde("Grom")
        fire(Radar, "NAME_PLATE_UNIT_ADDED", "nameplate1")
        expect(Radar.Window.Win.shown).toBe(true)

        expect(Radar:ToggleByButton()).toBe(false)
        expect(settings.Enable).toBe(false)
        expect(Radar.Running).toBe(false)
        expect(next(Radar.Frame.events)).toBeNil()
        expect(next(Radar.Active)).toBeNil()
        expect(Radar.Window.Win.shown).toBe(false)
        expect(but.Pressed).toBe(false)
        expect(but.Frm.NxTip).toBe(OFF_TIP)
        expect(but.Tip).toBe(OFF_TIP)
    end)

    it("desligado pelo botão, inimigo novo não entra, não toca som, não avisa e não abre a janela", function()
        local Radar, w = load()
        Radar:ToggleByButton()
        w.units.target = horde("Grom")
        w.units.mouseover = horde("Thrall")
        w.units.nameplate1 = horde("Garrosh")
        fire(Radar, "PLAYER_TARGET_CHANGED")
        fire(Radar, "UPDATE_MOUSEOVER_UNIT")
        fire(Radar, "NAME_PLATE_UNIT_ADDED", "nameplate1")
        Radar:Tick()
        expect(next(Radar.Active)).toBeNil()
        expect(#w.sounds).toBe(0)
        expect(#w.notices).toBe(0)
        expect(Radar.Window.Win.shown).toBe(false)
    end)

    it("um aviso na fila quando o radar desliga não sai", function()
        local Radar, w = load({ grouped = true })
        w.units.nameplate1 = horde("Grom")
        fire(Radar, "NAME_PLATE_UNIT_ADDED", "nameplate1")
        Radar:ToggleByButton()
        w:flush()
        expect(#w.sounds).toBe(0)
        expect(#w.notices).toBe(0)
        expect(Radar.Window.Win.shown).toBe(false)
    end)

    it("desligado, o clique liga o radar, abre a janela e acende o botão", function()
        local Radar, _, settings, but = load({ settings = { Enable = false } })
        expect(but.Pressed).toBe(false)
        expect(but.Frm.NxTip).toBe(OFF_TIP)

        expect(Radar:ToggleByButton()).toBe(true)
        expect(settings.Enable).toBe(true)
        expect(Radar.Running).toBe(true)
        expect(Radar.Window.Win.shown).toBe(true)
        expect(but.Pressed).toBe(true)
        expect(but.Frm.NxTip).toBe(ON_TIP)
        -- Aberta pelo usuário: fica aberta com a lista vazia.
        Radar:Tick()
        expect(Radar.Window.Win.shown).toBe(true)
    end)

    it("a opção também muda o botão, sem abrir a janela", function()
        local Radar, _, settings, but = load()
        settings.Enable = false
        Radar:Apply()
        expect(but.Pressed).toBe(false)
        expect(but.Frm.NxTip).toBe(OFF_TIP)
        settings.Enable = true
        Radar:Apply()
        expect(but.Pressed).toBe(true)
        expect(but.Frm.NxTip).toBe(ON_TIP)
        expect(Radar.Window.Win.shown).toBe(false)
    end)

    it("o botão criado depois ganha o estado do radar", function()
        local Radar = load({ settings = { Enable = false } })
        local late = { Frm = {} }
        function late:SetPressed(on) self.Pressed = on end
        Radar:StyleButton(late)
        expect(late.Pressed).toBe(false)
        expect(late.Frm.NxTip).toBe(OFF_TIP)
    end)

    it("sem o banco salvo, ligar não quebra nem muda os padrões", function()
        local Radar, _, _, _, env = load({ start = false })
        env.Nx.db = nil
        expect(Radar:SetEnabled(false)).toBe(false)
        expect(Radar.DEFAULTS.Enable).toBe(true)
    end)
end)

describe("radar: /carb radar e o menu com o radar desligado (#377)", function()
    it("abrir a janela liga o radar; fechar só fecha a janela", function()
        local Radar, _, settings, but = load({ settings = { Enable = false } })
        Radar.Window:ToggleShow()
        expect(settings.Enable).toBe(true)
        expect(Radar.Running).toBe(true)
        expect(Radar.Window.Win.shown).toBe(true)
        expect(but.Pressed).toBe(true)

        Radar.Window:ToggleShow()
        expect(Radar.Window.Win.shown).toBe(false)
        expect(Radar.Running).toBe(true)
        expect(settings.Enable).toBe(true)
    end)
end)

describe("radar: o botão na barra do mapa (#377)", function()
    local function types()
        local env = wow.lenientEnv()
        env.C_Texture = { GetAtlasInfo = function() return nil end }
        env.Nx = wow.namespace()
        loader.run(env, "Carbonite/Modules/UI/UIEngine.lua")
        env.Nx.Button:UseClientAtlases()
        return env.Nx.Button.TypeData
    end

    local function src(path)
        return (loader.read(path):gsub(string.char(13), ""))
    end

    it("é de alternância, com a mira nos dois estados e apagado quando desligado", function()
        local t = types().MapRadar
        expect(t.Bool).toBe(true)
        expect(t.Up).toBe("$Ability_Hunter_SniperShot")
        expect(t.Dn).toBe("$Ability_Hunter_SniperShot")
        expect(t.AlphaUp).toBe(.5)
        expect(t.AlphaDn).toBe(1)
    end)

    it("o clique liga e desliga o radar, e a barra guarda o botão com o estado", function()
        local map = src("Carbonite/Modules/Map/MapEngine.lua")
        local handler = map:match("function Nx%.Map:OnButToggleRadar %(but%).-\nend\n") or ""
        expect(handler).toContain("radar:ToggleByButton ()")
        expect(handler:find("ToggleShow", 1, true)).toBeNil()
        local bar = map:match("function Nx%.Map:CreateToolBar%(%).-\nend\n") or ""
        expect(bar).toContain('Nx.Button.TypeData["MapRadar"]')
        expect(bar).toContain("self.ButRadar = but")
        expect(bar).toContain("radar:StyleButton (but)")
    end)
end)
