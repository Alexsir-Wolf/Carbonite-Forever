-- Setas de uma atualização interrompida do mapa não ficam presas na tela (#333).
-- Carbonite/Modules/Map/MapEngine.lua

describe("reserva de ícones do mapa", function()
    local src = loader.read("Carbonite/Modules/Map/MapEngine.lua"):gsub("\r\n", "\n")

    local function load()
        local Nx = { Map = {} }
        local env = setmetatable({
            Nx = Nx, max = math.max,
            wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
        }, { __index = _G })
        local s = assert(src:find("function Nx.Map:ResetIcons()", 1, true))
        local e = assert(src:find("\n------\n-- Get next available map icon", s, true))
        local fn = assert(loadstring(src:sub(s, e)))
        setfenv(fn, env)
        fn()
        local map = setmetatable({ BreadcrumbFrms = {}, GatherOverlayFrms = {} }, { __index = Nx.Map })
        for _, pool in ipairs({ "IconFrms", "IconNIFrms", "IconStaticFrms", "LineFrms", "TextFStrs", "IconWQFrms" }) do
            map[pool] = { Next = 1, Used = 0 }
        end
        return map
    end

    local function draw(map, pool, count)
        local frms = map[pool]
        for _ = 1, count do
            local f = frms[frms.Next]
            if not f then
                f = { Show = function(self) self.shown = true end, Hide = function(self) self.shown = false end }
                frms[frms.Next] = f
            end
            f:Show()
            frms.Next = frms.Next + 1
        end
    end

    local function shown(map, pool)
        local n = 0
        for _, f in ipairs(map[pool]) do if f.shown then n = n + 1 end end
        return n
    end

    for _, pool in ipairs({ "IconFrms", "IconNIFrms", "IconStaticFrms", "LineFrms", "TextFStrs" }) do
        it(pool .. ": erro no meio do desenho não deixa sobra da linha antiga", function()
            local map = load()
            map:ResetIcons()
            draw(map, pool, 30)
            map:HideExtraIcons()
            expect(shown(map, pool)).toBe(30)
            -- An error stops this pass, twice, before the leftovers are hidden.
            for _ = 1, 2 do
                map:ResetIcons()
                draw(map, pool, 4)
            end
            map:ResetIcons()
            draw(map, pool, 10)
            map:HideExtraIcons()
            expect(shown(map, pool)).toBe(10)
            map:ResetIcons()
            map:HideExtraIcons()
            expect(shown(map, pool)).toBe(0)
        end)
    end
end)
