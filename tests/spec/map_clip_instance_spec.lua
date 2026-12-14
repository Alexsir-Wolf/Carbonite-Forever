-- A pergunta "o mapa é de masmorra?" sai do laço de pontos (#339).
-- Carbonite/Modules/Map/Renderer.lua, Carbonite/Modules/Map/MapEngine.lua

local function render(pinCount, opts)
    opts = opts or {}
    local asked, flat, viaType = 0, 0, 0
    local env = wow.lenientEnv()
    local cls = { drawMode = "WP", w = 16, h = 16, tex = "Interface\\Icons\\x", clipKind = opts.clipKind }
    local layer = { name = "!GLT", visible = true, pins = {} }
    for i = 1, pinCount do layer.pins[i] = { x = (i % 40) - 20, y = 0 } end
    env.Carbonite.Modules.Map = {
        Pin = { GetClass = function() return cls end },
        Layer = { All = function() return { layer } end },
    }
    env.strbyte, env.GetTime, env.select = string.byte, function() return 0 end, select
    local function plain(m, f) flat = flat + 1 f:Hide() return false end
    local map = {
        MapW = 100, MapH = 100, ScaleDraw = 1, MapPosXDraw = 0, MapPosYDraw = 0,
        IconScale = 1, IconNavScale = 1, DungeonLevel = 0, Level = 1, PlyrX = 0, PlyrY = 0,
        MapId = 10, UpdateMapID = 10, CurOpts = { NXInstanceMaps = opts.instanceMaps }, LOpts = {},
        Win = { IsSizeMax = function() return false end },
        GetMap = function(self) return self end,
        GetCurrentMapAreaID = function() return 1 end,
        GetCurrentMapDungeonLevel = function() return 0 end,
        IsInstanceMap = function() asked = asked + 1 return opts.instance or false end,
        IsBattleGroundMap = function() return false end,
        GetIconStatic = function() return wow.frame() end,
        ClipFrameW = plain,
        ClipFrameWChopFlat = plain,
    }
    -- Como as versões reais: perguntam a cada ponto.
    function map:ClipFrameByMapType(f)
        viaType = viaType + 1
        if self:IsInstanceMap(1) and self.CurOpts.NXInstanceMaps then return false end
        return self:ClipFrameW(f)
    end
    map.ClipFrameWChop = map.ClipFrameByMapType
    env.Nx = { db = { profile = { Map = { IconScaleMin = -1, InstanceScale = 16 }, MiniMap = {} } }, Map = { RMapId = 10 } }
    loader.run(env, "Carbonite/Modules/Map/Renderer.lua")
    env.Carbonite.Modules.Map.Renderer:Render(map, true)
    return asked, flat, viaType
end

describe("recorte dos ícones fora de masmorra", function()
    it("a pergunta não cresce com o número de pontos", function()
        local few = render(10)
        local many = render(400)
        expect(many).toBe(few)
    end)

    it("usa o recorte direto, sem passar pela checagem", function()
        local _, flat, viaType = render(30)
        expect(viaType).toBe(0)
        expect(flat).toBe(30)
        _, flat, viaType = render(30, { clipKind = "chop" })
        expect(viaType).toBe(0)
        expect(flat).toBe(30)
    end)

    it("com a planta da masmorra ligada, o caminho antigo continua", function()
        local _, _, viaType = render(30, { instance = true, instanceMaps = true })
        expect(viaType).toBe(30)
    end)
end)

describe("ClipFrameWChop", function()
    local src = loader.read("Carbonite/Modules/Map/MapEngine.lua"):gsub("\r\n", "\n")
    local s = assert(src:find("function Nx.Map:ClipFrameWChop (", 1, true))
    local e = assert(src:find("\n--------\n-- Clip minimap frame", s, true))

    local function load(instance)
        local Nx = { Map = { RMapId = 10 }, db = { profile = { Map = {} } } }
        local fn = assert(loadstring(src:sub(s, e)))
        setfenv(fn, setmetatable({ Nx = Nx }, { __index = _G }))
        fn()
        local map = setmetatable({
            MapW = 100, MapH = 100, ScaleDraw = 1, MapPosXDraw = 0, MapPosYDraw = 0, TitleH = 0,
            CurOpts = { NXInstanceMaps = true },
            UsesInstanceCanvas = function() return instance end,
            ClipFrameMF = function() return "MF" end,
        }, { __index = Nx.Map })
        local frm = wow.frame()
        frm.texture = wow.frame()
        return map, frm
    end

    it("fora de masmorra recorta como antes", function()
        local map, frm = load(false)
        expect(map:ClipFrameWChop(frm, 0, 0, 10, 10)).toBe(true)
        expect(map:ClipFrameWChopFlat(frm, 0, 0, 10, 10)).toBe(true)
        expect(map:ClipFrameWChop(frm, 500, 0, 10, 10)).toBe(false)
    end)

    it("na planta da masmorra vai para o recorte dela", function()
        local map, frm = load(true)
        expect(map:ClipFrameWChop(frm, 0, 0, 10, 10)).toBe("MF")
    end)
end)

describe("Nx.Map:UsesInstanceCanvas", function()
    local src = loader.read("Carbonite/Modules/Map/MapEngine.lua"):gsub("\r\n", "\n")
    local s = assert(src:find("function Nx.Map:UsesInstanceCanvas()", 1, true))
    local e = assert(src:find("function Nx.Map:ClipFrameByMapType", s, true))

    local function load()
        local Nx = { Map = { RMapId = 10 } }
        local fn = assert(loadstring(src:sub(s, e - 1)))
        setfenv(fn, setmetatable({ Nx = Nx }, { __index = _G }))
        fn()
        local asked = 0
        local map = setmetatable({
            Tick = 1, CurOpts = { NXInstanceMaps = true },
            IsInstanceMap = function(_, id) asked = asked + 1 return id == 10 end,
            IsBattleGroundMap = function() return false end,
        }, { __index = Nx.Map })
        return map, Nx, function() return asked end
    end

    it("pergunta ao jogo uma vez por atualização do mapa", function()
        local map, _, asked = load()
        for _ = 1, 500 do expect(map:UsesInstanceCanvas()).toBe(true) end
        expect(asked()).toBe(1)
        map.Tick = 2
        expect(map:UsesInstanceCanvas()).toBe(true)
        expect(asked()).toBe(2)
    end)

    it("pergunta de novo quando o mapa ou a opção muda", function()
        local map, Nx, asked = load()
        map:UsesInstanceCanvas()
        Nx.Map.RMapId = 20
        expect(map:UsesInstanceCanvas()).toBe(false)
        expect(asked()).toBe(2)
        map.CurOpts.NXInstanceMaps = false
        Nx.Map.RMapId = 10
        expect(map:UsesInstanceCanvas()).toBe(false)
        expect(asked()).toBe(2)
    end)
end)
