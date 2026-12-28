-- Radar de inimigos (#383): fora de combate o jogo só mostra a placa dos
-- inimigos com "Sempre mostrar placas de nome" ligado. Sem placa, o radar só
-- via o inimigo ao virar alvo. O radar liga as placas e o alcance enquanto
-- roda e devolve os valores do jogador ao desligar.

local ME = { name = "Eu", faction = "Alliance" }

local function horde(name)
    return { name = name, faction = "Horde", level = 60, class = "Guerreiro", classFile = "WARRIOR", pvp = true }
end

-- Radar e janela num mundo falso. `w.cvars` são as variáveis do jogo (nil =
-- o cliente não tem); `w.combat` é o InCombatLockdown; `w.sets` registra
-- cada SetCVar.
local function load(opts)
    opts = opts or {}
    local w = { units = { player = ME }, time = 100, sets = {}, combat = false, notices = {} }
    w.cvars = opts.cvars or {
        nameplateShowEnemies = "1",
        nameplateShowAll = "0",
        nameplateMaxDistance = "41",
    }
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
        PlaySound = function() end,
        InCombatLockdown = function() return w.combat end,
        C_CVar = {
            GetCVar = function(name) return w.cvars[name] end,
            SetCVar = function(name, value)
                if opts.setFails then error("blocked") end
                w.sets[#w.sets + 1] = name .. "=" .. tostring(value)
                if w.cvars[name] ~= nil then w.cvars[name] = tostring(value) end
                return true
            end,
        },
    })
    local settings = {}
    for k, v in pairs(opts.settings or {}) do settings[k] = v end
    env.Nx = { db = { profile = { Radar = settings } }, Map = { Maps = {} } }
    loader.run(env, "Carbonite/Modules/Radar/EnemyRadar.lua")
    loader.run(env, "Carbonite/Modules/Radar/RadarWindow.lua")
    local Radar = env.Carbonite.Modules.Radar
    if opts.start ~= false then Radar:Apply() end
    return Radar, w, settings, env
end

local function fire(Radar, event, unit)
    Radar.Frame.scripts.OnEvent(Radar.Frame, event, unit)
end

