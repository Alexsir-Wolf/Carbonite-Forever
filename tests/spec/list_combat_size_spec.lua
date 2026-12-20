-- Nx.List:Resize em combate (Carbonite/Modules/UI/UIEngine.lua, #352)
-- A janela do radar nasce no primeiro aviso, muitas vezes em combate. A lista
-- não ganhava tamanho em combate, não mostrava nenhum nome e o SetSize não
-- tentava de novo, como se o tamanho já estivesse aplicado.

local function fake()
    return setmetatable({}, { __index = function() return function() end end })
end

local function load(state)
    local env = wow.lenientEnv({
        CreateFrame = function() return fake() end,
        GameFontNormal = {},
        InCombatLockdown = function() return state.combat end,
    })
    env.Carbonite.UI = {}
    env.Nx = wow.namespace({ db = { profile = { Skin = {} } } })
    loader.run(env, "Carbonite/UI/Skin.lua")
    env.Carbonite.UI.Font = { SetRole = function() end, GetRole = function() return "NxFontNormal" end }
    loader.run(env, "Carbonite/Modules/UI/UIEngine.lua")
    return env.Nx
end

-- Lista sem cabeçalho, linhas de 10; guarda o tamanho dado ao quadro.
local function list(Nx, sizeInCombat)
    local frm = fake()
    local sized = {}
    frm.IsProtected = function() return false end
    frm.SetWidth = function(_, w) sized.w = w end
    frm.SetHeight = function(_, h) sized.h = h end
    local inst = setmetatable({
        Frm = frm, SelFrm = fake(), HdrH = 0, Top = 1, Num = 0, Vis = 0,
        MinW = 0, MinH = 0, Columns = {}, SizeInCombat = sizeInCombat or false,
        -- Nx.List é um namespace de teste: campo ausente viraria tabela.
        Slider = false, HdrFrm = false, ShowAll = false, Offsets = false,
        GetLineH = function() return 10 end,
        CreateStrings = function() end, CreateButtons = function() end,
    }, { __index = Nx.List })
    return inst, sized
end

describe("Nx.List: tamanho em combate", function()
    it("em combate, a lista comum não muda de tamanho (correção de taint do original)", function()
        local state = { combat = true }
        local inst, sized = list(load(state))
        inst:Resize(200, 100)
        expect(sized.w).toBeNil()
        expect(inst.Vis).toBe(10)
    end)

    it("em combate, a lista com SizeInCombat ganha o tamanho", function()
        local state = { combat = true }
        local inst, sized = list(load(state), true)
        inst:Resize(200, 100)
        expect(sized.w).toBe(200)
        expect(sized.h).toBe(100)
    end)

    it("fora de combate, toda lista ganha o tamanho", function()
        local state = { combat = false }
        local inst, sized = list(load(state))
        inst:Resize(200, 100)
        expect(sized.w).toBe(200)
        expect(sized.h).toBe(100)
    end)
end)
