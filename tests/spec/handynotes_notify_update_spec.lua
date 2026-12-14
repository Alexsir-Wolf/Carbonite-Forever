-- Mudar a opção de um plugin do HandyNotes refaz os ícones no mapa (#327).
-- Carbonite.Notes/Integrations/HandyNotes.lua

describe("HandyNotes: atualização ao mudar opção de plugin", function()
    local src = loader.read("Carbonite.Notes/Integrations/HandyNotes.lua")

    local function load(withAce)
        local s = src:find("local function onHandyNotesUpdate", 1, true)
        local e = src:find("-- end HandyNotesUpdate", 1, true)
        local chunk = assert(loadstring(src:sub(s, e - 1)))
        local registered = {}
        local AceEvent = {
            Embed = function(_, target)
                function target:RegisterMessage(msg, fn) registered[msg] = fn end
                return target
            end,
        }
        local Nx = { Notes = { HandyNotesLastMapId = 1411, DrawMapId = 1411 } }
        setfenv(chunk, setmetatable({
            Nx = Nx,
            LibStub = function(name, silent)
                if withAce and name == "AceEvent-3.0" then return AceEvent end
                assert(silent, "LibStub sem silent")
                return nil
            end,
        }, { __index = _G }))
        chunk()
        return Nx, registered
    end

    it("escuta HandyNotes_NotifyUpdate e limpa o cache do mapa", function()
        local Nx, registered = load(true)
        expect(type(registered.HandyNotes_NotifyUpdate)).toBe("function")
        registered.HandyNotes_NotifyUpdate("HandyNotes_NotifyUpdate", "MapNotes")
        expect(Nx.Notes.HandyNotesLastMapId).toBeNil()
        -- UpdateIcons sai cedo com o mesmo DrawMapId e não chegaria ao HandyNotes
        expect(Nx.Notes.DrawMapId).toBeNil()
    end)

    it("UpdateIcons só chama o HandyNotes depois da checagem de DrawMapId", function()
        local icons = loader.read("Carbonite.Notes/MapIcons.lua")
        local check = icons:find("if mapId == self.DrawMapId", 1, true)
        local call = icons:find("self:HandyNotes(mapId)", 1, true)
        expect(check ~= nil and call ~= nil and check < call).toBe(true)
    end)

    it("sem AceEvent não quebra e mantém o cache", function()
        local Nx, registered = load(false)
        expect(next(registered)).toBeNil()
        expect(Nx.Notes.HandyNotesLastMapId).toBe(1411)
    end)
end)
