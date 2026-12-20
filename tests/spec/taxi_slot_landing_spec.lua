-- Ponto de voo sem tradução: o pouso e o voo conhecido saem do lugar do nó no
-- mapa de voo (#371). Carbonite/Modules/Travel/TravelEngine.lua

-- Vetor como o Vector2DMixin do jogo.
local function vec(x, y)
    return { x = x, y = y, GetXY = function(self) return self.x, self.y end }
end

-- Rog'mar, em Sendas do Rio (2548), no mapa de voo do continente (1415).
local RIVERGLADES, CONTINENT = 2548, 1415

-- Carrega o TravelEngine com um cliente falso. Opções:
--   nodes   = lista do C_TaxiMap.GetAllTaxiNodes(1415) (padrão: Rog'mar no slot 3)
--   names   = nomes por slot (TaxiNodeName)
--   types   = estado por slot (TaxiNodeGetType)
--   known   = mapas que o Carbonite posiciona (padrão: só 2548)
--   under   = mapa que GetMapInfoAtPosition devolve (padrão: 2548)
--   parents = mapa -> pai (C_Map.GetMapInfo)
--   find    = nome -> {x, y} achado pelo Guide:FindTaxis
--   travel  = listas de mestres de voo por continente
--   missing = globais ausentes no cliente
--   throws  = true faz o GetAllTaxiNodes dar erro
local function load(opts)
    opts = opts or {}
    local calls = { allNodes = 0, orig = {} }
    local known = opts.known or { [RIVERGLADES] = true }
    local nodes = opts.nodes or { { slotIndex = 3, position = vec(.6, .4) } }

    local globals = {
        GetTaxiMapID = function() return CONTINENT end,
        C_TaxiMap = {
            GetAllTaxiNodes = function(mapId)
                calls.allNodes = calls.allNodes + 1
                if opts.throws then error("GetAllTaxiNodes falhou") end
                return mapId == CONTINENT and nodes or {}
            end,
        },
        C_Map = {
            GetMapInfoAtPosition = function(mapId, x, y)
                calls.at = { mapId, x, y }
                local id = opts.under == nil and RIVERGLADES or opts.under
                return id and { mapID = id } or nil
            end,
            GetMapInfo = function(mapId)
                local parent = opts.parents and opts.parents[mapId]
                return parent and { mapID = mapId, parentMapID = parent } or nil
            end,
            -- Continente: 1 unidade do mapa = 10000 jardas do mundo.
            GetWorldPosFromMapPos = function(mapId, pos)
                if mapId ~= CONTINENT then return nil end
                return 0, vec(pos.x * 10000, pos.y * 10000)
            end,
            -- Zona: começa em (5000, 3000) do mundo e tem 2000 x 1000 jardas.
            GetMapPosFromWorldPos = function(instance, world, mapId)
                if instance ~= 0 then return nil end
                return mapId, vec((world.x - 5000) / 2000, (world.y - 3000) / 1000)
            end,
        },
        CreateVector2D = vec,
        NumTaxiNodes = function() return #(opts.names or {}) end,
        TaxiNodeName = function(n) return (opts.names or {})[n] or "Rog'mar, Sendas do Rio" end,
        TaxiNodeGetType = function(n) return (opts.types or {})[n] or "REACHABLE" end,
    }
    for _, name in ipairs(opts.missing or {}) do globals[name] = nil end
    local env = wow.lenientEnv(globals, opts.missing)

    local T = {}
    env.Carbonite.GetModule = function() return T end
    env.Carbonite.Modules.Map.Coords = {
        HasMap = function(_, mapId) return known[mapId] == true end,
    }
    env.Nx = wow.namespace({
        db = { char = { Travel = { Taxi = { Taxi = {} } } }, profile = { Debug = {} } },
    })
    -- Mundo do Carbonite da zona 2548: origem (1000, 2000), 10 unidades por ponto de 0..100.
    env.Nx.Map.GetWorldPos = function(_, mapId, x, y)
        calls.worldPos = { mapId, x, y }
        return 1000 + x * 10, 2000 + y * 10
    end
    env.Nx.Map.IdToContZone = function(_, mapId)
        return mapId == RIVERGLADES and 2 or 90, 0
    end
    env.Nx.Map.Guide.FindTaxis = function(_, name)
        local hit = opts.find and opts.find[name]
        if hit then return "npc", hit[1], hit[2] end
    end

    -- O arquivo tem BOM UTF-8, que o loadstring do Lua 5.1 não aceita (o cliente aceita).
    local src = loader.read("Carbonite/Modules/Travel/TravelEngine.lua"):gsub("^\239\187\191", "")
    local chunk = assert(loadstring(src, "TravelEngine.lua"))
    setfenv(chunk, env)
    chunk("Carbonite", {})

    T.Travel = opts.travel or {}
    T.TaxiCalcTime = function() return 0 end
    T.OrigTakeTaxiNode = function(node) calls.orig[#calls.orig + 1] = node end
    return T, env, calls
end

-- (.6, .4) no continente = (6000, 4000) no mundo = (.5, 1) em 2548 = (1500, 3000) no Carbonite.
-- O pouso é lido com rawget: o Nx falso cria um campo novo a cada leitura de campo vazio.
local ROG_WX, ROG_WY = 1500, 3000

describe("pouso do voo pelo mapa de voo (#371)", function()
    it("nome sem tradução: o pouso vem do lugar do nó, pela zona sob ele", function()
        local T, env, calls = load()
        T.TakeTaxiNode(3)
        expect(env.Nx.Map.TaxiName).toBe("Rog'mar, Sendas do Rio")
        expect(rawget(env.Nx.Map, "TaxiX")).toBe(ROG_WX)
        expect(rawget(env.Nx.Map, "TaxiY")).toBe(ROG_WY)
        expect(calls.at[1]).toBe(CONTINENT)
        expect(calls.worldPos[1]).toBe(RIVERGLADES)
        expect(calls.orig[1]).toBe(3)
    end)

    it("nome que bate: usa o Guide, sem consultar o mapa de voo", function()
        local T, env, calls = load({ find = { ["Rog'mar, Sendas do Rio"] = { 11, 22 } } })
        T.TakeTaxiNode(3)
        expect(rawget(env.Nx.Map, "TaxiX")).toBe(11)
        expect(rawget(env.Nx.Map, "TaxiY")).toBe(22)
        expect(calls.allNodes).toBe(0)
        expect(calls.orig[1]).toBe(3)
    end)

    it("sem C_TaxiMap o pouso fica desconhecido e o voo sai", function()
        local T, env, calls = load({ missing = { "C_TaxiMap" } })
        T.TakeTaxiNode(3)
        expect(rawget(env.Nx.Map, "TaxiX")).toBe(nil)
        expect(calls.orig[1]).toBe(3)
    end)

    it("slot fora da lista ou mapa desconhecido: pouso desconhecido", function()
        local T, env = load()
        T.TakeTaxiNode(7)
        expect(rawget(env.Nx.Map, "TaxiX")).toBe(nil)

        T, env = load({ known = {} })
        T.TakeTaxiNode(3)
        expect(rawget(env.Nx.Map, "TaxiX")).toBe(nil)
    end)

    it("erro do cliente não impede o voo", function()
        local T, env, calls = load({ throws = true })
        T.TakeTaxiNode(3)
        expect(rawget(env.Nx.Map, "TaxiX")).toBe(nil)
        expect(calls.orig[1]).toBe(3)

        -- Nem um erro dentro do próprio Carbonite.
        T, env, calls = load()
        env.Nx.Map.GetWorldPos = function() error("quebrou") end
        T.TakeTaxiNode(3)
        expect(rawget(env.Nx.Map, "TaxiX")).toBe(nil)
        expect(calls.orig[1]).toBe(3)
    end)

    it("mapa sob o nó que o Carbonite não posiciona: sobe ao pai", function()
        local T, env, calls = load({ under = 9999, parents = { [9999] = RIVERGLADES } })
        T.TakeTaxiNode(3)
        expect(rawget(env.Nx.Map, "TaxiX")).toBe(ROG_WX)
        expect(calls.worldPos[1]).toBe(RIVERGLADES)
    end)

    it("sem mapa sob o ponto: usa o mapa de voo, se o Carbonite o posiciona", function()
        local T, env = load({ known = { [RIVERGLADES] = true, [CONTINENT] = true }, under = false })
        T.TakeTaxiNode(3)
        -- (.6, .4) direto no mapa de voo, sem passar pelo mundo do cliente.
        expect(rawget(env.Nx.Map, "TaxiX")).toBe(1000 + 60 * 10)
        expect(rawget(env.Nx.Map, "TaxiY")).toBe(2000 + 40 * 10)
    end)
end)

describe("voos conhecidos de nome sem tradução (#371)", function()
    local function travel(wx, wy)
        return { [2] = {
            { LocName = "Rog'mar, Riverglades", MapId = RIVERGLADES, WX = wx, WY = wy },
            { LocName = "Orgrimmar, Durotar", MapId = 1411, WX = -5000, WY = -5000 },
        } }
    end
    local NAMES = { "Orgrimmar, Durotar", "Rog'mar, Sendas do Rio" }

    -- Rog'mar no slot 2 do mapa de voo.
    local function capture(opts)
        local T, env, calls = load({
            names = NAMES,
            types = opts.types,
            nodes = { { slotIndex = 2, position = vec(.6, .4) } },
            travel = opts.travel,
        })
        T:CaptureTaxi()
        return env.Nx.db.char.Travel.Taxi.Taxi, calls
    end

    it("grava também o nome dos dados do mestre de voo perto do nó", function()
        local taxi = capture({ travel = travel(ROG_WX + 20, ROG_WY - 20) })
        expect(taxi["Rog'mar, Sendas do Rio"]).toBe(true)
        expect(taxi["Rog'mar, Riverglades"]).toBe(true)
        expect(taxi["Orgrimmar, Durotar"]).toBe(true)
    end)

    it("o estado é o do nó: inalcançável fica falso nos dois nomes", function()
        local taxi = capture({ travel = travel(ROG_WX, ROG_WY), types = { "CURRENT", "DISTANT" } })
        expect(taxi["Rog'mar, Sendas do Rio"]).toBe(false)
        expect(taxi["Rog'mar, Riverglades"]).toBe(false)
        expect(taxi["Orgrimmar, Durotar"]).toBe(true)
    end)

    it("mestre de voo longe do nó: só o nome do jogo", function()
        local taxi = capture({ travel = travel(ROG_WX + 60, ROG_WY) })
        expect(taxi["Rog'mar, Sendas do Rio"]).toBe(true)
        expect(taxi["Rog'mar, Riverglades"]).toBe(nil)
    end)

    it("todos os nomes nos dados: o mapa de voo nem é lido para eles", function()
        local T, env, calls = load({
            names = { "Orgrimmar, Durotar" },
            nodes = { { slotIndex = 1, position = vec(.6, .4) } },
            travel = travel(ROG_WX, ROG_WY),
        })
        T:CaptureTaxi()
        expect(env.Nx.db.char.Travel.Taxi.Taxi["Orgrimmar, Durotar"]).toBe(true)
        expect(calls.worldPos).toBe(nil)
    end)
end)

describe("nome ptBR do ponto de voo de Sendas do Rio (#371)", function()
    it("Rog'mar traduzido como o jogo mostra", function()
        local src = loader.read("Carbonite/Locales/ptBR/FlightMasters.lua")
        expect(src:find('L["Rog\'mar, Riverglades"] = "Rog\'mar, Sendas do Rio"', 1, true) ~= nil).toBe(true)
    end)
end)
