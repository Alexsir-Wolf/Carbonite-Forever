-- Diário de missões (#375): a busca tem a largura da lista de missões e fica
-- logo acima dela. Lado a lado, os detalhes vão do topo até a base, ao lado
-- da busca e da lista.

local function load(sideBySide)
    local env = wow.lenientEnv()
    env.Carbonite.UI = { Skin = {
        GetToken = function() return 1, 1, 1, 1 end,
        TextCode = function() return "|cffffffff" end,
    } }
    env.Nx = wow.namespace({ Quest = wow.namespace(), List = {}, Window = {}, Button = {} })
    loader.run(env, "Carbonite.Quests/QuestWindow.lua")
    local opts = { SideBySide = sideBySide }
    env.Nx.qdb = { profile = { Quest = opts } }

    -- Janela falsa: grava onde cada quadro foi preso (x1, x2, y1, y2).
    local at = {}
    local QL = env.Nx.Quest.List
    QL.Win = { Attach = function(_, frm, x1, x2, y1, y2) at[frm] = { x1, x2, y1, y2 } end }
    QL.List = { Frm = "lista" }
    QL.DetailsFrm = "detalhes"
    QL.FilterFrm = "busca"
    QL.TabsOnTop = true
    QL.TabSelected = 1
    return QL, at, opts
end

describe("diário: busca com a largura da lista (#375)", function()
    it("lado a lado, na aba Atual, a busca fica só sobre a lista e os detalhes sobem ao topo", function()
        local QL, at = load(true)
        QL:AttachFrames()
        expect(at.busca).toEqual({ 0, .55, 0, 18 })
        expect(at.lista).toEqual({ 0, .55, 18, 1 })
        expect(at.detalhes).toEqual({ .55, 1, 0, 1 })
    end)

    it("lado a lado, nas outras abas, a busca e a lista ocupam a largura toda", function()
        local QL, at = load(true)
        QL.TabSelected = 2
        QL:AttachFrames()
        expect(at.busca).toEqual({ 0, 1, 0, 18 })
        expect(at.lista).toEqual({ 0, 1, 18, 1 })
    end)

    it("empilhado, a busca ocupa a largura toda e os detalhes ficam embaixo, como antes", function()
        local QL, at = load(false)
        QL:AttachFrames()
        expect(at.busca).toEqual({ 0, 1, 0, 18 })
        expect(at.lista).toEqual({ 0, 1, 18, .6 })
        expect(at.detalhes).toEqual({ 0, 1, .6, 1 })
    end)

    it("com as abas na base, a busca segue no topo e o resto para acima da barra", function()
        local QL, at = load(true)
        QL.TabsOnTop = false
        QL.Bar = { GetHeight = function() return 20 end }
        QL:AttachFrames()
        expect(at.busca).toEqual({ 0, .55, 0, 18 })
        expect(at.lista).toEqual({ 0, .55, 18, -20 })
        expect(at.detalhes).toEqual({ .55, 1, 0, -20 })
    end)

    it("trocar de aba ou de modo reposiciona a busca junto com a lista", function()
        local QL, at, opts = load(true)
        QL:AttachFrames()
        QL.TabSelected = 3
        QL:AttachFrames()
        expect(at.busca).toEqual({ 0, 1, 0, 18 })
        QL.TabSelected = 1
        QL:AttachFrames()
        expect(at.busca).toEqual({ 0, .55, 0, 18 })
        opts.SideBySide = false
        QL:AttachFrames()
        expect(at.busca).toEqual({ 0, 1, 0, 18 })
        expect(at.lista[2]).toBe(at.busca[2])
    end)
end)
