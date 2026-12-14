-- Custo dos pontos de missão no mapa (#339).
-- Carbonite/Modules/Map/Renderer.lua, Carbonite.Quests/MapIcons.lua

local function slice(path, from, to)
    local src = loader.read(path):gsub("\r\n", "\n")
    local s = assert(src:find(from, 1, true), from)
    local e = assert(src:find(to, s + #from, true), to)
    return src:sub(s, e - 1)
end

describe("desenho das áreas de missão", function()
    local calls

    local function draw(pins, opts)
        opts = opts or {}
        calls = { frames = 0, drawn = {}, relevance = 0 }
        local env = wow.lenientEnv()
        local cls = { drawMode = "WP", clipKind = opts.clipKind or "tl", rawSize = opts.rawSize ~= false }
        local layer = { name = "!Carbonite.Quests:Area", visible = true, pins = pins }
        env.Carbonite.Modules.Map = {
            Pin = { GetClass = function() return cls end },
            Layer = { All = function() return { layer } end },
        }
        env.strbyte, env.GetTime = string.byte, function() return 0 end
        local function clip(_, f, x)
            calls.drawn[#calls.drawn + 1] = x
            return false
        end
        local map = {
            -- 100 x 100 pixels, centro em 0,0: o mapa vai de -50 a 50.
            MapW = 100, MapH = 100, ScaleDraw = 1, MapPosXDraw = 0, MapPosYDraw = 0,
            IconScale = 1, IconNavScale = 1, DungeonLevel = 0, Level = 1, PlyrX = 0, PlyrY = 0,
            MapId = 10, UpdateMapID = 10, CurOpts = {}, LOpts = {}, View3DActive = opts.view3D,
            Win = { IsSizeMax = function() return false end },
            GetMap = function(self) return self end,
            GetCurrentMapAreaID = function() return 1 end,
            GetCurrentMapDungeonLevel = function() return 0 end,
            IsInstanceMap = function() return false end,
            IsBattleGroundMap = function() return false end,
            IsInstanceDisplayContext = function() return opts.instance or false end,
            IsMapRelevantToInstance = function(_, id)
                calls.relevance = calls.relevance + 1
                return id == 10
            end,
            GetIconStatic = function() calls.frames = calls.frames + 1 return {} end,
            ClipFrameTL = clip, ClipFrameByMapType = clip,
        }
        env.Nx = { db = { profile = { Map = { IconScaleMin = -1, InstanceScale = 16 }, MiniMap = {} } } }
        loader.run(env, "Carbonite/Modules/Map/Renderer.lua")
        env.Carbonite.Modules.Map.Renderer:Render(map, true)
        return calls
    end

    local function area(x, y, w, h, mapID)
        return { x = x, y = y, w = w, h = h, mapID = mapID or 10 }
    end

    it("não reserva quadro para área fora da tela", function()
        local c = draw({ area(60, 0, 20, 20), area(-90, 0, 20, 20), area(0, 60, 20, 20), area(0, -90, 20, 20) })
        expect(c.frames).toBe(0)
    end)

    it("desenha a área que aparece só em parte, ou que cobre o mapa", function()
        local c = draw({ area(-60, 0, 20, 20), area(49, 49, 20, 20), area(-500, -500, 1000, 1000) })
        expect(c.frames).toBe(3)
    end)

    it("na vista 3D quem decide é o recorte", function()
        expect(draw({ area(60, 0, 20, 20) }, { view3D = true }).frames).toBe(1)
    end)

    it("fora de masmorra não checa ponto por ponto", function()
        local c = draw({ area(0, 0, 5, 5, 99), area(5, 5, 5, 5) })
        expect(c.frames).toBe(2)
        expect(c.relevance).toBe(0)
    end)

    it("na masmorra o ponto de fora continua escondido", function()
        local c = draw({ area(0, 0, 5, 5, 99), area(5, 5, 5, 5), area(400, 0, 5, 5) }, { instance = true })
        expect(c.frames).toBe(1)
        expect(c.relevance).toBe(2)
    end)

    it("ponto comum fora da tela não passa pela checagem de masmorra", function()
        local c = draw({ { x = 400, y = 0, mapID = 10 } }, { instance = true, rawSize = false, clipKind = "map" })
        expect(c.relevance).toBe(0)
        expect(c.frames).toBe(0)
    end)
end)

describe("árvore de mapas dos pontos", function()
    local reads, parents

    local function load()
        reads = 0
        parents = { [30] = 20, [20] = 10, [10] = 0 }
        local env = setmetatable({}, { __index = _G })
        env._G = env
        env.C_Map = { GetMapInfo = function(id)
            reads = reads + 1
            return parents[id] and { parentMapID = parents[id] }
        end }
        local fn = assert(loadstring(slice("Carbonite.Quests/MapIcons.lua",
            "local function GetSafeMapID", "\n-- Campaign phases") .. "\nreturn IsMapSameOrDescendant"))
        setfenv(fn, env)
        return fn()
    end

    it("responde igual e lê a árvore uma vez só", function()
        local isDescendant = load()
        for _ = 1, 100 do
            expect(isDescendant(30, 10)).toBe(true)
            expect(isDescendant(30, 20)).toBe(true)
            expect(isDescendant(30, 99)).toBe(false)
        end
        expect(isDescendant(30, 30)).toBe(true)
        expect(isDescendant(10, 30)).toBe(false)
        expect(isDescendant(nil, 10)).toBe(false)
        expect(reads).toBe(4)
    end)

    it("pergunta de novo quando o jogo ainda não sabia responder", function()
        local isDescendant = load()
        parents[20] = nil
        expect(isDescendant(30, 10)).toBe(false)
        parents[20] = 10
        expect(isDescendant(30, 10)).toBe(true)
    end)
end)

describe("quando refazer os pontos de missão", function()
    it("acompanhar ou parar de acompanhar refaz na hora", function()
        local status = { [5] = "W" }
        local Quest = { CurCharacter = { Q = {} }, GetQuest = function(_, id) return status[id] end }
        local env = setmetatable({ Nx = { Quest = Quest } }, { __index = _G })
        local fn = assert(loadstring(slice("Carbonite.Quests/DataAndComm.lua",
            "function Nx.Quest:SetQuest(", "\n---")))
        setfenv(fn, env)
        fn()
        Quest:SetQuest(5, "W")
        expect(Quest._iconDirty).toBeNil()
        Quest:SetQuest(5, "c")
        expect(Quest._iconDirty).toBe(true)
    end)

    it("lista de missões e cores novas também refazem", function()
        expect(slice("Carbonite.Quests/BlizzardLog.lua", "self.IdToCurQ = t", "for k, cur")
            :find("self._iconDirty = true", 1, true) ~= nil).toBe(true)
        expect(slice("Carbonite.Quests/SuperTrack.lua", "function Nx.Quest:CalcWatchColors()", "\nend")
            :find("self._iconDirty = true", 1, true) ~= nil).toBe(true)
    end)
end)

describe("arrastar o mapa por cima de uma área", function()
    it("o quadro que o mouse segura só some depois de soltar", function()
        local Nx = { Map = {} }
        local fn = assert(loadstring(slice("Carbonite/Modules/Map/MapEngine.lua",
            "function Nx.Map:HideExtraIcons()", "\n------\n-- Get next available map icon")))
        setfenv(fn, setmetatable({ Nx = Nx, max = math.max }, { __index = _G }))
        fn()
        local map = { HideExtraIcons = Nx.Map.HideExtraIcons }
        for _, pool in ipairs({ "IconFrms", "IconNIFrms", "IconStaticFrms", "LineFrms", "TextFStrs", "IconWQFrms" }) do
            map[pool] = { Next = 1, Used = 0 }
        end
        local frms = map.IconStaticFrms
        for n = 1, 3 do
            frms[n] = { shown = true, Hide = function(f) f.shown = false end, SetWidth = function() end }
        end
        frms.Used, map.Scrolling, map.ScrollingFrm = 3, true, frms[2]
        map:HideExtraIcons()
        expect(frms[1].shown).toBe(false)
        expect(frms[2].shown).toBe(true)
        expect(frms[3].shown).toBe(false)
        map.Scrolling = false
        map:HideExtraIcons()
        expect(frms[2].shown).toBe(false)
        expect(frms.Used).toBe(0)
    end)
end)

