-- Nx.List: a linha sob o mouse, para listas com pop-up próprio (#352)

-- Frame falso: aceita qualquer método e guarda os scripts.
local function fake()
    local r = { scripts = {} }
    return setmetatable(r, { __index = function(_, k)
        if k == "SetScript" then
            return function(self, name, fn) self.scripts[name] = fn end
        end
        return function() end
    end })
end

local function load()
    local env = wow.lenientEnv({ CreateFrame = function() return fake() end, GameFontNormal = {} })
    env.Carbonite.UI = {}
    env.Nx = wow.namespace({ db = { profile = { Skin = {} } } })
    loader.run(env, "Carbonite/UI/Skin.lua")
    env.Carbonite.UI.Font = { SetRole = function() end, GetRole = function() return "NxFontNormal" end }
    loader.run(env, "Carbonite/Modules/UI/UIEngine.lua")
    return env.Nx, env
end

-- Lista com 5 linhas de 10 de altura, sem cabeçalho, do topo (Top = 1).
local function list(Nx, mouseY)
    local frm = fake()
    frm.GetHeight = function() return 100 end
    local inst = setmetatable({
        Frm = frm, HdrH = 0, Vis = 10, Top = 1, Num = 5,
        HoverTex = false, HoverFunc = false, HoverUser = false,
        GetLineH = function() return 10 end,
    }, { __index = Nx.List })
    frm.NxInst = inst
    Nx.Util_IsMouseOver = function() if mouseY then return 5, mouseY() end end
    return inst, frm
end

describe("Nx.List: linha sob o mouse", function()
    it("avisa a linha sob o mouse uma vez por mudança e nil ao sair", function()
        local Nx = load()
        local y = 95                    -- 5 do topo: linha 1
        local inst, frm = list(Nx, function() return y end)
        local seen = {}
        inst:SetHoverFunc("dono", function(user, line)
            seen[#seen + 1] = user .. ":" .. tostring(line)
        end)
        expect(frm.scripts.OnEnter).toBe(Nx.List.OnModernEnter)
        expect(frm.scripts.OnLeave).toBe(Nx.List.OnModernLeave)
        Nx.List.OnModernHover(frm)
        Nx.List.OnModernHover(frm)
        y = 65                          -- 35 do topo: linha 4
        Nx.List.OnModernHover(frm)
        y = 5                           -- 95 do topo: depois da última linha
        Nx.List.OnModernHover(frm)
        y = 95
        Nx.List.OnModernHover(frm)
        Nx.List.OnModernLeave(frm)
        expect(table.concat(seen, ",")).toBe("dono:1,dono:4,dono:nil,dono:1,dono:nil")
    end)

    it("sem a função, rastrear o mouse não quebra a lista", function()
        local Nx = load()
        local inst, frm = list(Nx, function() return 95 end)
        -- rawget: o Nx.List falso cria campos sozinho ao ser lido.
        expect(function() Nx.List.OnModernHover(frm) end).toNotThrow()
        expect(rawget(inst, "HoverLine")).toBe(1)
        expect(function() Nx.List.OnModernLeave(frm) end).toNotThrow()
        expect(rawget(inst, "HoverLine")).toBeNil()
    end)
end)
