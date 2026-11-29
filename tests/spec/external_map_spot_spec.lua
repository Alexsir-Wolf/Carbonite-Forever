-- ForeverDungeonJournal's Show on Map on Carbonite's map (#298): the spot
-- the journal announces opens Carbonite's map on it, once, without the
-- journal's repeated map openings toggling it closed.

local engine = loader.read("Carbonite/Modules/Map/MapEngine.lua")

local function load(opts)
    opts = opts or {}
    local s = engine:find("local EXTERNAL_SPOT_SECS", 1, true)
    local e = engine:find("local function hookJournal", 1, true)
    local chunk = assert(loadstring(engine:sub(s, e - 1)))
    local clock = { t = 100 }
    local calls = { toggle = {}, target = {}, center = {} }
    local win = { shown = false, max = false }
    function win:IsShown() return self.shown end
    function win:IsSizeMax() return self.max end
    function win:Show() self.shown = true end
    local map = { Win = win }
    function map:MaxSize() calls.max = (calls.max or 0) + 1; win.max = true end
    function map:SetTargetXY(mid, x, y, name) calls.target[#calls.target + 1] = { mid, x, y, name } end
    function map:CenterMap(mid) calls.center[#calls.center + 1] = mid end
    local Nx = { Map = { WMFOnShow = true }, db = { profile = { Map = { MaxOverride = opts.override ~= false } } } }
    local wmf = { alpha = 1 }
    function wmf:SetAlpha(a) self.alpha = a end
    calls.wmf = wmf
    function Nx.Map:GetMap() return map end
    function Nx.Map:ToggleSize(mode)
        calls.toggle[#calls.toggle + 1] = mode or "toggle"
        win.shown = not win.shown
        win.max = win.shown
    end
    local env = setmetatable({
        Nx = Nx,
        GetTime = function() return clock.t end,
        IsAltKeyDown = function() return opts.alt == true end,
        WorldMapFrame = wmf,
        C_Timer = { After = function(_, f)
            if opts.timers then opts.timers[#opts.timers + 1] = f else f() end
        end },
    }, { __index = _G })
    setfenv(chunk, env)
    chunk()
    return Nx, calls, clock, win
end

describe("Ver mapa do ForeverDungeonJournal (#298)", function()
    it("abre o mapa no local, com alvo e centralizado", function()
        local Nx, calls = load()
        Nx.Map:NoteExternalSpot({ mapID = 1434, x = 0.27, y = 0.77, label = "Scooty", questTitle = "E lá vamos nós!" })
        expect(Nx.Map:OpenExternalSpot()).toBe(true)
        expect(calls.toggle[1]).toBe(1)
        expect(calls.target[1][1]).toBe(1434)
        expect(math.abs(calls.target[1][2] - 27) < 1e-9).toBe(true)
        expect(calls.target[1][4]).toBe("E lá vamos nós!")
        expect(calls.center[1]).toBe(1434)
    end)

    it("com a janela pequena aberta (minimapa), maximiza sem fechar", function()
        local Nx, calls, _, win = load()
        win.shown = true
        Nx.Map:NoteExternalSpot({ mapID = 1412, x = 0.5, y = 0.5 })
        expect(Nx.Map:OpenExternalSpot()).toBe(true)
        expect(#calls.toggle).toBe(0)
        expect(calls.max).toBe(1)
        expect(win.shown).toBe(true)
        expect(win.max).toBe(true)
    end)

    it("deixa o mapa do jogo invisível enquanto redireciona e o devolve depois", function()
        local timers = {}
        local Nx, calls = load({ timers = timers })
        Nx.Map:NoteExternalSpot({ mapID = 1412, x = 0.5, y = 0.5 })
        expect(calls.wmf.alpha).toBe(0)
        Nx.Map:OpenExternalSpot()
        expect(calls.wmf.alpha).toBe(0)       -- still while the journal reopens it
        for _, f in ipairs(timers) do f() end
        expect(calls.wmf.alpha).toBe(1)
        expect(#calls.target).toBe(1)
    end)

    it("com o mapa do jogo escolhido (Alt) não esconde o mapa do jogo", function()
        local Nx, calls = load({ alt = true })
        Nx.Map:NoteExternalSpot({ mapID = 1412, x = 0.5, y = 0.5 })
        expect(Nx.Map.BlizzMapFlashHidden).toBe(nil)
        expect(calls.wmf.alpha).toBe(1)
    end)

    it("as reaberturas seguintes não fecham o mapa nem repetem o alvo", function()
        local Nx, calls, clock, win = load()
        Nx.Map:NoteExternalSpot({ mapID = 1434, x = 0.5, y = 0.5 })
        Nx.Map:OpenExternalSpot()
        clock.t = clock.t + 0.5
        expect(Nx.Map:OpenExternalSpot()).toBe(true)
        expect(#calls.toggle).toBe(1)
        expect(#calls.target).toBe(1)
        expect(win.shown).toBe(true)
    end)

    it("sem local recente deixa o comportamento de sempre", function()
        local Nx, calls, clock = load()
        expect(Nx.Map:OpenExternalSpot()).toBe(false)
        Nx.Map:NoteExternalSpot({ mapID = 1434, x = 0.5, y = 0.5 })
        clock.t = clock.t + 5
        expect(Nx.Map:OpenExternalSpot()).toBe(false)
        expect(#calls.toggle).toBe(0)
    end)

    it("ignora local sem mapa ou coordenadas", function()
        local Nx = load()
        Nx.Map:NoteExternalSpot({ mapID = 1434 })
        expect(Nx.Map.ExternalSpot).toBe(nil)
    end)

    it("o redirecionamento do mapa do jogo usa o local antes de alternar", function()
        expect(engine:find("if not Nx%.Map:OpenExternalSpot%(%) then\r?\n%s*Nx%.Map:ToggleSize%(%)")).toBeTruthy()
        expect(engine:find('hooksecurefunc(fdj, "SetWaypointArrow"', 1, true) ~= nil).toBe(true)
    end)
end)
