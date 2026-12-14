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
