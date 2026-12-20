-- Carbonite/Modules/Radar: radar de jogadores inimigos com aviso na tela e som (#352)

local ME = { name = "Eu", faction = "Alliance" }

-- Um jogador da Horda com PvP ligado, nível 60, guerreiro.
local function horde(name, fields)
    local u = { name = name, faction = "Horde", level = 60, class = "Guerreiro", classFile = "WARRIOR", pvp = true }
    for k, v in pairs(fields or {}) do u[k] = v end
    return u
end

-- Carrega o radar e a janela num mundo falso. `w.units` liga cada unidade
-- (nameplate1, target...) a um jogador; `w.time` é o relógio do jogo.
-- Com `opts.grouped`, os avisos esperam w:flush() (o C_Timer.After guarda).
local function load(opts)
    opts = opts or {}
    local w = { units = { player = ME }, time = 100, sounds = {}, notices = {}, timers = {}, zone = "contested" }
    function w:flush()
        local timers = self.timers
        self.timers = {}
        for _, fn in ipairs(timers) do fn() end
    end
    local function u(unit) return w.units[unit] end
    local env = wow.env({
        GetTime = function() return w.time end,
        UnitExists = function(unit) return u(unit) ~= nil end,
        UnitIsPlayer = function(unit) return u(unit) ~= nil and u(unit).npc ~= true end,
        UnitIsUnit = function(a, b) return u(a) ~= nil and u(a) == u(b) end,
        UnitFactionGroup = function(unit) return u(unit) and u(unit).faction end,
        UnitIsEnemy = function(_, unit) return u(unit) ~= nil and u(unit).faction ~= ME.faction end,
        UnitCanAttack = function(_, unit) return u(unit) ~= nil and u(unit).attackable == true end,
        UnitIsPVP = function(unit) return u(unit) ~= nil and u(unit).pvp == true end,
        UnitIsPVPFreeForAll = function(unit) return u(unit) ~= nil and u(unit).ffa == true end,
        UnitName = function(unit) if u(unit) then return u(unit).name, u(unit).realm end end,
        UnitLevel = function(unit) return u(unit) and u(unit).level end,
        UnitClass = function(unit) if u(unit) then return u(unit).class, u(unit).classFile end end,
        UnitRace = function(unit) return u(unit) and u(unit).race end,
        GetGuildInfo = function(unit) return u(unit) and u(unit).guild end,
        IsInInstance = function() return w.instance ~= nil, w.instance end,
        C_PvP = { GetZonePVPInfo = function() return w.zone end },
        IsInRaid = function() return w.raid == true end,
        IsInGroup = function() return w.party == true or w.raid == true end,
        GetNumGroupMembers = function() return w.members or 0 end,
        RaidWarningFrame = {},
        RaidNotice_AddMessage = function(_, text) w.notices[#w.notices + 1] = text end,
        ChatTypeInfo = { RAID_WARNING = { r = 1, g = .28, b = 0 } },
        SOUNDKIT = { RAID_WARNING = 8959 },
        PlaySound = function(kit, channel) w.sounds[#w.sounds + 1] = tostring(kit) .. ":" .. tostring(channel) end,
        RAID_CLASS_COLORS = { WARRIOR = { colorStr = "ffc69b6d" }, MAGE = { r = 0, g = 1, b = 1 } },
        GetCVarBool = opts.plates == false and function() return false end or nil,
        issecretvalue = opts.secret,
    })
    if opts.grouped then
        env.C_Timer = { After = function(_, fn) w.timers[#w.timers + 1] = fn end }
    end
    local settings = {}
    for k, v in pairs(opts.settings or {}) do settings[k] = v end
    env.Nx = { db = { profile = { Radar = settings } } }
    loader.run(env, "Carbonite/Modules/Radar/EnemyRadar.lua")
    loader.run(env, "Carbonite/Modules/Radar/RadarWindow.lua")
    local Radar = env.Carbonite.Modules.Radar
    if opts.start ~= false then Radar:Apply() end
    return Radar, w, settings, env
end

-- Dispara um evento do jogo pelo quadro do radar.
local function fire(Radar, event, unit)
    Radar.Frame.scripts.OnEvent(Radar.Frame, event, unit)
end

-- Põe um jogador numa placa de nome e avisa o radar.
local function plate(Radar, w, n, player)
    w.units["nameplate" .. n] = player
    fire(Radar, "NAME_PLATE_UNIT_ADDED", "nameplate" .. n)
end

local function names(Radar)
    local out = {}
    for _, e in ipairs(Radar:List()) do out[#out + 1] = e.Name end
    return table.concat(out, ",")
end

-- Janela falsa: guarda o título, as linhas e a dica de lista vazia.
local function fakeWindow(W)
    W.Win = {
        shown = false,
        Show = function(self, on) self.shown = on ~= false end,
        IsShown = function(self) return self.shown end,
        SetTitle = function(self, t) self.title = t end,
    }
    W.List = {
        -- O mouse está sobre a lista, a menos que o teste diga over = false.
        Frm = { IsMouseOver = function(self) return self.over ~= false end },
        rows = {},
        Empty = function(self) self.rows = {} end,
        ItemAdd = function(self, data) self.rows[#self.rows + 1] = { data = data } end,
        ItemSet = function(self, n, s) self.rows[#self.rows][n] = s end,
        Update = function() end,
    }
    W.EmptyHint = {
        SetText = function(self, t) self.text = t end,
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
    }
    return W
end

-- Tooltip falso do Carbonite: guarda as linhas e o dono.
local function fakeTooltip(env)
    local tip = { lines = nil, owner = nil }
    local frame = {
        IsOwned = function(_, owner) return tip.owner == owner end,
        Hide = function() tip.lines, tip.owner = nil, nil end,
    }
    env.Carbonite.UI = env.Carbonite.UI or {}
    env.Carbonite.UI.Tooltip = {
        Show = function(_, owner, anchor, lines, x)
            tip.owner, tip.anchor, tip.lines, tip.x = owner, anchor, lines, x
        end,
        Hide = frame.Hide,
        Get = function() return frame end,
    }
    return tip
end

describe("radar: detecção", function()
    it("um inimigo com PvP na placa de nome entra na lista, avisa na tela e toca o som", function()
        local Radar, w = load()
        plate(Radar, w, 1, horde("Grom"))
        local e = Radar.Active.Grom
        expect(e.Name).toBe("Grom")
        expect(e.Level).toBe(60)
        expect(e.Class).toBe("Guerreiro")
        expect(e.PvP).toBe(true)
        expect(#w.notices).toBe(1)
        expect(w.notices[1]).toBe("Enemy nearby: |cffc69b6dGrom|r (60 Guerreiro, PvP on)")
        expect(w.sounds[1]).toBe("8959:Master")
    end)

    it("um inimigo sem PvP entra como PvP desligado e também avisa", function()
        local Radar, w = load()
        plate(Radar, w, 1, horde("Thrall", { pvp = false }))
        expect(Radar.Active.Thrall.PvP).toBe(false)
        expect(w.notices[1]).toContain("PvP off")
    end)

    it("alvo, foco e mouseover também detectam", function()
        local Radar, w = load()
        w.units.target = horde("Alvo")
        fire(Radar, "PLAYER_TARGET_CHANGED")
        w.units.focus = horde("Foco")
        fire(Radar, "PLAYER_FOCUS_CHANGED")
        w.units.mouseover = horde("Mouse")
        fire(Radar, "UPDATE_MOUSEOVER_UNIT")
        expect(names(Radar)).toBe("Alvo,Foco,Mouse")
    end)

    it("o alvo de quem está no grupo entra na varredura", function()
        local Radar, w = load()
        w.party = true
        w.units.party2target = horde("DoGrupo")
        Radar:Tick()
        expect(Radar.Active.DoGrupo ~= nil).toBe(true)
    end)

    it("as placas que já estavam na tela entram ao ligar o radar", function()
        local Radar, w = load({ start = false })
        w.units.nameplate7 = horde("JaEstava")
        Radar:Apply()
        expect(Radar.Active.JaEstava ~= nil).toBe(true)
        expect(Radar.Plates.nameplate7).toBe(true)
    end)

    it("guarda o nome com o reino como chave e mostra sem o reino", function()
        local Radar, w = load()
        plate(Radar, w, 1, horde("Grom", { realm = "Azralon" }))
        expect(Radar.Active["Grom-Azralon"].Name).toBe("Grom")
    end)

    it("nível escondido vira ?? no pop-up", function()
        local Radar, w = load()
        plate(Radar, w, 1, horde("Caveira", { level = -1 }))
        local lines = Radar.Window:TipLines(Radar.Active.Caveira, w.time)
        expect(lines[2]).toBe("Level ?? Guerreiro")
    end)

    it("guarda raça e guilda para o pop-up", function()
        local Radar, w = load()
        plate(Radar, w, 1, horde("Grom", { race = "Orc", guild = "Horda Unida" }))
        expect(Radar.Active.Grom.Race).toBe("Orc")
        expect(Radar.Active.Grom.Guild).toBe("Horda Unida")
    end)
end)

describe("radar: quem não é inimigo", function()
    it("a própria facção, NPCs e eu mesmo ficam de fora", function()
        local Radar, w = load()
        plate(Radar, w, 1, { name = "Aliado", faction = "Alliance", pvp = true })
        plate(Radar, w, 2, { name = "Lobo", faction = "Horde", npc = true })
        w.units.target = ME
        fire(Radar, "PLAYER_TARGET_CHANGED")
        expect(names(Radar)).toBe("")
        expect(#w.notices).toBe(0)
    end)

    it("duelo da mesma facção fica de fora; PvP livre para todos entra", function()
        local Radar, w = load()
        plate(Radar, w, 1, { name = "Duelista", faction = "Alliance", attackable = true })
        plate(Radar, w, 2, { name = "Arena", faction = "Alliance", attackable = true, ffa = true, level = 58 })
        expect(names(Radar)).toBe("Arena")
        expect(Radar.Active.Arena.PvP).toBe(true)
    end)

    it("nome secreto não gera erro nem entrada", function()
        local Radar, w = load({ secret = function(v) return v == "Secreto" end })
        expect(function() plate(Radar, w, 1, horde("Secreto")) end).toNotThrow()
        expect(names(Radar)).toBe("")
    end)

    it("não usa o log de combate", function()
        local Radar = load()
        expect(Radar.Frame.events.COMBAT_LOG_EVENT_UNFILTERED).toBeNil()
        expect(Radar.Frame.events.NAME_PLATE_UNIT_ADDED).toBe(true)
    end)
end)

describe("radar: opções de PvP", function()
    it("sem 'Avisar inimigos sem PvP', o sem PvP entra calado e avisa se ligar o PvP", function()
        local Radar, w = load({ settings = { AlertNoPvP = false } })
        local thrall = horde("Thrall", { pvp = false })
        plate(Radar, w, 1, thrall)
        expect(Radar.Active.Thrall ~= nil).toBe(true)
        expect(#w.notices).toBe(0)
        thrall.pvp = true
        w.time = w.time + 1
        Radar:Tick()
        expect(#w.notices).toBe(1)
        expect(w.notices[1]).toContain("PvP on")
    end)

    it("sem 'Mostrar inimigos sem PvP', o sem PvP não entra e quem desliga o PvP sai", function()
        local Radar, w = load({ settings = { ShowNoPvP = false } })
        plate(Radar, w, 1, horde("Thrall", { pvp = false }))
        local grom = horde("Grom")
        plate(Radar, w, 2, grom)
        expect(names(Radar)).toBe("Grom")
        grom.pvp = false
        Radar:Tick()
        expect(names(Radar)).toBe("")
    end)

    it("a lista acompanha o PvP do inimigo à vista", function()
        local Radar, w = load()
        local grom = horde("Grom", { pvp = false })
        plate(Radar, w, 1, grom)
        grom.pvp = true
        Radar:Tick()
        expect(Radar.Active.Grom.PvP).toBe(true)
    end)
end)

describe("radar: avisos", function()
    it("rever o mesmo inimigo não avisa de novo; depois de esquecido, avisa", function()
        local Radar, w = load()
        local grom = horde("Grom")
        plate(Radar, w, 1, grom)
        w.time = w.time + 30
        Radar:Tick()
        expect(#w.notices).toBe(1)
        fire(Radar, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
        w.units.nameplate1 = nil
        w.time = w.time + 61
        Radar:Tick()
        expect(names(Radar)).toBe("")
        w.time = w.time + 10
        plate(Radar, w, 3, grom)
        expect(#w.notices).toBe(2)
    end)

    it("três inimigos juntos geram um aviso só e um som só", function()
        local Radar, w = load({ grouped = true })
        plate(Radar, w, 1, horde("A"))
        plate(Radar, w, 2, horde("B", { pvp = false }))
        plate(Radar, w, 3, horde("C", { classFile = "MAGE", class = "Mago" }))
        expect(#w.notices).toBe(0)
        w:flush()
        expect(#w.notices).toBe(1)
        expect(w.notices[1]).toBe("3 enemies nearby (2 with PvP on): |cffc69b6dA|r, |cffc69b6dB|r, |cff00ffffC|r")
        expect(#w.sounds).toBe(1)
    end)

    it("o aviso agrupado traz os nomes na cor da classe", function()
        local Radar = load()
        local text = Radar:AlertText({
            { Name = "A", ClassFile = "WARRIOR", PvP = false },
            { Name = "C", ClassFile = "MAGE", PvP = false },
        })
        expect(text).toBe("2 enemies nearby: |cffc69b6dA|r, |cff00ffffC|r")
    end)

    it("o som respeita o intervalo de 3 s", function()
        local Radar, w = load()
        plate(Radar, w, 1, horde("A"))
        w.time = w.time + 1
        plate(Radar, w, 2, horde("B"))
        expect(#w.notices).toBe(2)
        expect(#w.sounds).toBe(1)
        w.time = w.time + 3
        plate(Radar, w, 3, horde("C"))
        expect(#w.sounds).toBe(2)
    end)

    it("sem aviso na tela nem som, só a lista", function()
        local Radar, w = load({ settings = { ScreenAlert = false, SoundAlert = false } })
        plate(Radar, w, 1, horde("Grom"))
        expect(names(Radar)).toBe("Grom")
        expect(#w.notices).toBe(0)
        expect(#w.sounds).toBe(0)
    end)

    it("em santuário entra na lista sem aviso", function()
        local Radar, w = load()
        w.zone = "sanctuary"
        plate(Radar, w, 1, horde("Grom"))
        expect(names(Radar)).toBe("Grom")
        expect(#w.notices).toBe(0)
    end)

    it("em campo de batalha e arena o radar descansa, a menos que a opção esteja ligada", function()
        local Radar, w = load()
        w.instance = "pvp"
        plate(Radar, w, 1, horde("Grom"))
        w.instance = "arena"
        plate(Radar, w, 2, horde("Thrall"))
        expect(names(Radar)).toBe("")
        local Radar2, w2 = load({ settings = { InBG = true } })
        w2.instance = "pvp"
        plate(Radar2, w2, 1, horde("Grom"))
        expect(names(Radar2)).toBe("Grom")
    end)

    it("ao entrar no campo de batalha a lista esvazia", function()
        local Radar, w = load()
        plate(Radar, w, 1, horde("Grom"))
        w.instance = "pvp"
        Radar:Tick()
        expect(names(Radar)).toBe("")
    end)
end)

describe("radar: lista", function()
    it("ordena: à vista, depois PvP ligado, depois o mais recente", function()
        local Radar, w = load()
        plate(Radar, w, 1, horde("Antigo", { pvp = false }))
        w.time = w.time + 1
        plate(Radar, w, 2, horde("Recente", { pvp = false }))
        fire(Radar, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
        fire(Radar, "NAME_PLATE_UNIT_REMOVED", "nameplate2")
        w.time = w.time + 10
        plate(Radar, w, 3, horde("VistoSemPvP", { pvp = false }))
        plate(Radar, w, 4, horde("VistoComPvP"))
        expect(names(Radar)).toBe("VistoComPvP,VistoSemPvP,Recente,Antigo")
    end)

    it("a lista tem só o nome, na cor da classe, e cinza fora de vista", function()
        local Radar, w = load()
        plate(Radar, w, 1, horde("Grom"))
        local e = Radar.Active.Grom
        expect(#Radar.Window.COLUMNS).toBe(1)
        expect(Radar.Window:Cells(e, w.time + 1)[1]).toBe("|cffc69b6dGrom|r")
        expect(Radar.Window:Cells(e, w.time + 12)[1]).toBe("|cff808080Grom|r")
    end)

    it("o pop-up mostra nome, guilda, nível com raça e classe, PvP e quando foi visto", function()
        local Radar, w = load()
        plate(Radar, w, 1, horde("Grom", { race = "Orc", guild = "Horda Unida" }))
        local e = Radar.Active.Grom
        expect(table.concat(Radar.Window:TipLines(e, w.time), "|")).toBe(
            "|cffc69b6dGrom|r|<Horda Unida>|Level 60 Orc Guerreiro||cffff4040PvP on|r|Seen now")
        local later = Radar.Window:TipLines(e, w.time + 12)
        expect(later[#later]).toBe("Seen 12 s ago")
    end)

    it("PvP ativo em vermelho e desativado em cinza no pop-up", function()
        local Radar = load()
        local on = Radar.Window:TipLines({ Name = "A", PvP = true, Seen = 0 }, 0)
        local off = Radar.Window:TipLines({ Name = "B", PvP = false, Seen = 0 }, 0)
        expect(on[3]).toBe("|cffff4040PvP on|r")
        expect(off[3]).toBe("|cff9d9d9dPvP off|r")
    end)
end)

describe("radar: janela", function()
    it("abre sozinha com o primeiro aviso e fecha quando a lista esvazia", function()
        local Radar, w = load()
        local W = fakeWindow(Radar.Window)
        plate(Radar, w, 1, horde("Grom"))
        expect(W.Win.shown).toBe(true)
        expect(W.Win.title).toBe("Radar (1)")
        expect(#W.List.rows).toBe(1)
        expect(W.List.rows[1][1]).toBe("|cffc69b6dGrom|r")
        expect(W.List.Selected).toBe(0)
        fire(Radar, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
        w.units.nameplate1 = nil
        w.time = w.time + 61
        Radar:Tick()
        expect(W.Win.shown).toBe(false)
    end)

    it("aberta pelo usuário fica aberta com a lista vazia", function()
        local Radar = load()
        local W = fakeWindow(Radar.Window)
        W:ToggleShow()
        Radar:Tick()
        expect(W.Win.shown).toBe(true)
        expect(W.EmptyHint.shown).toBe(true)
        expect(W.EmptyHint.text).toBe("No enemies nearby.")
    end)

    it("sem a opção, não abre sozinha", function()
        local Radar, w = load({ settings = { AutoOpen = false } })
        local W = fakeWindow(Radar.Window)
        plate(Radar, w, 1, horde("Grom"))
        expect(W.Win.shown).toBe(false)
    end)

    it("o mouse sobre um nome mostra o pop-up, que acompanha a lista e some ao sair", function()
        local Radar, w, _, env = load()
        local W = fakeWindow(Radar.Window)
        local tip = fakeTooltip(env)
        plate(Radar, w, 1, horde("Grom"))
        W:OnHover(1)
        expect(tip.owner).toBe(W.List.Frm)
        expect(tip.lines[1]).toBe("|cffc69b6dGrom|r")
        -- a linha sob o mouse passa a ser de outro inimigo
        plate(Radar, w, 2, horde("Alvo", { pvp = true }))
        fire(Radar, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
        w.units.nameplate1 = nil
        w.time = w.time + 5
        Radar:Tick()
        expect(tip.lines[1]).toBe("|cffc69b6dAlvo|r")
        W:OnHover(nil)
        expect(tip.lines).toBeNil()
        W:OnHover(9)
        expect(tip.lines).toBeNil()
    end)

    it("o pop-up só aparece com o mouse sobre a lista", function()
        local Radar, w, _, env = load()
        local W = fakeWindow(Radar.Window)
        local tip = fakeTooltip(env)
        plate(Radar, w, 1, horde("Grom"))
        W.List.Frm.over = false
        W:OnHover(1)
        expect(tip.lines).toBeNil()
        -- a varredura seguinte não traz o pop-up de volta longe da lista
        w.time = w.time + 1
        Radar:Tick()
        expect(tip.lines).toBeNil()
        W.List.Frm.over = true
        Radar:Tick()
        expect(tip.lines[1]).toBe("|cffc69b6dGrom|r")
    end)

    it("o pop-up fica à direita do ponteiro, e à esquerda na borda direita da tela", function()
        local Radar, w, _, env = load()
        local W = fakeWindow(Radar.Window)
        local tip = fakeTooltip(env)
        local cursorX = 300
        env.UIParent = { GetEffectiveScale = function() return 2 end, GetWidth = function() return 1000 end }
        env.GetCursorPosition = function() return cursorX * 2, 400 end
        plate(Radar, w, 1, horde("Grom"))
        W:OnHover(1)
        expect(tip.anchor).toBe("ANCHOR_CURSOR_RIGHT")
        expect(tip.x).toBe(W.TIP_GAP)
        cursorX = 1000 - W.TIP_ROOM
        W:OnHover(1)
        expect(tip.anchor).toBe("ANCHOR_CURSOR_LEFT")
        expect(tip.x).toBe(-W.TIP_GAP)
    end)

    it("o pop-up fica com o vigia de dicas do Carbonite", function()
        local Radar, w, _, env = load()
        local W = fakeWindow(Radar.Window)
        fakeTooltip(env)
        plate(Radar, w, 1, horde("Grom"))
        W:OnHover(1)
        expect(env.Nx.TooltipOwner).toBe(W.List.Frm)
    end)

    it("fechar a janela esconde o pop-up", function()
        local Radar, w, _, env = load()
        local W = fakeWindow(Radar.Window)
        local tip = fakeTooltip(env)
        plate(Radar, w, 1, horde("Grom"))
        W:OnHover(1)
        local cleared
        W.List.SetHoverLine = function(_, line) cleared = line == nil end
        W:Close()
        expect(tip.lines).toBeNil()
        expect(cleared).toBe(true)
    end)

    -- Window:Create num mundo falso: guarda o que a janela e a lista receberam.
    local function created()
        local Radar, _, _, env = load()
        local function stub() return setmetatable({}, { __index = function() return function() end end }) end
        local got = { roles = {} }
        local list = { Frm = { CreateFontString = function() return stub() end } }
        function list.ColumnAdd() end
        function list.SetHoverFunc() end
        function list.SetModernRows() got.modernRows = true end
        local win = { Frm = stub(), TitleFStr = { {} }, TopH = 21, HeaderRule = false }
        function win.CreateButtons() end
        function win.UseGameFrame() got.gameFrame = true end
        function win.SetBGAlpha(_, min, max) got.bgAlpha = { min, max } end
        function win.StyleTitleBar() got.styled = true end
        function win.InitLayoutData(_, _, _, _, w, h) got.size = { w, h } end
        function win.Show() end
        function win.Attach(_, frm) got.sized = frm == list.Frm and list.SizeInCombat end
        env.Nx.Window = { Create = function(_, ...) got.create = { ... }; return win end }
        env.Nx.List = { Create = function() return list end,
                        SetCreateFont = function(_, font) got.listFont = font end }
        env.Carbonite.UI = env.Carbonite.UI or {}
        env.Carbonite.UI.Font = { SetRole = function(_, fs, role) got.roles[fs] = role end }
        env.Carbonite.UI.Skin = {
            PaintText = function() end,
            AddHeaderRule = function(_, frame, y) got.rule = { frame, y }; return "rule" end,
        }
        Radar.Window:Create()
        return Radar, win, list, got
    end

    it("a lista ganha tamanho também em combate, quando a janela nasce no primeiro aviso", function()
        local Radar, _, list, got = created()
        expect(Radar.Window.List).toBe(list)
        expect(got.sized).toBe(true)
    end)

    it("translúcida como o Monitor de missões: sem borda e sem moldura do jogo (CA-16)", function()
        local Radar, win, _, got = created()
        -- Sem borda (borderType false): o fundo é o painel do tema, panelBg.
        expect(got.create[1]).toBe("NxRadarList")
        expect(got.create[5]).toBe(1)
        expect(got.create[6]).toBe(false)
        expect(got.gameFrame).toBeNil()
        -- Do transparente à cor do painel com o esmaecer, como o monitor.
        expect(got.bgAlpha[1]).toBe(0)
        expect(got.bgAlpha[2]).toBe(1)
        -- Continua redimensionável, no tamanho padrão.
        expect(win.Sizeable).toBe(true)
        expect(got.size[1]).toBe(Radar.Window.WIDTH)
        expect(got.size[2]).toBe(Radar.Window.HEIGHT)
    end)

    it("cabeçalho do monitor: título no papel title e a linha dourada sob ele (CA-16)", function()
        local _, win, _, got = created()
        expect(got.roles[win.TitleFStr[1]]).toBe("title")
        expect(got.styled).toBe(true)
        expect(got.rule[1]).toBe(win.Frm)
        expect(got.rule[2]).toBe(-win.TopH)
        expect(win.HeaderRule).toBe("rule")
        -- Linhas modernas e a fonte de lista em qualquer tema.
        expect(got.modernRows).toBe(true)
        expect(got.listFont).toBe("Role.list")
    end)

    it("com as placas dos inimigos desligadas, a lista vazia explica o alcance", function()
        local Radar = load({ plates = false })
        local text = Radar.Window:EmptyText(0)
        expect(text).toContain("No enemies nearby.")
        expect(text).toContain("Turn on enemy nameplates")
        expect(Radar.Window:EmptyText(2)).toBeNil()
    end)
end)

describe("radar: ligar e desligar", function()
    it("desligado: solta os eventos, esvazia a lista e fecha a janela", function()
        local Radar, w, settings = load()
        local W = fakeWindow(Radar.Window)
        plate(Radar, w, 1, horde("Grom"))
        settings.Enable = false
        expect(Radar:Apply()).toBe(false)
        expect(next(Radar.Frame.events)).toBeNil()
        expect(names(Radar)).toBe("")
        expect(W.Win.shown).toBe(false)
        w.units.target = horde("Outro")
        fire(Radar, "PLAYER_TARGET_CHANGED")
        expect(names(Radar)).toBe("")
    end)

    it("com o radar desligado nas opções, nada é registrado", function()
        local Radar = load({ settings = { Enable = false } })
        expect(Radar.Running == true).toBe(false)
        expect(Radar.Frame).toBeNil()
    end)

    it("liga sozinho quando o Carbonite entra no mundo", function()
        local Radar, _, _, env = load({ start = false })
        env.Carbonite.Core.EventBus:Fire("CARBONITE_ENABLE")
        expect(Radar.Running).toBe(true)
    end)

    it("os padrões salvos são os do radar", function()
        local Radar = load({ start = false })
        local env = wow.lenientEnv()
        env.Nx = wow.namespace({})
        loader.run(env, "Carbonite/Modules/PlayerCharacter/Defaults.lua")
        expect(env.Nx.Defaults.profile.Radar).toEqual(Radar.DEFAULTS)
    end)
end)

describe("radar: opções e menu", function()
    it("a seção de opções e o item do menu do minimapa estão ligados", function()
        local engine = loader.read("Carbonite/Modules/Options/OptionsEngine.lua")
        expect(engine).toContain('Options:Register("Radar"')
        local menu = loader.read("Carbonite/Modules/Map/MinimapButtonEngine.lua")
        expect(menu).toContain('L["Show Enemy Radar"], self.Menu_OnShowRadar')
        local xml = loader.read("Carbonite/Modules/Modules.xml")
        expect(xml).toContain("Radar\\EnemyRadar.lua")
        expect(xml).toContain("Radar\\RadarWindow.lua")
    end)
end)
