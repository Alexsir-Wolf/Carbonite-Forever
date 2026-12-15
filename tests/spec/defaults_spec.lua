-- Default settings a fresh install starts with

local function defaults()
    local env = wow.lenientEnv()
    env.Nx = wow.namespace({})
    loader.run(env, "Carbonite/Modules/PlayerCharacter/Defaults.lua")
    return env.Nx.Defaults.profile
end

describe("padrões de privacidade (#57)", function()
    it("não entra nos canais nem envia a posição", function()
        local comm = defaults().Comm
        expect(comm.Global).toBeNil()   -- the global channel left (#358)
        expect(comm.Zone).toBe(false)
        expect(comm.SendToFriends).toBe(false)
        expect(comm.SendToGuild).toBe(false)
        expect(comm.SendToZone).toBe(false)
    end)
end)

describe("mensagens de carga das quests (#62)", function()
    it("vêm desligadas", function()
        local env = wow.lenientEnv()
        env.Nx = wow.namespace({ Quest = {}, MaxPlayerLevel = 60 })
        loader.run(env, "Carbonite.Quests/NxQuest.lua")
        expect(env.Nx.Quest.defaults.profile.Quest.LoadMessages).toBe(false)
    end)
end)

describe("padrões barulhentos e chaves invertidas (#59)", function()
    local function migrate(general)
        local env = wow.lenientEnv()
        env.Nx = wow.namespace({})
        loader.run(env, "Carbonite/Modules/PlayerCharacter/Defaults.lua")
        env.Nx.MigrateGeneralKeys(general)
        return general
    end

    it("vem com login e placar de BG em silêncio", function()
        local p = defaults()
        expect(p.General.LoginMessage).toBe(false)
        expect(p.Battleground.ShowStats).toBe(false)
        expect(p.General.LoginHideVer).toBeNil()
    end)

    it("não tem mais tela de abertura, câmera nem grifos (#359)", function()
        local g = defaults().General
        for _, key in ipairs({ "TitleShow", "TitleSoundOn", "TitleOff", "CameraForceMaxDist", "GryphonsHide" }) do
            expect(g[key]).toBeNil()
        end
    end)

    it("leva a escolha salva com o nome antigo para o nome novo", function()
        local g = migrate({ LoginHideVer = true })
        expect(g.LoginMessage).toBe(true)
        expect(g.LoginHideVer).toBeNil()
    end)

    it("não sobrescreve um valor já salvo com o nome novo", function()
        local g = migrate({ LoginHideVer = true, LoginMessage = false })
        expect(g.LoginMessage).toBe(false)
    end)
end)
