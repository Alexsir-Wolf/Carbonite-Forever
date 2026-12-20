-- Ícones que não mudaram ficam como estão (#246, D3).
-- Carbonite/Modules/Map/Renderer.lua, Carbonite/Modules/Map/MapEngine.lua

local function slice(path, from, to)
    local src = loader.read(path):gsub("\r\n", "\n")
    local s = assert(src:find(from, 1, true), from)
    local e = assert(src:find(to, s + #from, true), to)
    return src:sub(s, e - 1)
end

local function newFrame()
    local f = { shown = false }
    local noop = function() end
    f.texture = setmetatable({}, { __index = function() return noop end })
    function f:Hide() self.shown = false end
    function f:Show() self.shown = true end
    function f:SetFrameLevel() end
    return f
end

-- Mapa de 100 x 100 pixels com o centro em 0,0, um pool de quadros como o do
-- MapEngine e as camadas pedidas. step() imita uma atualização do mapa:
-- ResetIcons (IconPass + 1, pool do começo), produtores que pegam `taken`
-- quadros antes do Render, e o Render.
local function harness()
    local h = { now = 0, layers = {}, classes = {}, cmds = {} }
    local env = wow.lenientEnv()
    env.Carbonite.Modules.Map = {
        Pin = { GetClass = function(name) return h.classes[name] end },
        Layer = { All = function() return h.layers end },
    }
    env.Carbonite.Core.SlashCommands = {
        RegisterDebug = function(_, cmd, fn) h.cmds[cmd] = fn end,
    }
    env.strbyte = string.byte
    env.GetTime = function() return h.now end
    local rgba = function() return 1, 1, 1, 1 end
    env.Nx = {
        db = { profile = { Map = { IconScaleMin = -1, InstanceScale = 16 }, MiniMap = {} } },
        Util_c2rgba = rgba, Util_c2rgb = rgba, prt = function() end,
    }

    local map = {
        MapW = 100, MapH = 100, ScaleDraw = 1, MapPosXDraw = 0, MapPosYDraw = 0, TitleH = 0,
        IconScale = 1, IconNavScale = 1, DungeonLevel = 0, Level = 1, PlyrX = 0, PlyrY = 0,
        MapId = 10, UpdateMapID = 10, RMapId = 10, CurOpts = {}, LOpts = {},
        IconStaticFrms = { Next = 1 }, IconPass = 0, Frm = {},
        Win = { IsSizeMax = function() return false end },
        GetMap = function(self) return self end,
        GetCurrentMapAreaID = function() return 1 end,
        GetCurrentMapDungeonLevel = function() return 0 end,
        IsInstanceMap = function() return false end,
        IsBattleGroundMap = function() return false end,
    }
    h.map = map
    function map:GetIconStatic()
        local frms = self.IconStaticFrms
        local pos = frms.Next
        local f = frms[pos] or newFrame()
        frms[pos] = f
        frms.Next = pos + 1
        h.stamps = h.stamps + 1
        return f
    end
    local function clip(_, f)
        h.clips = h.clips + 1
        f:Show()
        return true
    end
    map.ClipFrameW, map.ClipFrameByMapType, map.ClipFrameZ, map.ClipFrameTL = clip, clip, clip, clip
    function map:RegisterGatherOverlayFrame(f) h.gather[#h.gather + 1] = f end
    function map:GetLineStatic()
        h.lines = h.lines + 1
        return wow.anything()
    end

    loader.run(env, "Carbonite/Modules/Map/Renderer.lua")
    h.Renderer = env.Carbonite.Modules.Map.Renderer

    function h.layer(name, pins, cls)
        cls = cls or {}
        cls.drawMode = cls.drawMode or "WP"
        cls.clipKind = cls.clipKind or "map"
        h.classes[name] = cls
        local layer = { name = name, visible = true, pins = pins }
        h.layers[#h.layers + 1] = layer
        return layer, cls
    end

    function h.step(taken)
        map.IconPass = map.IconPass + 1
        map.IconStaticFrms.Next = 1 + (taken or 0)
        h.stamps, h.clips, h.lines, h.gather = 0, 0, 0, {}
        h.Renderer:Render(map, true)
        return h.stamps
    end

    -- Duas atualizações com a vista parada: a 1ª desenha, a 2ª desenha e
    -- guarda o retrato; da 3ª em diante a camada pode ficar como está.
    function h.settle(taken)
        h.step(taken)
        h.step(taken)
    end
    return h
end

local function pt(x, y)
    return { x = x, y = y, tex = "Interface\\Icons\\INV_Misc_Herb_01" }
end

describe("ícones do mapa que não mudaram", function()
    it("mapa parado e nada mudou: não recoloca os pontos", function()
        local h = harness()
        h.layer("!Ga", { pt(0, 0), pt(10, 10) })
        expect(h.step()).toBe(2)
        expect(h.step()).toBe(2)
        expect(h.step()).toBe(0)
        expect(h.clips).toBe(0)
        expect(h.map.IconStaticFrms.Next).toBe(3)
        expect(h.map.IconStaticFrms[1].shown).toBe(true)
        expect(h.map.IconStaticFrms[2].shown).toBe(true)
        expect(h.step()).toBe(0)
    end)

    it("a vista mexeu: recoloca, e só guarda o retrato quando parar", function()
        local h = harness()
        h.layer("!Ga", { pt(0, 0), pt(10, 10) })
        h.settle()
        h.map.MapPosXDraw = 5
        expect(h.step()).toBe(2)
        h.map.ScaleDraw = 1.5
        expect(h.step()).toBe(2)
        expect(h.step()).toBe(2)
        expect(h.step()).toBe(0)
    end)

    it("outras mudanças da vista também recolocam", function()
        local changes = {
            function(m) m.MapW = 120 end,
            function(m) m.IconScale = 2 end,
            function(m) m.Level = 5 end,
            function(m) m.MapId = 11 end,
            function(m) m.RMapId = 12 end,
            function(m) m.TitleH = 20 end,
            function(m) m.Win.IsSizeMax = function() return true end end,
        }
        for i, change in ipairs(changes) do
            local h = harness()
            h.layer("!Ga", { pt(0, 0) })
            h.settle()
            change(h.map)
            local stamps = h.step()
            expect(i .. ":" .. stamps).toBe(i .. ":1")
        end
    end)

    it("ponto mudado no próprio lugar, ponto novo ou ponto trocado: recoloca", function()
        local h = harness()
        local layer = h.layer("!Ga", { pt(0, 0), pt(10, 10) })
        h.settle()
        layer.pins[1].x = 3
        expect(h.step()).toBe(2)
        h.step()
        layer.pins[2].tip = "Erva"
        expect(h.step()).toBe(2)
        h.step()
        layer.pins[3] = pt(-10, -10)
        expect(h.step()).toBe(3)
        h.step()
        layer.pins[1] = pt(3, 0)
        expect(h.step()).toBe(3)
        expect(h.step()).toBe(0)
    end)

    it("mudança na classe da camada recoloca", function()
        local h = harness()
        local _, cls = h.layer("!Fav2", { pt(0, 0) })
        h.settle()
        cls.alpha = .5
        expect(h.step()).toBe(1)
        cls.alpha = .6
        expect(h.step()).toBe(1)
        expect(h.step()).toBe(0)
    end)

    it("camada anterior mudou de tamanho: a seguinte recoloca", function()
        local h = harness()
        local a = h.layer("!A", { pt(0, 0) })
        h.layer("!B", { pt(5, 5), pt(6, 6) })
        h.settle()
        expect(h.step()).toBe(0)
        a.pins[2] = pt(1, 1)
        expect(h.step()).toBe(4)
    end)

    it("camada anterior que muda sem mudar de tamanho não arrasta a seguinte", function()
        local h = harness()
        h.layer("!A", { pt(0, 0) }, { alphaNear = .5 })
        h.layer("!B", { pt(5, 5), pt(6, 6) })
        h.settle()
        expect(h.step()).toBe(1)
        expect(h.map.IconStaticFrms.Next).toBe(4)
    end)

    it("produtores antes do Render pegaram outro número de quadros: recoloca", function()
        local h = harness()
        h.layer("!Ga", { pt(0, 0), pt(10, 10) })
        h.settle(3)
        expect(h.step(3)).toBe(0)
        expect(h.map.IconStaticFrms.Next).toBe(6)
        expect(h.step(4)).toBe(2)
    end)

    it("uma atualização sem o Render: a seguinte recoloca tudo", function()
        local h = harness()
        h.layer("!Ga", { pt(0, 0), pt(10, 10) })
        h.settle()
        h.map.IconPass = h.map.IconPass + 1
        expect(h.step()).toBe(2)
    end)

    it("camada desligada e religada recoloca", function()
        local h = harness()
        local layer = h.layer("!Ga", { pt(0, 0) })
        h.settle()
        layer.visible = false
        expect(h.step()).toBe(0)
        layer.visible = true
        expect(h.step()).toBe(1)
    end)

    it("coleta pulada continua acima do minimapa com os mesmos quadros", function()
        local h = harness()
        h.layer("!Ga", { pt(0, 0), pt(10, 10) })
        h.step()
        h.step()
        local first = h.gather
        expect(#first).toBe(2)
        expect(h.step()).toBe(0)
        expect(#h.gather).toBe(2)
        expect(h.gather[1]).toBe(first[1])
        expect(h.gather[2]).toBe(first[2])
    end)

    it("ponto que depende do tempo ou da cor em tabela recoloca sempre", function()
        local cases = {
            function(h) h.layer("!A", { pt(0, 0) }, { alphaNear = .5 }) end,
            function(h)
                local p = pt(0, 0)
                p.onStamp = function() end
                h.layer("!A", { p })
            end,
            function(h)
                local p = pt(0, 0)
                p.color = { 1, 0, 0, 1 }
                h.layer("!A", { p })
            end,
        }
        for i, setup in ipairs(cases) do
            local h = harness()
            setup(h)
            h.settle()
            expect(i .. ":" .. h.step()).toBe(i .. ":1")
            expect(i .. ":" .. h.step()).toBe(i .. ":1")
        end
    end)

    it("vista 3D, tela da masmorra ou arrastando: recoloca sempre", function()
        local cases = {
            function(m) m.View3DActive = true end,
            function(m) m.Scrolling = true end,
            function(m)
                m.CurOpts.NXInstanceMaps = true
                m.IsInstanceMap = function() return true end
            end,
        }
        for i, setup in ipairs(cases) do
            local h = harness()
            h.layer("!Ga", { pt(0, 0) })
            setup(h.map)
            h.settle()
            expect(i .. ":" .. h.step()).toBe(i .. ":1")
        end
    end)

    it("caminhos (linhas) são desenhados em toda atualização", function()
        local h = harness()
        h.layer("!Path", { { x = 0, y = 0, x2 = 10, y2 = 10 } }, { drawMode = "LINE" })
        h.layer("!Ga", { pt(0, 0) })
        h.settle()
        expect(h.step()).toBe(0)
        expect(h.lines).toBe(1)
    end)

    it("passado 1 segundo recoloca mesmo sem mudança", function()
        local h = harness()
        h.layer("!Ga", { pt(0, 0) })
        h.settle()
        h.now = .5
        expect(h.step()).toBe(0)
        h.now = 1.1
        expect(h.step()).toBe(1)
        expect(h.step()).toBe(0)
    end)

    it("pool perto do limite de 1500 quadros: recoloca sempre", function()
        local h = harness()
        h.layer("!Ga", { pt(0, 0), pt(10, 10) })
        h.settle(1499)
        expect(h.step(1499)).toBe(2)
    end)

    it("/carb debug mapretain desliga e religa", function()
        local h = harness()
        h.layer("!Ga", { pt(0, 0) })
        expect(type(h.cmds.mapretain)).toBe("function")
        h.cmds.mapretain("")
        h.settle()
        expect(h.step()).toBe(1)
        h.cmds.mapretain("")
        h.settle()
        expect(h.step()).toBe(0)
    end)
end)

describe("contador de atualizações dos ícones", function()
    it("ResetIcons soma o IconPass", function()
        local Nx = { Map = {} }
        local fn = assert(loadstring(slice("Carbonite/Modules/Map/MapEngine.lua",
            "function Nx.Map:ResetIcons()", "\n------\n-- Hide extra icons")))
        setfenv(fn, setmetatable({ Nx = Nx, max = math.max, wipe = function(t)
            for k in pairs(t) do t[k] = nil end
        end }, { __index = _G }))
        fn()
        local map = { ResetIcons = Nx.Map.ResetIcons, BreadcrumbFrms = {}, GatherOverlayFrms = {} }
        for _, pool in ipairs({ "IconFrms", "IconNIFrms", "IconStaticFrms", "LineFrms", "TextFStrs", "IconWQFrms" }) do
            map[pool] = { Next = 1, Used = 0 }
        end
        map:ResetIcons()
        map:ResetIcons()
        expect(map.IconPass).toBe(2)
    end)
end)