describe("radar: placas dos inimigos fora de combate (#383)", function()
    it("ligado, mostra as placas sempre e sobe o alcance, guardando os valores do jogador", function()
        local _, w, settings = load()
        expect(w.cvars.nameplateShowAll).toBe("1")
        expect(w.cvars.nameplateMaxDistance).toBe("60")
        expect(settings.PlateCVars.nameplateShowAll).toBe("0")
        expect(settings.PlateCVars.nameplateMaxDistance).toBe("41")
    end)

    it("não toca nem guarda o que já está como o radar quer", function()
        local _, w, settings = load()
        expect(settings.PlateCVars.nameplateShowEnemies).toBeNil()
        for _, set in ipairs(w.sets) do
            expect(set:find("nameplateShowEnemies", 1, true)).toBeNil()
        end
    end)

    it("liga as placas dos inimigos quando estão desligadas", function()
        local _, w, settings = load({ cvars = {
            nameplateShowEnemies = "0", nameplateShowAll = "1", nameplateMaxDistance = "60",
        } })
        expect(w.cvars.nameplateShowEnemies).toBe("1")
        expect(settings.PlateCVars.nameplateShowEnemies).toBe("0")
        expect(settings.PlateCVars.nameplateShowAll).toBeNil()
    end)

    it("só sobe o alcance, nunca baixa", function()
        local _, w, settings = load({ cvars = {
            nameplateShowEnemies = "1", nameplateShowAll = "1", nameplateMaxDistance = "80",
        } })
        expect(w.cvars.nameplateMaxDistance).toBe("80")
        expect(settings.PlateCVars == nil or settings.PlateCVars.nameplateMaxDistance == nil).toBe(true)
    end)

    it("sobe também o alcance das placas de jogadores, quando o cliente tem", function()
        local _, w = load({ cvars = {
            nameplateShowEnemies = "1", nameplateShowAll = "0",
            nameplateMaxDistance = "41", nameplatePlayerMaxDistance = "41",
        } })
        expect(w.cvars.nameplatePlayerMaxDistance).toBe("60")
    end)

    it("ignora a variável que o cliente não tem", function()
        local _, w = load()
        for _, set in ipairs(w.sets) do
            expect(set:find("nameplatePlayerMaxDistance", 1, true)).toBeNil()
        end
    end)

    it("desligar o radar devolve os valores do jogador", function()
        local Radar, w, settings = load()
        Radar:SetEnabled(false)
        expect(w.cvars.nameplateShowAll).toBe("0")
        expect(w.cvars.nameplateMaxDistance).toBe("41")
        expect(next(settings.PlateCVars or {})).toBeNil()
    end)

    it("desligar a opção devolve os valores, com o radar ainda ligado", function()
        local Radar, w, settings = load()
        settings.ShowPlates = false
        Radar:Apply()
        expect(Radar.Running).toBe(true)
        expect(w.cvars.nameplateShowAll).toBe("0")
        expect(next(settings.PlateCVars or {})).toBeNil()
    end)

    it("com a opção desligada desde o começo, não mexe em nada", function()
        local _, w = load({ settings = { ShowPlates = false } })
        expect(#w.sets).toBe(0)
        expect(w.cvars.nameplateShowAll).toBe("0")
    end)

    it("em combate espera o fim do combate para mudar", function()
        local Radar, w = load({ start = false })
        w.combat = true
        Radar:Apply()
        expect(#w.sets).toBe(0)
        w.combat = false
        fire(Radar, "PLAYER_REGEN_ENABLED")
        expect(w.cvars.nameplateShowAll).toBe("1")
    end)

    it("desligado em combate, devolve os valores no fim do combate", function()
        local Radar, w, settings = load()
        w.combat = true
        Radar:SetEnabled(false)
        expect(w.cvars.nameplateShowAll).toBe("1")
        w.combat = false
        fire(Radar, "PLAYER_REGEN_ENABLED")
        expect(w.cvars.nameplateShowAll).toBe("0")
        expect(next(settings.PlateCVars or {})).toBeNil()
    end)

    it("num login seguinte guarda o original da primeira vez", function()
        -- O jogador desligou "sempre mostrar" de novo com o radar ligado.
        local _, w, settings = load({
            cvars = { nameplateShowEnemies = "1", nameplateShowAll = "0", nameplateMaxDistance = "60" },
            settings = { PlateCVars = { nameplateShowAll = "0", nameplateMaxDistance = "41" } },
        })
        expect(w.cvars.nameplateShowAll).toBe("1")
        expect(settings.PlateCVars.nameplateShowAll).toBe("0")
        expect(settings.PlateCVars.nameplateMaxDistance).toBe("41")
    end)

    it("erro do jogo ao mudar a variável não quebra o radar", function()
        local Radar, w = load({ setFails = true })
        expect(Radar.Running).toBe(true)
        w.units.nameplate1 = horde("Grom")
        fire(Radar, "NAME_PLATE_UNIT_ADDED", "nameplate1")
        expect(Radar.Active.Grom ~= nil).toBe(true)
    end)

    it("sem a API de variáveis do jogo, o radar segue funcionando", function()
        local Radar, _, _, env = load({ start = false })
        env.C_CVar = nil
        Radar:Apply()
        expect(Radar.Running).toBe(true)
    end)
end)

describe("radar: inimigos sem PvP usam a placa de aliado (#392)", function()
    -- Jogador da outra facção com PvP desligado não pode ser atacado: o jogo
    -- dá a ele a placa de jogador aliado, que vem desligada. Sem ela, o radar
    -- só o via depois do clique.
    local function cvars(extra)
        local t = {
            nameplateShowEnemies = "1", nameplateShowAll = "1", nameplateMaxDistance = "60",
            nameplateShowFriendlyPlayers = "0", nameplateShowOnlyNameForFriendlyPlayerUnits = "0",
        }
        for k, v in pairs(extra or {}) do t[k] = v end
        return t
    end

    it("liga as placas de aliados só com o nome, guardando os valores do jogador", function()
        local _, w, settings = load({ cvars = cvars() })
        expect(w.cvars.nameplateShowFriendlyPlayers).toBe("1")
        expect(w.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits).toBe("1")
        expect(settings.PlateCVars.nameplateShowFriendlyPlayers).toBe("0")
        expect(settings.PlateCVars.nameplateShowOnlyNameForFriendlyPlayerUnits).toBe("0")
    end)

    it("quem já usa as placas de aliados completas mantém o estilo", function()
        local _, w, settings = load({ cvars = cvars({ nameplateShowFriendlyPlayers = "1" }) })
        expect(w.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits).toBe("0")
        expect(#w.sets).toBe(0)
        expect(settings.PlateCVars).toBeNil()
    end)

    it("desligar o radar devolve as placas de aliados", function()
        local Radar, w, settings = load({ cvars = cvars() })
        Radar:SetEnabled(false)
        expect(w.cvars.nameplateShowFriendlyPlayers).toBe("0")
        expect(w.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits).toBe("0")
        expect(settings.PlateCVars).toBeNil()
    end)

    it("desligar a opção das placas devolve as placas de aliados", function()
        local Radar, w, settings = load({ cvars = cvars() })
        settings.ShowPlates = false
        Radar:Apply()
        expect(w.cvars.nameplateShowFriendlyPlayers).toBe("0")
        expect(settings.PlateCVars).toBeNil()
    end)

    it("com Mostrar inimigos sem PvP desligado, não mexe nas placas de aliados", function()
        local _, w = load({ cvars = cvars({ nameplateShowAll = "0" }), settings = { ShowNoPvP = false } })
        expect(w.cvars.nameplateShowFriendlyPlayers).toBe("0")
        expect(w.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits).toBe("0")
        expect(w.cvars.nameplateShowAll).toBe("1")
    end)

    it("desligar Mostrar inimigos sem PvP devolve só as placas de aliados", function()
        local Radar, w, settings = load({ cvars = cvars({ nameplateShowAll = "0" }) })
        settings.ShowNoPvP = false
        Radar:Apply()
        expect(w.cvars.nameplateShowFriendlyPlayers).toBe("0")
        expect(w.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits).toBe("0")
        expect(w.cvars.nameplateShowAll).toBe("1")
        expect(settings.PlateCVars.nameplateShowFriendlyPlayers).toBeNil()
        expect(settings.PlateCVars.nameplateShowOnlyNameForFriendlyPlayerUnits).toBeNil()
        expect(settings.PlateCVars.nameplateShowAll).toBe("0")
    end)

    it("religar Mostrar inimigos sem PvP liga as placas de aliados de novo", function()
        local Radar, w, settings = load({ cvars = cvars(), settings = { ShowNoPvP = false } })
        settings.ShowNoPvP = true
        Radar:Apply()
        expect(w.cvars.nameplateShowFriendlyPlayers).toBe("1")
        expect(w.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits).toBe("1")
    end)

    it("num login seguinte não troca o original guardado das placas de aliados", function()
        local _, w, settings = load({
            cvars = cvars({ nameplateShowFriendlyPlayers = "1", nameplateShowOnlyNameForFriendlyPlayerUnits = "1" }),
            settings = { PlateCVars = {
                nameplateShowFriendlyPlayers = "0", nameplateShowOnlyNameForFriendlyPlayerUnits = "0",
            } },
        })
        expect(#w.sets).toBe(0)
        expect(settings.PlateCVars.nameplateShowFriendlyPlayers).toBe("0")
        expect(settings.PlateCVars.nameplateShowOnlyNameForFriendlyPlayerUnits).toBe("0")
    end)

    it("em combate, a troca das placas de aliados espera o fim do combate", function()
        local Radar, w, settings = load({ cvars = cvars() })
        w.combat = true
        settings.ShowNoPvP = false
        Radar:Apply()
        expect(w.cvars.nameplateShowFriendlyPlayers).toBe("1")
        w.combat = false
        fire(Radar, "PLAYER_REGEN_ENABLED")
        expect(w.cvars.nameplateShowFriendlyPlayers).toBe("0")
    end)

    it("o Horda sem PvP que surge na placa de aliado entra na lista e alerta", function()
        local Radar, w = load({ cvars = cvars() })
        local grom = horde("Grom")
        grom.pvp = false
        w.units.nameplate3 = grom
        fire(Radar, "NAME_PLATE_UNIT_ADDED", "nameplate3")
        expect(Radar.Active.Grom ~= nil).toBe(true)
        expect(Radar.Active.Grom.PvP).toBe(false)
        expect(#w.notices).toBe(1)
        expect(w.notices[1]).toContain("PvP off")
    end)

    it("o aliado na placa de aliado não entra na lista", function()
        local Radar, w = load({ cvars = cvars() })
        w.units.nameplate4 = { name = "Anduin", faction = "Alliance", level = 60 }
        fire(Radar, "NAME_PLATE_UNIT_ADDED", "nameplate4")
        expect(next(Radar.Active)).toBeNil()
        expect(#w.notices).toBe(0)
    end)
end)

describe("radar: dica da lista vazia (#383)", function()
    it("placas só em combate: explica que o radar só vê o alvo e o mouse", function()
        local Radar, w = load({ settings = { ShowPlates = false } })
        expect(w.cvars.nameplateShowAll).toBe("0")
        local text = Radar.Window:EmptyText(0)
        expect(text).toContain("No enemies nearby.")
        expect(text).toContain("only in combat")
    end)

    it("placas sempre visíveis: só diz que não há inimigos", function()
        local Radar = load()
        expect(Radar.Window:EmptyText(0)).toBe("No enemies nearby.")
    end)
end)

describe("radar: opção das placas (#383)", function()
    local src = loader.read("Carbonite/Modules/Options/OptionsEngine.lua")
    local defaults = loader.read("Carbonite/Modules/PlayerCharacter/Defaults.lua")

    it("a página do radar tem a opção, que aplica na hora", function()
        expect(src:find('radarToggle%([%d.]+, "ShowPlates"') ~= nil).toBe(true)
        expect(src:find('key == "ShowPlates"', 1, true) ~= nil).toBe(true)
    end)

    it("vem ligada por padrão", function()
        expect(defaults:find("ShowPlates = true", 1, true) ~= nil).toBe(true)
    end)

    it("mudar Mostrar inimigos sem PvP aplica na hora (#392)", function()
        expect(src:find('key == "ShowNoPvP"', 1, true) ~= nil).toBe(true)
    end)

    it("a dica da opção das placas fala das placas de aliados (#392)", function()
        for _, path in ipairs({ "Carbonite/Locales/enUS/Main.lua", "Carbonite/Locales/ptBR/Main.lua" }) do
            expect(loader.read(path):find("friendly player nameplates", 1, true) ~= nil).toBe(true)
        end
        expect(src:find("friendly player nameplates", 1, true) ~= nil).toBe(true)
    end)
end)
