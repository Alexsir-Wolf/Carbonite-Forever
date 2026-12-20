-- Carbonite/UI/Tooltip.lua: uma caixa de dica só, a Nx.TooltipText (#352)
-- No teste do radar, o pop-up saiu vazio e, depois dele, a dica das plantas
-- no mapa também: Get() criava uma segunda caixa com o nome NxTooltipText.

describe("dica do Carbonite: uma caixa só", function()
    local function load(nx)
        local made = {}
        local env = wow.env({
            CreateFrame = function(_, name)
                local f = wow.frame(name)
                made[#made + 1] = f
                return f
            end,
        })
        env.Carbonite.UI = {}
        env.Nx = nx
        loader.run(env, "Carbonite/UI/Tooltip.lua")
        return env.Carbonite.UI.Tooltip, env, made
    end

    it("usa a Nx.TooltipText que já existe, sem criar outra com o mesmo nome", function()
        local existing = wow.frame("NxTooltipText")
        local T, env, made = load({ TooltipText = existing })
        expect(T:Get()).toBe(existing)
        T:Show({}, "ANCHOR_CURSOR", { "Grom", "Nível 60" })
        expect(existing.shown).toBe(true)
        expect(#made).toBe(0)
        expect(env.Nx.TooltipText).toBe(existing)
        T:Hide()
        expect(existing.shown).toBe(false)
    end)

    it("usa a NxTooltipText global quando o Nx ainda não a tem", function()
        local T, env, made = load({})
        local global = wow.frame("NxTooltipText")
        env.NxTooltipText = global
        expect(T:Get()).toBe(global)
        expect(#made).toBe(0)
        expect(env.Nx.TooltipText).toBe(global)
    end)

    it("sem nenhuma, cria uma só e a entrega ao Nx", function()
        local T, env, made = load({})
        local a = T:Get()
        expect(T:Get()).toBe(a)
        expect(#made).toBe(1)
        expect(env.Nx.TooltipText).toBe(a)
    end)

    it("o UIEngine reaproveita a caixa que já existir", function()
        local src = loader.read("Carbonite/Modules/UI/UIEngine.lua")
        expect(src:find("Nx.TooltipText = _G.NxTooltipText or CreateFrame(", 1, true) ~= nil).toBe(true)
    end)
end)

describe("dica do Carbonite ao lado do ponteiro (#352)", function()
    -- Caixa falsa: guarda o SetOwner e responde a âncora que aceitou.
    local function fakeTip(refuse)
        local tip = { calls = {} }
        function tip:ClearLines() end
        function tip:SetText() end
        function tip:AddLine() end
        function tip:Show() self.shown = true end
        function tip:SetOwner(owner, anchor, ...)
            if refuse == "error" and anchor == "ANCHOR_CURSOR_RIGHT" then error("anchor") end
            self.calls[#self.calls + 1] = { owner = owner, anchor = anchor, n = select("#", ...), x = (...) }
            self.anchor = (refuse == "ignore" and anchor == "ANCHOR_CURSOR_RIGHT") and "ANCHOR_NONE" or anchor
        end
        function tip:GetAnchorType() return self.anchor end
        return tip
    end

    local function load(tip)
        local env = wow.env()
        env.Carbonite.UI = {}
        env.Nx = { TooltipText = tip }
        loader.run(env, "Carbonite/UI/Tooltip.lua")
        return env.Carbonite.UI.Tooltip
    end

    it("à direita do ponteiro, com o deslocamento", function()
        local tip = fakeTip()
        load(tip):Show("dono", "ANCHOR_CURSOR_RIGHT", { "Grom" }, 24, 0)
        local last = tip.calls[#tip.calls]
        expect(last.anchor).toBe("ANCHOR_CURSOR_RIGHT")
        expect(last.x).toBe(24)
        expect(tip.shown).toBe(true)
    end)

    it("cliente que recusa a âncora volta para ANCHOR_CURSOR", function()
        for _, refuse in ipairs({ "error", "ignore" }) do
            local tip = fakeTip(refuse)
            load(tip):Show("dono", "ANCHOR_CURSOR_RIGHT", { "Grom" }, 24, 0)
            local last = tip.calls[#tip.calls]
            expect(last.anchor).toBe("ANCHOR_CURSOR")
            expect(last.n).toBe(0)
        end
    end)

    it("as âncoras de sempre seguem sem deslocamento", function()
        local tip = fakeTip()
        load(tip):Show("dono", "ANCHOR_RIGHT", { "Grom" })
        local last = tip.calls[#tip.calls]
        expect(last.anchor).toBe("ANCHOR_RIGHT")
        expect(last.n).toBe(0)
    end)
end)
