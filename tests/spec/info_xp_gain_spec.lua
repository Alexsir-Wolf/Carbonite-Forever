-- Carbonite.Info/NxInfo.lua: a linha de XP da janela de combate reconhece as mensagens de
-- XP do próprio jogo, no idioma do cliente. O padrão em inglês "gain N ex" não batia em
-- pt-BR ("Você ganha 120 de experiência.") (#373).

-- GlobalStrings ptBR do cliente (Ketho/BlizzardInterfaceResources, branch live).
local PT = {
    COMBATLOG_XPGAIN_FIRSTPERSON = "%s morre, você ganha %d de experiência.",
    COMBATLOG_XPGAIN_FIRSTPERSON_RAID = "%s morre. Você ganha %d de experiência. (-%d de penalidade do raide)",
    COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED = "Você ganha %d de experiência.",
    COMBATLOG_XPGAIN_EXHAUSTION1 = "%s morre, você ganha %d de experiência. (%s de exp %s de bônus)",
    COMBATLOG_XPGAIN_QUEST = "Você ganha %d de experiência. (bônus de %s de exp - %s)",
}

local EN = {
    COMBATLOG_XPGAIN_FIRSTPERSON = "%s dies, you gain %d experience.",
    COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED = "You gain %d experience.",
}

local function load(strings)
    local env = wow.lenientEnv()
    for k, v in pairs(strings or {}) do env[k] = v end
    env.Nx = wow.namespace({})
    loader.run(env, "Carbonite.Info/NxInfo.lua")
    local Combat = env.Nx.Info.Combat
    local lines = {}
    Combat.SetLine = function(_, _, _, text) lines[#lines + 1] = text end
    return Combat, lines
end

-- Whether the XP event put a line in the combat window.
local function shows(Combat, lines, msg)
    local before = #lines
    Combat:OnEvent("CHAT_MSG_COMBAT_XP_GAIN", msg)
    return #lines > before
end

describe("linha de XP da janela de combate (#373)", function()
    it("pt-BR: mostra as mensagens de XP do jogo", function()
        local C, lines = load(PT)
        expect(shows(C, lines, "Javali morre, você ganha 120 de experiência.")).toBe(true)
        expect(shows(C, lines, "Javali morre. Você ganha 80 de experiência. (-20 de penalidade do raide)")).toBe(true)
        expect(shows(C, lines, "Você ganha 300 de experiência. (bônus de 150 de exp - Descansado)")).toBe(true)
        expect(shows(C, lines, "Javali morre, você ganha 120 de experiência. (+60 de exp Descansado de bônus)")).toBe(true)
        expect(lines[1]).toBe("Javali morre, você ganha 120 de experiência.")
    end)

    it("pt-BR: o que não é ganho de XP fica de fora", function()
        local C, lines = load(PT)
        expect(shows(C, lines, "Você perdeu 10 de experiência.")).toBe(false)
        expect(shows(C, lines, "Javali morre.")).toBe(false)
    end)

    it("en-US: as mensagens do jogo em inglês", function()
        local C, lines = load(EN)
        expect(shows(C, lines, "Boar dies, you gain 120 experience.")).toBe(true)
        expect(shows(C, lines, "You gain 45 experience.")).toBe(true)
        expect(shows(C, lines, "Você ganha 300 de experiência.")).toBe(false)
    end)

    it("formato com posição (%1$s, %2$d) também bate", function()
        local C, lines = load({ COMBATLOG_XPGAIN_FIRSTPERSON = "%1$s stirbt, Ihr bekommt %2$d Erfahrung." })
        expect(shows(C, lines, "Eber stirbt, Ihr bekommt 120 Erfahrung.")).toBe(true)
        expect(shows(C, lines, "Eber stirbt.")).toBe(false)
    end)

    it("sem as mensagens do jogo, vale o padrão em inglês de antes", function()
        local C, lines = load()
        expect(shows(C, lines, "Boar dies, you gain 50 experience.")).toBe(true)
        expect(shows(C, lines, "Você ganha 50 de experiência.")).toBe(false)
    end)

    it("mensagem que não é texto não quebra o evento", function()
        local C, lines = load(PT)
        expect(shows(C, lines, nil)).toBe(false)
        expect(shows(C, lines, 42)).toBe(false)
    end)
end)
