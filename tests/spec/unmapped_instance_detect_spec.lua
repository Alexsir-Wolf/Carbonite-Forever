-- Masmorra sem mapa próprio (#344).
-- Carbonite/Modules/Map/MapEngine.lua: Nx.Map:IsUnmappedInstance

local src = loader.read("Carbonite/Modules/Map/MapEngine.lua"):gsub("\r\n", "\n")
local s = assert(src:find("local unmappedInstanceTime, unmappedInstanceValue", 1, true))
local f = assert(src:find("function Nx.Map:IsUnmappedInstance()", s, true))
local e = assert(src:find("\nend\n", f, true))
local chunk = src:sub(s, e + 4)

local function load(opts)
    local now, asked = 0, 0
    local Nx = { Map = {} }
    local env = setmetatable({
        Nx = Nx,
        GetTime = function()
            if not opts.frozen then now = now + 1 end
            return now
        end,
        IsInInstance = function() return opts.inInstance end,
        C_Map = {
            GetBestMapForUnit = function() asked = asked + 1 return opts.mapID end,
            GetMapInfo = not opts.noInfo and function(id)
                local t = opts.types and opts.types[id]
                return t and { mapID = id, mapType = t } or nil
            end or nil,
        },
        Enum = opts.enum,
    }, { __index = _G })
    env._G = env
    local fn = assert(loadstring(chunk))
    setfenv(fn, env)
    fn()
    return Nx.Map, function() return asked end
end

describe("Nx.Map:IsUnmappedInstance", function()
    it("sem mapa informado na instância, conta como sem mapa (como antes)", function()
        local map = load({ inInstance = true })
        expect(map:IsUnmappedInstance()).toBe(true)
    end)

    it("mapa de continente na instância também conta (Krol'dok: 1415)", function()
        local map = load({ inInstance = true, mapID = 1415, types = { [1415] = 2 } })
        expect(map:IsUnmappedInstance()).toBe(true)
    end)

    it("mapa de mundo ou cósmico também conta", function()
        expect(load({ inInstance = true, mapID = 947, types = { [947] = 0 } }):IsUnmappedInstance()).toBe(true)
        expect(load({ inInstance = true, mapID = 1, types = { [1] = 1 } }):IsUnmappedInstance()).toBe(true)
    end)

    it("mapa de zona ou de masmorra segue como antes", function()
        expect(load({ inInstance = true, mapID = 1460, types = { [1460] = 3 } }):IsUnmappedInstance()).toBe(false)
        expect(load({ inInstance = true, mapID = 2000, types = { [2000] = 4 } }):IsUnmappedInstance()).toBe(false)
    end)

    it("usa Enum.UIMapType quando o jogo tem", function()
        local enum = { UIMapType = { Continent = 2 } }
        expect(load({ inInstance = true, mapID = 1415, types = { [1415] = 2 }, enum = enum }):IsUnmappedInstance()).toBe(true)
        expect(load({ inInstance = true, mapID = 1460, types = { [1460] = 3 }, enum = enum }):IsUnmappedInstance()).toBe(false)
    end)

    it("sem informação do mapa, segue como antes", function()
        expect(load({ inInstance = true, mapID = 1415, types = {} }):IsUnmappedInstance()).toBe(false)
        expect(load({ inInstance = true, mapID = 1415, noInfo = true }):IsUnmappedInstance()).toBe(false)
    end)

    it("fora de instância nada muda", function()
        local map = load({ inInstance = false, mapID = 1415, types = { [1415] = 2 } })
        expect(map:IsUnmappedInstance()).toBe(false)
    end)

    it("pergunta ao jogo uma vez por quadro", function()
        local map, asked = load({ inInstance = true, mapID = 1415, types = { [1415] = 2 }, frozen = true })
        expect(map:IsUnmappedInstance()).toBe(true)
        expect(map:IsUnmappedInstance()).toBe(true)
        expect(asked()).toBe(1)
    end)
end)
