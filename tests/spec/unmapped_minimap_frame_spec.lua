-- Minimapa ao vivo sobre a planta (#346): lugar, anel e máscara.
-- Carbonite/Modules/Map/UnmappedInstance.lua, MapEngine.lua

local function tex()
    return setmetatable({}, { __index = function(_, k)
        return function(self, ...)
            if k == "SetSize" then self.size = ... end
            if k == "SetVertexColor" then self.color = { ... } end
        end
    end })
end

local function richFrame(name)
    local f = wow.frame(name)
    local mt = getmetatable(f)
    local base = mt.__index
    mt.__index = function(t, k)
        if k == "CreateTexture" then
            return function() return tex() end
        elseif k == "SetPoint" then
            return function(self, ...) self.point = { ... } end
        end
        return base(t, k)
    end
    return f
end

local function minimap(width)
    return {
        GetWidth = function() return width end,
        GetEffectiveScale = function() return 1 end,
        GetFrameStrata = function() return "HIGH" end,
        GetFrameLevel = function() return 5 end,
    }
end

local function load(opts)
    local env = wow.env()
    env.CreateFrame = function(_, name) return richFrame(name) end
    env.Carbonite.UI = { Skin = { GetToken = function(_, name)
        if name == "sectionEdge" then return .55, .42, .2, 1 end
        return .1, .08, .05, .95
    end } }
    env.Nx = {
        Map = {},
        db = { profile = { MiniMap = {} } },
        DungeonChart = { IsActive = function() return opts.chart end, Frame = richFrame() },
        DungeonGuide = {
            PanelWidth = function() return 200 end,
            UpdatePanel = function(self, _, w)
                self.PanelMinimap = w > 0 and { size = 150, x = 600, y = 80 } or nil
            end,
        },
    }
    loader.run(env, "Carbonite/Modules/Map/UnmappedInstance.lua")
    local map = setmetatable({
        MapW = 600, MapH = 400, PadX = 0, TitleH = 0,
        Frm = richFrame(), MMFrm = minimap(opts.mmWidth or 140),
        Win = { IsSizeMax = function() return opts.max end },
        IsUnmappedInstance = function() return opts.unmapped ~= false end,
    }, { __index = env.Nx.Map })
    map:UpdateUnmappedInstanceView()
    return map
end

describe("UnmappedInstance: lugar do minimapa", function()
    it("na janela acoplada com a planta, vai para o canto", function()
        expect(load({ chart = true }).UInstMMPlace).toBe("corner")
    end)

    it("no M com a planta, vai para o painel", function()
        expect(load({ chart = true, max = true }).UInstMMPlace).toBe("panel")
    end)

    it("sem a planta, fica sozinho; fora da masmorra, nenhum", function()
        expect(load({ chart = false }).UInstMMPlace).toBe("full")
        expect(load({ chart = true, unmapped = false }).UInstMMPlace).toBeNil()
    end)

    it("no canto, fica afastado da moldura e da barra", function()
        local map = load({ chart = true })
        local size, x, y = map:GetUnmappedInstanceMinimapBox()
        expect(x).toBe(22)
        expect(y + size + 22).toBe(400)
    end)
end)

describe("UnmappedInstance: anel do minimapa redondo", function()
    it("aparece só no canto, preso ao minimapa", function()
        local map = load({ chart = true })
        local ring = map.UInstRingFrm
        expect(ring.shown).toBe(true)
        expect(ring.point[2]).toBe(map.MMFrm)
        expect(ring.Discs[1].size).toBe(140 + 22)
        expect(ring.Discs[4].size).toBe(140 + 4)
        expect(ring.Discs[2].color[1]).toBe(.55)
    end)

    it("some no M e sem a planta", function()
        expect(load({ chart = true, max = true }).UInstRingFrm).toBeNil()
        local map = load({ chart = true })
        map.Win.IsSizeMax = function() return true end
        map:UpdateUnmappedInstanceView()
        expect(map.UInstRingFrm.shown).toBe(false)
    end)

    it("some com o minimapa recolhido", function()
        local map = load({ chart = true, mmWidth = 2 })
        expect(map.UInstRingFrm.shown).toBe(false)
    end)
end)

describe("Nx.Map:MinimapUpdateMask", function()
    local src = loader.read("Carbonite/Modules/Map/MapEngine.lua"):gsub("\r\n", "\n")
    local s = assert(src:find("function Nx.Map:MinimapUpdateMask (", 1, true))
    local e = assert(src:find("\nend\n", s, true))

    local function mask(square, ...)
        local Nx = { Map = {}, db = { profile = { MiniMap = { DockSquare = square } } } }
        local fn = assert(loadstring(src:sub(s, e + 4)))
        setfenv(fn, setmetatable({ Nx = Nx, MINIMAP_ROUND_MASK = "Round", MINIMAP_CLEAR_MASK = "Clear" }, { __index = _G }))
        fn()
        local got
        local map = setmetatable({
            MMFrm = { SetMaskTexture = function(_, name) got = name end },
            MinimapShouldUseBlizzardPlayerArrow = function() return false end,
        }, { __index = Nx.Map })
        map:MinimapUpdateMask("DockSquare", ...)
        return got
    end

    it("redondo à força, mesmo com a opção de acoplado quadrado", function()
        expect(mask(true, false, nil, true)).toBe("Round")
    end)

    it("quadrado à força, mesmo com a opção redonda", function()
        expect(mask(false, true)).toBe("Interface\\Buttons\\White8x8")
    end)

    it("sem forçar, segue a opção", function()
        expect(mask(true)).toBe("Interface\\Buttons\\White8x8")
        expect(mask(false)).toBe("Round")
    end)
end)

describe("UnmappedInstance: minimapa preso no canto de baixo (#346)", function()
    local function box(barLeft, inStrip)
        local env = wow.env()
        env.Nx = { Map = {} }
        loader.run(env, "Carbonite/Modules/Map/UnmappedInstance.lua")
        local bar = {
            GetHeight = function() return 22 end, IsShown = function() return true end,
            GetLeft = function() return 100 + barLeft end, GetEffectiveScale = function() return 1 end,
        }
        local map = setmetatable({
            MapW = 1000, MapH = 600, UInstChartFrm = {}, ToolBar = { Frm = bar }, ToolBarInStrip = inStrip,
            Frm = { GetLeft = function() return 100 end, GetEffectiveScale = function() return 1 end },
        }, { __index = env.Nx.Map })
        return map:GetUnmappedInstanceMinimapBox()
    end

    it("desce até o canto quando os botões, à direita, deixam espaço", function()
        local size, x, y = box(700)
        expect(x).toBe(22)
        expect(y).toBe(600 - size - 22)
    end)

    it("fica acima da barra quando encostaria nos botões", function()
        local size, _, y = box(150)
        expect(y).toBe(600 - (22 + 2) - size - 22)  -- band: bar height + 2
    end)

    it("com as ferramentas na faixa da janela, desce até o canto", function()
        local size, _, y = box(0, true)
        expect(y).toBe(600 - size - 22)
    end)
end)
