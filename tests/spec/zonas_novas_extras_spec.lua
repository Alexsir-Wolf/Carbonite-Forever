-- Gilneas no mapa do continente, área de clique e Guia das zonas novas do Forever (#252)

local function locale()
    return { GetLocale = function()
        return setmetatable({}, { __index = function(_, k) return k end })
    end }
end

local function near(a, b, eps)
    return math.abs(a - b) <= (eps or 1e-3)
end

-------------------------------------------------------------------------------
-- Arte extra (Gilneas)
-------------------------------------------------------------------------------

-- Region that records what the module does to it.
local function region(kind)
    local r = { kind = kind, shown = true, masks = {}, points = {} }
    function r:SetTexture(path, wrapH, wrapV) self.path, self.wrapH, self.wrapV = path, wrapH, wrapV end
    function r:SetPoint(p, rel, rp, x, y) self.points = { p, rel, rp, x, y } end
    function r:ClearAllPoints() self.points = {} end
    function r:SetSize(w, h) self.w, self.h = w, h end
    function r:SetTexCoord(a, b, c, d) self.tc = { a, b, c, d } end
    function r:AddMaskTexture(m) self.masks[#self.masks + 1] = m end
    function r:SetSnapToPixelGrid() end
    function r:SetTexelSnappingBias() end
    function r:Show() self.shown = true end
    function r:Hide() self.shown = false end
    function r:IsShown() return self.shown end
    return r
end

local function holderFrame(parent, noMask)
    local f = region("frame")
    f.parent, f.textures, f.maskTextures = parent, {}, {}
    function f:SetAllPoints(target) self.allPoints = target end
    function f:SetFrameLevel(l) self.level = l end
    function f:EnableMouse() end
    function f:CreateTexture()
        local t = region("texture")
        self.textures[#self.textures + 1] = t
        return t
    end
    if not noMask then
        function f:CreateMaskTexture()
            local m = region("mask")
            self.maskTextures[#self.maskTextures + 1] = m
            return m
        end
    end
    return f
end

local function artEnv(opts)
    opts = opts or {}
    local env = wow.lenientEnv()
    env.Nx = {}
    env.created = {}
    env.CreateFrame = function(_, _, parent)
        local f = holderFrame(parent, opts.noMask)
        env.created[#env.created + 1] = f
        return f
    end
    env.C_AddOns = { IsAddOnLoaded = function(name) return opts.loaded ~= false and name == "MapUtils" end }
    loader.run(env, "Carbonite/Data/camelot/MapData/ExtraArt.lua")
    loader.run(env, "Carbonite/Modules/Map/ExtraArt.lua")
    return env, env.Carbonite.Modules.Map.ExtraArt
end

-- Map looking at Gilneas: scale 1, window 1000 x 700, title 20.
local function fakeMap(cx, cy)
    local map = {
        Frm = region("mapframe"),
        MapInfo = { [2] = { X = 2000, Y = -200 } },
        ScaleDraw = 1, MapW = 1000, MapH = 700, TitleH = 20,
        MapPosXDraw = cx or 1626.667, MapPosYDraw = cy or 116.458,
    }
    function map:GetWorldContinentInfo(cont)
        local info = self.MapInfo[cont]
        return "cont", info.X, info.Y
    end
    return map
end

describe("arte extra: Gilneas no mapa do continente", function()
    it("traz a região de Gilneas do MapUtils no Reinos do Leste", function()
        local env = artEnv()
        local art = env.Nx.MapExtraArt[1]
        expect(art.cont).toBe(2)
        expect(art.addon).toBe("MapUtils")
        expect(#art.files).toBe(12)
        expect(art.layerWidth).toBe(1002)
        expect(art.layerHeight).toBe(668)
        expect(art.mask:find("gilneas_mask", 1, true) ~= nil).toBe(true)
    end)

    it("converte as jardas do mundo para o mundo do Carbonite, ao sul de Silverpine", function()
        local env, A = artEnv()
        local x, y, w, h = A:Rect(fakeMap(), env.Nx.MapExtraArt[1])
        expect(near(x, 1312.084)).toBe(true)
        expect(near(y, -93.3334)).toBe(true)
        expect(near(w, 629.166)).toBe(true)
        expect(near(h, 419.5834)).toBe(true)
    end)

    it("desenha as 12 peças com a máscara, no nível pedido", function()
        local env, A = artEnv()
        local map = fakeMap()
        A:Move(map, 7)
        local holder = env.created[1]
        expect(#env.created).toBe(1)
        expect(holder.parent).toBe(map.Frm)
        expect(holder.allPoints).toBe(map.Frm)
        expect(holder.level).toBe(7)
        expect(holder.shown).toBe(true)
        expect(#holder.textures).toBe(12)
        local mask = holder.maskTextures[1]
        expect(mask.path:find("gilneas_mask", 1, true) ~= nil).toBe(true)
        expect(mask.wrapH).toBe("CLAMPTOBLACKADDITIVE")
        for i = 1, 12 do
            local t = holder.textures[i]
            expect(t.masks[1]).toBe(mask)
            expect(t.path:find("MapUtils\\media\\gilneas\\", 1, true) ~= nil).toBe(true)
            expect(t.shown).toBe(true)
        end
    end)

    it("posiciona a máscara na região inteira e as peças na grade de 256", function()
        local env, A = artEnv()
        local map = fakeMap()
        A:Move(map, 7)
        local holder = env.created[1]
        -- Region centred: left = 1312.084 - 1626.667 + 500, top = -93.333 - 116.458 + 350.
        local left, top = 185.417, 140.209
        local mask = holder.maskTextures[1]
        expect(near(mask.points[4], left)).toBe(true)
        expect(near(mask.points[5], -top - 20)).toBe(true)
        expect(near(mask.w, 629.166)).toBe(true)
        expect(near(mask.h, 419.5834)).toBe(true)
        local bw = 629.166 * 256 / 1002
        local bh = 419.5834 * 256 / 668
        local first = holder.textures[1]
        expect(near(first.points[4], left)).toBe(true)
        expect(near(first.w, bw)).toBe(true)
        expect(first.tc[1]).toBe(0)
        expect(first.tc[2]).toBe(1)
        -- Column 4 holds 1002 - 768 = 234 pixels; row 3 holds 668 - 512 = 156.
        local last = holder.textures[12]
        expect(near(last.points[4], left + 3 * bw)).toBe(true)
        expect(near(last.points[5], -(top + 2 * bh) - 20)).toBe(true)
        expect(near(last.w, bw * 234 / 256)).toBe(true)
        expect(near(last.h, bh * 156 / 256)).toBe(true)
        expect(near(last.tc[2], 234 / 256)).toBe(true)
        expect(near(last.tc[4], 156 / 256)).toBe(true)
    end)

    it("corta as peças na borda da janela", function()
        local env, A = artEnv()
        -- Region's left edge 100 units left of the window.
        local map = fakeMap(1312.084 + 100 + 500, 116.458)
        A:Move(map, 7)
        local first = env.created[1].textures[1]
        local bw = 629.166 * 256 / 1002
        expect(near(first.points[4], 0)).toBe(true)
        expect(near(first.w, bw - 100)).toBe(true)
        expect(near(first.tc[1], 100 / bw)).toBe(true)
    end)

    it("esconde a peça que fica toda fora da janela", function()
        local env, A = artEnv()
        local map = fakeMap(1312.084 + 300 + 500, 116.458)
        A:Move(map, 7)
        expect(env.created[1].textures[1].shown).toBe(false)
        expect(env.created[1].textures[4].shown).toBe(true)
    end)

    it("esconde tudo quando Gilneas está fora da janela", function()
        local env, A = artEnv()
        local map = fakeMap()
        A:Move(map, 7)
        map.MapPosXDraw = 9000
        A:Move(map, 7)
        expect(env.created[1].shown).toBe(false)
    end)

    it("sem o MapUtils não cria nem mostra nada", function()
        local env, A = artEnv({ loaded = false })
        A:Move(fakeMap(), 7)
        expect(#env.created).toBe(0)
    end)

    it("sem máscara no cliente não desenha (evita o retângulo de fundo)", function()
        local env, A = artEnv({ noMask = true })
        A:Move(fakeMap(), 7)
        local holder = env.created[1]
        expect(holder == nil or holder.shown == false).toBe(true)
        expect(holder == nil or #holder.textures == 0).toBe(true)
    end)

    it("Hide esconde a arte já desenhada", function()
        local env, A = artEnv()
        local map = fakeMap()
        A:Move(map, 7)
        A:Hide(map)
        expect(env.created[1].shown).toBe(false)
    end)

    it("cria uma camada por mapa (mapa grande e minimapa)", function()
        local env, A = artEnv()
        local a, b = fakeMap(), fakeMap()
        A:Move(a, 7)
        A:Move(b, 9)
        A:Move(a, 7)
        expect(#env.created).toBe(2)
        expect(env.created[2].parent).toBe(b.Frm)
    end)
end)

-- MoveContinents sliced out of MapEngine: Gilneas follows the continent art.
local function moveContinents()
    local src = loader.read("Carbonite/Modules/Map/MapEngine.lua")
    local body = src:match("(function Nx%.Map:MoveContinents%(%).-\r?\nend)\r?\n")
    assert(body, "MoveContinents not found")
    local calls = {}
    local env = setmetatable({
        Nx = { Map = { ContCnt = 2 }, V30 = false },
        Carbonite = { Modules = { Map = { ExtraArt = {
            Move = function(_, map, level) calls[#calls + 1] = { "Move", map, level } end,
            Hide = function(_, map) calls[#calls + 1] = { "Hide", map } end,
        } } } },
    }, { __index = _G })
    local chunk = assert((loadstring or load)(body))
    if setfenv then setfenv(chunk, env) end
    chunk()
    local map = setmetatable({
        Level = 10, WorldAlpha = 1, CurOpts = { NXWorldShow = true },
        ContFrms = { {}, {} }, MapInfo = { {}, {} },
        IsInstanceOverlayActive = function() return false end,
        MoveZoneTiles = function() end,
    }, { __index = env.Nx.Map })
    return map, calls
end

describe("MoveContinents chama a arte extra", function()
    it("desenha Gilneas logo acima dos continentes", function()
        local map, calls = moveContinents()
        map:MoveContinents()
        expect(calls[1][1]).toBe("Move")
        expect(calls[1][2]).toBe(map)
        expect(calls[1][3]).toBe(11)
        expect(map.Level).toBe(12)
    end)

    it("esconde Gilneas com o mundo desligado, na vista 3D ou com planta de instância", function()
        for _, setup in ipairs({
            function(m) m.CurOpts.NXWorldShow = false end,
            function(m) m.View3DActive = true end,
            function(m) m.IsInstanceOverlayActive = function() return true end end,
        }) do
            local map, calls = moveContinents()
            setup(map)
            map:MoveContinents()
            expect(calls[1][1]).toBe("Hide")
            expect(calls[1][2]).toBe(map)
        end
    end)
end)

-------------------------------------------------------------------------------
-- Área de clique das zonas novas
-------------------------------------------------------------------------------

local function hotspots()
    local env = wow.lenientEnv()
    env.Nx = {}
    loader.run(env, "Carbonite/Data/camelot/MapWorldHotspots.lua")
    return env.Nx.MapWorldHotspots2
end

local function rects(loc)
    local out = {}
    for i = 1, #loc, 12 do
        local c = loc:sub(i, i + 11)
        local function v(a) return tonumber(c:sub(a, a + 2), 16) * 100 / 4095 end
        out[#out + 1] = { x = v(1), y = v(4), w = v(7), h = v(10) }
    end
    return out
end

local function inside(loc, x, y)
    for _, r in ipairs(rects(loc)) do
        if x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h then return true end
    end
    return false
end

describe("área de clique das zonas novas", function()
    local spots = hotspots()

    for _, id in ipairs({ 2482, 2652, 2548, 2521 }) do
        it("zona " .. id .. " tem forma própria, bem formada", function()
            local loc = spots[id]
            expect(type(loc)).toBe("string")
            expect(#loc > 0 and #loc % 12 == 0).toBe(true)
            expect(loc:find("[^%x]")).toBe(nil)
            for _, r in ipairs(rects(loc)) do
                expect(r.w > 0 and r.h > 0).toBe(true)
                expect(r.x >= 0 and r.y >= 0 and r.x <= 100 and r.y <= 100).toBe(true)
            end
        end)
    end

    local towns = {
        { 2482, 70.87, 51.55, "Nordrassil" },
        { 2482, 12.93, 52.85, "estalagem da Horda em Hyjal" },
        { 2482, 55.0, 82.76, "Tainted Foothills" },
        { 2652, 42.38, 69.73, "estalagem de Shen'dralas" },
        { 2548, 64.6, 84.2, "Farholde Keep" },
        { 2548, 59.6, 45.1, "Rog'mar" },
        { 2521, 43.0, 43.2, "estalagem de Zephras" },
    }
    for _, t in ipairs(towns) do
        it(t[4] .. " fica dentro da área da zona " .. t[1], function()
            expect(inside(spots[t[1]], t[2], t[3])).toBe(true)
        end)
    end

    it("Hyjal não cobre o canto vazio do mapa (forma, não retângulo genérico)", function()
        expect(inside(spots[2482], 2, 2)).toBe(false)
    end)
end)

-------------------------------------------------------------------------------
-- Guia de Hyjal e Shen'dralas
-------------------------------------------------------------------------------

local function guide(file)
    local env = wow.lenientEnv()
    env.Nx = { GuideData = {} }
    env.LibStub = locale
    loader.run(env, "Carbonite/Data/camelot/Guides/" .. file .. ".lua")
    return env.Nx.GuideData
end

local function has(row, fac, x, y)
    for part in (row or ""):gmatch("[^|]+") do
        local f, px, py = part:match("^(%d+),([%d.]+),([%d.]+)")
        if tonumber(f) == fac and near(tonumber(px), x, .01) and near(tonumber(py), y, .01) then
            return true
        end
    end
    return false
end

describe("Guia das zonas novas (QuestieDB)", function()
    it("estalagens de Hyjal: ambas as facções, Horda e Aliança", function()
        local row = guide("Innkeeper")["Innkeeper"][2482]
        expect(has(row, 0, 70.87, 51.55)).toBe(true)
        expect(has(row, 2, 12.93, 52.85)).toBe(true)
        expect(has(row, 1, 15.66, 50.45)).toBe(true)
    end)

    it("estalagem de Shen'dralas", function()
        expect(has(guide("Innkeeper")["Innkeeper"][2652], 0, 42.38, 69.73)).toBe(true)
    end)

    it("caixas de correio de Hyjal", function()
        local row = guide("Mailbox")["Mailbox"][2482]
        expect(has(row, 0, 69.19, 47.49)).toBe(true)
        expect(has(row, 0, 70.88, 49.79)).toBe(true)
    end)

    it("forja e bigorna de Shen'dralas", function()
        expect(has(guide("Forge")["Forge"][2652], 0, 41.89, 78.95)).toBe(true)
        expect(has(guide("Anvil")["Anvil"][2652], 0, 42.0, 78.93)).toBe(true)
    end)

    it("mantém o que já existia nas outras zonas", function()
        local inn = guide("Innkeeper")["Innkeeper"]
        expect(inn[2521]).toBe("0,43.0,43.2|0,62.2,72.6")
        expect(inn[2548]).toBe("1,64.6,84.2|0,78.8,54.0")
    end)
end)
