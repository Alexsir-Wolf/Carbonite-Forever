-- Quadros próprios por camada no desenho do mapa (#339).
-- Carbonite/Modules/Map/Renderer.lua

-- Um quadro que conta as chamadas ao "jogo".
local function fakeFrame(log)
    local function region()
        local r = {}
        setmetatable(r, { __index = function(_, k)
            if not k:match("^[SH]") then return nil end      -- Set*, Show, Hide
            return function() log[#log + 1] = k end
        end })
        return r
    end
    local f = region()
    f.texture, f.NxGlow, f.NxLabel = region(), region(), region()
    return f
end

local function setup(opts)
    opts = opts or {}
    local log = {}
    local env = wow.lenientEnv()
    local cls = { drawMode = "WP", w = 16, h = 16, tex = "Interface\\Icons\\x" }
    local layers = {}
    for _, name in ipairs(opts.layers or { "!GLT" }) do
        layers[name] = { name = name, visible = true, pins = {} }
    end
    env.Carbonite.Modules.Map = {
        Pin = { GetClass = function() return cls end },
        Layer = { All = function() return layers end },
    }
    env.strbyte, env.GetTime, env.select = string.byte, function() return 0 end, select
    local map
    local function clip(m, f, x, y, w, h)
        if x < -50 or x > 50 then f:Hide() return false end
        f:SetPoint("TOPLEFT", x - m.MapPosXDraw, -y)
        f:SetWidth(w)
        f:SetHeight(h)
        f.texture:SetTexCoord(0, 1, 0, 1)
        f:Show()
        return true
    end
    map = {
        MapW = 100, MapH = 100, ScaleDraw = 1, MapPosXDraw = 0, MapPosYDraw = 0,
        IconScale = 1, IconNavScale = 1, DungeonLevel = 0, Level = 1, PlyrX = 0, PlyrY = 0,
        MapId = 10, UpdateMapID = 10, CurOpts = {}, LOpts = {},
        Win = { IsSizeMax = function() return false end },
        GetMap = function(self) return self end,
        GetCurrentMapAreaID = function() return 1 end,
        GetCurrentMapDungeonLevel = function() return 0 end,
        IsInstanceMap = function() return false end,
        IsBattleGroundMap = function() return false end,
        GetIconStatic = function() log[#log + 1] = "pool" return fakeFrame(log) end,
        NewIconFrame = function() return fakeFrame(log) end,
        ClipFrameByMapType = clip,
    }
    env.Nx = { db = { profile = { Map = { IconScaleMin = -1 }, MiniMap = {} } } }
    loader.run(env, "Carbonite/Modules/Map/Renderer.lua")
    local R = env.Carbonite.Modules.Map.Renderer
    return {
        map = map, layers = layers, log = log,
        draw = function()
            for k in pairs(log) do log[k] = nil end
            R:Render(map, true)
            return #log
        end,
        frames = function(name) return map.NxRetained[name or "!GLT"] end,
    }
end

local function count(log, name)
    local n = 0
    for _, k in ipairs(log) do if k == name then n = n + 1 end end
    return n
end

describe("quadros próprios por camada", function()
    it("segundo desenho igual não chama o jogo", function()
        local s = setup()
        for i = 1, 50 do s.layers["!GLT"].pins[i] = { x = i - 25, y = 0 } end
        expect(s.draw() > 0).toBe(true)
        expect(s.draw()).toBe(0)
        expect(#s.map.IconRetainedFrms).toBe(50)
    end)

    it("mapa andando só muda a posição", function()
        local s = setup()
        for i = 1, 10 do s.layers["!GLT"].pins[i] = { x = i, y = 0 } end
        s.draw()
        s.map.MapPosXDraw = 1
        s.draw()
        expect(#s.log).toBe(10)
        expect(count(s.log, "SetPoint")).toBe(10)
    end)

    it("ponto que sai da tela é escondido uma vez", function()
        local s = setup()
        local pins = s.layers["!GLT"].pins
        pins[1], pins[2] = { x = 0, y = 0 }, { x = 10, y = 0 }
        s.draw()
        pins[2] = nil
        s.draw()
        expect(count(s.log, "Hide")).toBe(1)
        expect(s.draw()).toBe(0)
        pins[2] = { x = 10, y = 0 }
        s.draw()
        expect(count(s.log, "Show")).toBe(1)
    end)

    it("camada escondida devolve os quadros", function()
        local s = setup()
        s.layers["!GLT"].pins[1] = { x = 0, y = 0 }
        s.draw()
        s.layers["!GLT"].visible = false
        s.draw()
        expect(count(s.log, "Hide")).toBe(1)
        expect(s.frames().n).toBe(0)
    end)

    it("camada removida também", function()
        local s = setup()
        s.layers["!GLT"].pins[1] = { x = 0, y = 0 }
        s.draw()
        s.layers["!GLT"] = nil
        s.draw()
        expect(count(s.log, "Hide")).toBe(1)
    end)

    it("quadro que o mouse segura só some ao soltar", function()
        local s = setup()
        s.layers["!GLT"].pins[1] = { x = 0, y = 0 }
        s.draw()
        s.map.Scrolling, s.map.ScrollingFrm = true, s.frames()[1]
        s.layers["!GLT"].pins[1] = nil
        s.draw()
        expect(count(s.log, "Hide")).toBe(0)
        s.map.Scrolling = false
        s.draw()
        expect(count(s.log, "Hide")).toBe(1)
    end)

    it("troca de textura e de cor chega ao jogo", function()
        local s = setup()
        local pin = { x = 0, y = 0, tex = "atlas:Mailbox" }
        s.layers["!GLT"].pins[1] = pin
        s.draw()
        expect(count(s.log, "SetAtlas")).toBe(1)
        expect(count(s.log, "SetTexCoord")).toBe(0)
        pin.tex = "Interface\\Icons\\y"
        s.draw()
        expect(count(s.log, "SetTexture")).toBe(1)
        expect(count(s.log, "SetTexCoord")).toBe(1)
        pin.tex = "atlas:Mailbox"
        s.draw()
        expect(count(s.log, "SetAtlas")).toBe(1)
    end)

    it("vista 3D e pontos de coleta usam a reserva comum", function()
        local s = setup({ layers = { "!GLT", "!Ga" } })
        s.layers["!GLT"].pins[1] = { x = 0, y = 0 }
        s.layers["!Ga"].pins[1] = { x = 0, y = 0 }
        s.draw()
        expect(count(s.log, "pool")).toBe(1)
        s.map.View3DActive = true
        s.draw()
        expect(count(s.log, "pool")).toBe(2)
        expect(count(s.log, "Hide")).toBe(1)
    end)
end)
