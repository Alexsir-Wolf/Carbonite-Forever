-- Carbonite.Quests/BlizzardLog.lua: a marca curta da missão no Monitor ("60+", "60R") vem
-- do id da marca, que é o mesmo em qualquer idioma. O nome muda: "Grupo" e "Raide" em
-- pt-BR, e o Forever chama a marca 1 de "Elite" (#373).

local TAG_NAMES = { ["Group"] = "+", ["Legendary"] = "L", ["Heroic"] = "H", ["Account"] = "A", ["Raid"] = "R" }

local function load(questTag, noNames, canAccess)
    local env = wow.lenientEnv()
    env.Enum.QuestTag = questTag
    env.Nx = wow.namespace({ Quest = { TagNames = not noNames and TAG_NAMES or nil } })
    if canAccess then
        env.Nx.Compat = { Api = { Value = { CanAccess = function(_, v) return canAccess(v) end } } }
    end
    loader.run(env, "Carbonite.Quests/BlizzardLog.lua")
    return env.Nx.Quest
end

describe("marca curta da missão pelo id (#373)", function()
    it("o id dá a marca, seja qual for o nome", function()
        local Q = load()
        expect(Q:TagShort(1, "Elite")).toBe("+")
        expect(Q:TagShort(1, "Grupo")).toBe("+")
        expect(Q:TagShort(62, "Raide")).toBe("R")
        expect(Q:TagShort(83, "Lendária")).toBe("L")
        expect(Q:TagShort(85, "Heroica")).toBe("H")
        expect(Q:TagShort(102, "Conta")).toBe("A")
    end)

    it("marca que não tinha letra continua sem letra", function()
        local Q = load()
        expect(Q:TagShort(81, "Masmorra")).toBe("")
        expect(Q:TagShort(41, "JxJ")).toBe("")
        expect(Q:TagShort(nil, nil)).toBe("")
    end)

    it("sem id, vale o nome em inglês de antes", function()
        expect(load():TagShort(nil, "Raid")).toBe("R")
        expect(load():TagShort(nil, "Raide")).toBe("")
        expect(load(nil, true):TagShort(nil, "Raid")).toBe("")
    end)

    it("usa os números do Enum.QuestTag quando o jogo os tem", function()
        local Q = load({ Group = 7, Raid = 8, Legendary = 9, Heroic = 10, Account = 11 })
        expect(Q:TagShort(7, "Elite")).toBe("+")
        expect(Q:TagShort(8, "Raide")).toBe("R")
        expect(Q:TagShort(11, "Conta")).toBe("A")
        expect(Q:TagPartySize(10, "Heroica", 3)).toBe(5)
    end)

    it("missão heroica é de grupo de 5, pelo id ou pelo nome em inglês", function()
        local Q = load()
        expect(Q:TagPartySize(85, "Heroica", 3)).toBe(5)
        expect(Q:TagPartySize(nil, "Heroic", 2)).toBe(5)
        expect(Q:TagPartySize(1, "Elite", 3)).toBe(3)
        expect(Q:TagPartySize(nil, nil, nil)).toBe(1)
    end)

    it("valor secreto conta como sem marca, sem erro", function()
        local Q = load(nil, false, function(v) return v ~= 85 and v ~= "Heroic" end)
        expect(Q:TagShort(85, "Heroica")).toBe("")
        expect(Q:TagPartySize(85, "Heroic", 2)).toBe(2)
        expect(Q:TagShort(62, "Raide")).toBe("R")
    end)

    it("o registro do diário usa o id da marca", function()
        local src = loader.read("Carbonite.Quests/BlizzardLog.lua"):gsub("\r", "")
        expect(src:find("cur.TagShort = self:TagShort (tagID, tag)", 1, true) ~= nil).toBe(true)
        expect(src:find("cur.PartySize = self:TagPartySize (tagID, tag, groupCnt)", 1, true) ~= nil).toBe(true)
        expect(src:find('if tag == "Heroic" then', 1, true)).toBeNil()
        expect(src:find("self.TagNames[tag] or", 1, true)).toBeNil()
    end)
end)
