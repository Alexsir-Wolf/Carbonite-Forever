-- Área de missão (blob) no mapa da própria missão e apagada ao desmarcar (#294)
-- Carbonite.Quests/Tracking.lua

describe("blob da área de missão", function()
    local src = loader.read("Carbonite.Quests/Tracking.lua")

    it("desenha no mapa do alvo da missão, não na zona exibida", function()
        expect(src:find("function Nx.Quest:UpdateQuestBlob (qId, mapId)", 1, true) ~= nil).toBe(true)
        expect(src:find("local c, z = QMap:IdToContZone (mapId)", 1, true) ~= nil).toBe(true)
        expect(src:find("QMap.QuestWin:SetMapID (zone)", 1, true) ~= nil).toBe(true)
        expect(src:find("QMap:ClipZoneFrm (cont, zone, QMap.QuestWin, 1)", 1, true) ~= nil).toBe(true)
        expect(src:find("QMap.QuestWin:SetMapID (QMap.Zone)", 1, true)).toBe(nil)
        expect(src:find("and qId or nil, res.mId)", 1, true) ~= nil).toBe(true)
    end)

    it("apaga o blob da missão desmarcada mesmo sem ser o alvo do mapa", function()
        expect(src:find("if tbits == 0 and QMapOff and (QMapOff.QuestBlobQId == qId", 1, true) ~= nil).toBe(true)
        expect(src:find("or QMapOff.QuestBlobFor == qId) then", 1, true) ~= nil).toBe(true)
    end)

    -- #322: a área do jogo e a do Carbonite não aparecem juntas
    local function load(opts)
        local s = src:find("function Nx.Quest:BlobOwnsArea", 1, true)
        local e = src:find("-- end BlobOwnsArea", 1, true)
        local chunk = assert(loadstring(src:sub(s, e - 1)))
        local Nx = { Quest = {}, db = { char = { Map = { ShowQuestBlobs = opts.show ~= false } } } }
        setfenv(chunk, setmetatable({
            Nx = Nx,
            _G = { NxMap1 = { NxMap = { QuestBlobFor = opts.blobFor } } },
        }, { __index = _G }))
        chunk()
        return Nx.Quest
    end

    it("a área do jogo da missão esconde a área do Carbonite da mesma missão", function()
        local Q = load({ blobFor = 101 })
        expect(Q:BlobOwnsArea(101)).toBe(true)
        expect(Q:BlobOwnsArea(202)).toBe(false)
        expect(Q:BlobOwnsArea(nil)).toBe(false)
    end)

    it("com a área do jogo desligada ou sem área, o Carbonite desenha a dele", function()
        expect(load({ blobFor = 101, show = false }):BlobOwnsArea(101)).toBe(false)
        expect(load({}):BlobOwnsArea(101)).toBe(false)
    end)

    it("guarda a missão da área antes de esconder no zoom e limpa ao apagar", function()
        local d = src:find("QMap.QuestBlobFor = qId", 1, true)
        local z = src:find("local isZooming = abs (QMap.ScaleDraw - QMap.Scale)", 1, true)
        expect(d ~= nil and z ~= nil and d < z).toBe(true)
        expect(src:find("QMap.QuestBlobFor = nil", 1, true) ~= nil).toBe(true)
    end)

    it("MapIcons não desenha a área do Carbonite quando o jogo já desenha", function()
        local icons = loader.read("Carbonite.Quests/MapIcons.lua")
        expect(icons:find("local drawSpans = not blobOwnsArea", 1, true) ~= nil).toBe(true)
        expect(icons:find("if not blobOwnsArea then", 1, true) ~= nil).toBe(true)
    end)
end)
