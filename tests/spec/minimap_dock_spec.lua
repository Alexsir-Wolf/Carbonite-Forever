-- Carbonite's minimap button Dock stays off with MinimapButtonButton (#86)

describe("Dock de botões do minimapa", function()
    local src = loader.read("Carbonite/Modules/Map/MapEngine.lua")

    it("não cria o Dock com o MinimapButtonButton carregado", function()
        expect(src:find('loaded ("MinimapButtonButton")', 1, true) ~= nil).toBe(true)
        expect(src:find("if not Nx.db.profile.MiniMap.ButOwn or self:OtherCollector() then", 1, true) ~= nil).toBe(true)
    end)

    it("a opção fica desligada nesse caso", function()
        local opts = loader.read("Carbonite/Modules/Options/OptionsEngine.lua")
        expect(opts:find("disabled = function() return Nx.Map.Dock:OtherCollector() end", 1, true) ~= nil).toBe(true)
    end)
end)

-- Map pins on the minimap stay out of the Dock (#313)
describe("Dock: pins de mapa não são botões", function()
    local src = loader.read("Carbonite/Modules/Map/MapEngine.lua")

    local function load(hbdp)
        local s = src:find("local DOCK_PIN_NAMES", 1, true)
        local e = src:find("-- end DockPin", 1, true)
        local chunk = assert(loadstring(src:sub(s, e - 1)))
        local Nx = { Map = { Dock = {} } }
        local env = setmetatable({
            Nx = Nx,
            LibStub = hbdp ~= nil and function(major, silent)
                assert(major == "HereBeDragons-Pins-2.0" and silent == true)
                return hbdp or nil
            end or nil,
        }, { __index = _G })
        setfenv(chunk, env)
        chunk()
        return Nx.Map.Dock
    end

    local function frame(name)
        return { GetName = function() return name end }
    end

    it("pin registrado na HereBeDragons-Pins fica fora do Dock", function()
        local pin, button = frame(nil), frame("LibDBIcon10_Foo")
        local dock = load({ minimapPins = { [pin] = {} } })
        expect(dock:IsMapPin(pin)).toBe(true)
        expect(dock:IsMapPin(button)).toBe(false)
    end)

    it("mantém o filtro por nome do HandyNotes e do Questie", function()
        local dock = load(false)
        expect(dock:IsMapPin(frame("HandyNotesPin12"))).toBe(true)
        expect(dock:IsMapPin(frame("QuestieFrame3"))).toBe(true)
        expect(dock:IsMapPin(frame("GameTimeFrame"))).toBe(false)
    end)

    it("sem a HereBeDragons e sem LibStub, frame sem nome continua indo ao Dock", function()
        expect(load(nil):IsMapPin(frame(nil))).toBe(false)
        expect(load(false):IsMapPin(frame(nil))).toBe(false)
    end)

    it("as três adoções do Dock consultam o filtro", function()
        expect(src:find("parent ~= mm and parent ~= mapf and not self:IsMapPin (f)", 1, true) ~= nil).toBe(true)
        expect(src:find("if not dock:IsMapPin (c) then", 1, true) ~= nil).toBe(true)
        expect(src:find("if relTo == mm and not dock:IsMapPin (c) then", 1, true) ~= nil).toBe(true)
    end)
end)
