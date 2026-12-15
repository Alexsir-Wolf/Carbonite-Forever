-- Nx.Map:KeepToolBarAboveMinimap (MapEngine.lua, #352): o minimapa ao vivo,
-- um estrato acima da janela do mapa (#214), cobria o canto da barra e
-- tomava os cliques dela; o botão do radar só respondia na borda de baixo.

local function load()
    local src = loader.read("Carbonite/Modules/Map/MapEngine.lua"):gsub("\r\n", "\n")
    local env = { Nx = { Map = {}, Window = { Wins = {} } }, pairs = pairs, unpack = unpack, type = type }
    local first = assert(src:find("local function screenRect(f)", 1, true))
    local stop = assert(src:find("function Nx.Map:KeepToolBarAboveMinimap()", first, true))
    local last = assert(src:find("\nend", stop, true))
    local chunk = assert(loadstring(src:sub(first, last + 4)))
    setfenv(chunk, env)
    chunk()
    return env.Nx.Map
end

-- Quadro falso: rect = { esquerda, baixo, largura, altura } na tela.
local function frame(strata, level, rect, visible)
    local f = { strata = strata, level = level, rect = rect, visible = visible ~= false }
    function f:GetRect() if self.rect then return unpack(self.rect) end end
    function f:GetEffectiveScale() return 1 end
    function f:GetFrameStrata() return self.strata end
    function f:SetFrameStrata(s) self.strata = s end
    function f:GetFrameLevel() return self.level end
    function f:SetFrameLevel(l) self.level = l end
    function f:IsVisible() return self.visible end
    return f
end

-- Mapa com a barra no canto (rect da barra) e o minimapa de 100,100 a 400,400.
local function map(barRect, opts)
    opts = opts or {}
    local Map = load()
    local bar = { Frm = frame("LOW", 4, barRect) }
    function bar:SetLevels(l) self.levels = l end
    local strip = frame("LOW", 9, barRect)
    local m = setmetatable({
        MMOwn = true,
        MMFrm = frame("MEDIUM", 10, { 100, 100, 300, 300 }, opts.mmVisible),
        Frm = frame("LOW", 2),
        Win = { Frm = frame("LOW", 1), GetToolBar = function() return strip end },
        ToolBar = bar,
        ToolBarInStrip = opts.strip or false,
    }, { __index = Map })
    return m, bar, strip
end

describe("barra do mapa acima do minimapa ao vivo", function()
    it("com o minimapa sobre o canto da barra, ela vai para o estrato dele, acima das camadas", function()
        local m, bar = map({ 350, 100, 66, 22 })
        expect(m:KeepToolBarAboveMinimap()).toBe(true)
        expect(bar.Frm.strata).toBe("MEDIUM")
        expect(bar.levels).toBe(15)
    end)

    it("sem sobrepor, a barra volta para o estrato do mapa", function()
        local m, bar = map({ 500, 100, 66, 22 })
        bar.Frm.strata = "MEDIUM"
        expect(m:KeepToolBarAboveMinimap()).toBe(false)
        expect(bar.Frm.strata).toBe("LOW")
        expect(bar.levels).toBeNil()
    end)

    it("minimapa escondido não conta", function()
        local m, bar = map({ 350, 100, 66, 22 }, { mmVisible = false })
        expect(m:KeepToolBarAboveMinimap()).toBe(false)
        expect(bar.Frm.strata).toBe("LOW")
    end)

    it("na faixa do mapa grande, sobe a faixa inteira com os botões", function()
        local m, bar, strip = map({ 350, 100, 66, 22 }, { strip = true })
        expect(m:KeepToolBarAboveMinimap()).toBe(true)
        expect(strip.strata).toBe("MEDIUM")
        expect(strip.level).toBe(15)
        expect(bar.levels).toBe(16)
    end)

    it("o update do mapa chama a função depois de erguer a moldura", function()
        local src = loader.read("Carbonite/Modules/Map/MapEngine.lua"):gsub("\r\n", "\n")
        expect(src:find("    self:RaiseGameFrame (self.Level + 3)\n    self:KeepToolBarAboveMinimap()\n", 1, true) ~= nil).toBe(true)
    end)
end)
