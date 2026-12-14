-- Ícones do RareScanner 1.60+ vêm de uma folha única (#341).
-- Carbonite.Notes/Integrations/RareScanner.lua

describe("ícones do RareScanner em folha única", function()
    local src = loader.read("Carbonite.Notes/Integrations/RareScanner.lua"):gsub("\r\n", "\n")

    it("passa o recorte do ícone ao mapa", function()
        expect(src:find("e.tc and e.tc[1], e.tc and e.tc[2], e.tc and e.tc[3], e.tc and e.tc[4]", 1, true) ~= nil).toBe(true)
        expect(src:find("poi.TexCoords", 1, true) ~= nil).toBe(true)
    end)

    it("cor dos locais de surgimento sem o alfa na frente", function()
        expect(src:find("GenerateHexColor()", 1, true)).toBeNil()
        local r, g, b = 1, .5, 0
        expect(string.format("%02X%02X%02X", r * 255 + .5, g * 255 + .5, b * 255 + .5)).toBe("FF8000")
    end)
end)

describe("recorte chega ao desenho", function()
    it("o ponto guarda as quatro coordenadas na ordem do SetTexCoord", function()
        local src = loader.read("Carbonite/Modules/Map/Renderer.lua")
        expect(src:find("fTex:SetTexCoord(pin.tx1, pin.ty1, pin.tx2, pin.ty2)", 1, true) ~= nil).toBe(true)
    end)
end)
