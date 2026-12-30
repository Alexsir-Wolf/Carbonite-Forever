-- Spanish (#397): the esES files serve both clients, esES and esMX, and the esMX files hold
-- only what the esMX client words differently.

local MODULES = {
    ["Carbonite.Quests"] = "Carbonite.Quest",
    ["Carbonite.Notes"] = "Carbonite.Notes",
    ["Carbonite.Warehouse"] = "Carbonite.Warehouse",
    ["Carbonite.Info"] = "Carbonite.Info",
}
local UI = { "Bindings", "Com", "Guide", "Main", "Map", "Options" }
local NAMES = { "Dungeons", "FlightMasters", "HarvestNodes", "Zones" }

-- The files a locale has, by namespace: { ns = { path, ... } }.
local function filesOf(locale)
    local core = {}
    if locale ~= "esMX" then
        for _, name in ipairs(UI) do core[#core + 1] = name end
    else
        core[1] = "Main"
    end
    for _, name in ipairs(NAMES) do core[#core + 1] = name end
    local out = { Carbonite = {} }
    for _, name in ipairs(core) do
        out.Carbonite[#out.Carbonite + 1] = "Carbonite/Locales/" .. locale .. "/" .. name .. ".lua"
    end
    for mod, ns in pairs(MODULES) do
        out[ns] = (locale ~= "esMX" or mod == "Carbonite.Quests") and { mod .. "/Locales/" .. locale .. ".lua" } or {}
    end
    return out
end

-- Runs the files of `locale` as the `client` would: { ns = { key = text } }.
local function run(locale, client)
    local out = {}
    for ns, files in pairs(filesOf(locale)) do
        local L = {}
        out[ns] = L
        for _, path in ipairs(files) do
            local env = setmetatable({
                GetLocale = function() return client end,
                LibStub = function()
                    return { NewLocale = function(_, app, loc)
                        expect(app).toBe(ns)
                        if loc ~= "enUS" and loc ~= client then return nil end
                        return setmetatable({}, { __newindex = function(_, k, v) L[k] = v == true and k or v end })
                    end }
                end,
            }, { __index = _G })
            local chunk = assert(loadstring((loader.read(path):gsub("^\239\187\191", "")), "=" .. path))
            setfenv(chunk, env)
            chunk()
        end
    end
    return out
end

local function count(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

local EN, ES, MX = run("enUS", "enUS"), run("esES", "esES"), run("esMX", "esMX")

-- Markers the code fills in or draws, in order: %s, %.1f, |cffrrggbb, |r.
local function markers(text)
    local out = {}
    for mark in text:gsub("%%%%", ""):gmatch("%%[-%d.]*%a") do out[#out + 1] = mark end
    for color in text:gmatch("|c%x%x%x%x%x%x%x%x") do out[#out + 1] = color end
    out[#out + 1] = select(2, text:gsub("|r", "")) .. "r"
    out[#out + 1] = select(2, text:gsub("\n", "")) .. "n"
    return table.concat(out, " ")
end

-- Dates change the order of the day, and chat patterns are not format strings.
local function isDateOrPattern(key)
    return key:find("%m/%d", 1, true) or key:find("(%d+)", 1, true)
end

describe("espanhol", function()
    it("os arquivos esES valem para os dois clientes, e só para eles", function()
        local mx = run("esES", "esMX")
        for _, ns in pairs({ "Carbonite", "Carbonite.Quest", "Carbonite.Notes", "Carbonite.Warehouse", "Carbonite.Info" }) do
            expect(count(ES[ns]) > 0).toBe(true)
            for _, text in ipairs({ "Cancel", "Delete" }) do expect(mx[ns][text]).toBe(ES[ns][text]) end
        end
        expect(mx.Carbonite["Options..."]).toBe("Opciones...")
        for _, set in pairs(run("esES", "ptBR")) do expect(count(set)).toBe(0) end
        for _, set in pairs(run("esMX", "esES")) do expect(count(set)).toBe(0) end
    end)

    it("os marcadores de formato e as cores são os do inglês, na mesma ordem", function()
        local bad = {}
        for _, set in ipairs({ ES, MX }) do
            for ns, L in pairs(set) do
                for key, text in pairs(L) do
                    local en = EN[ns][key]
                    if type(text) == "string" and type(en) == "string" and not isDateOrPattern(key)
                        and markers(en) ~= markers(text) then
                        bad[#bad + 1] = ns .. ": " .. text
                    end
                end
            end
        end
        table.sort(bad)
        expect(table.concat(bad, "\n")).toBe("")
    end)

    it("as datas vêm com o dia antes do mês", function()
        expect(ES.Carbonite["%m/%d/%y"]).toBe("%d/%m/%y")
        expect(ES.Carbonite["%m/%d/%y %H:%M"]).toBe("%d/%m/%y %H:%M")
        expect(ES["Carbonite.Quest"]["%m/%d %H:%M:%S"]).toBe("%d/%m %H:%M:%S")
        expect(ES["Carbonite.Info"]["%a %m/%d %I:%M %p"]).toBe("%a %d/%m %H:%M")
    end)

    it("esMX só tem chaves do inglês e, nos textos da interface, só o que muda do esES", function()
        local extra, same = {}, {}
        for ns, L in pairs(MX) do
            for key in pairs(L) do
                if EN[ns][key] == nil then extra[#extra + 1] = ns .. ": " .. key end
            end
        end
        local function ui(path, ns)
            for key, value in loader.read(path):gmatch('L%["([^\n]-)"%] = "([^\n]-)"\r?\n') do
                key = key:gsub('\\"', '"')
                if ES[ns][key] == value then same[#same + 1] = ns .. ": " .. key end
            end
        end
        ui("Carbonite/Locales/esMX/Main.lua", "Carbonite")
        ui("Carbonite/Locales/esMX/Dungeons.lua", "Carbonite")
        ui("Carbonite.Quests/Locales/esMX.lua", "Carbonite.Quest")
        expect(table.concat(extra, "\n")).toBe("")
        expect(table.concat(same, "\n")).toBe("")
    end)

    it("masmorra é mazmorra no esES e calabozo no esMX", function()
        local left = {}
        for ns, L in pairs(ES) do
            for key, text in pairs(L) do
                -- The Stockade is "Las Mazmorras" in both clients.
                if type(text) == "string" and not key:find("^%l+:%d") and key ~= "The Stockade"
                    and text:lower():find("mazmorra")
                    and (MX[ns][key] or text):lower():find("mazmorra") then
                    left[#left + 1] = ns .. ": " .. key
                end
            end
        end
        table.sort(left)
        expect(table.concat(left, "\n")).toBe("")
        expect(ES.Carbonite["Dungeons"]).toBe("Mazmorras")
        expect(MX.Carbonite["Dungeons"]).toBe("Calabozos")
    end)

    it("os arquivos com nomes de masmorras entram na carga dos dois idiomas", function()
        for _, locale in ipairs({ "esES", "esMX" }) do
            expect(loader.read("Carbonite/Locales/" .. locale .. "/" .. locale .. ".xml")).toContain('file="Dungeons.lua"')
        end
        expect(ES.Carbonite["dungeon:409"]).toBe("Núcleo de Magma")
        expect(ES.Carbonite["dungeon:900001"]).toBe("La Ciudad Sumergida")
        expect(MX.Carbonite["dungeon:900001"]).toBe("La Ciudad Anegada")
    end)

    it("todo arquivo de idioma citado nos XML existe, e o contrário", function()
        for _, dir in ipairs({ "Carbonite/Locales/esES/esES.xml", "Carbonite/Locales/esMX/esMX.xml",
            "Carbonite.Quests/Locales/locales.xml", "Carbonite.Notes/Locales/locales.xml",
            "Carbonite.Warehouse/Locales/locales.xml", "Carbonite.Info/Locales/locales.xml" }) do
            local listed, base = {}, dir:match("^(.*)/")
            for name in loader.read(dir):gmatch('file="([^"]+)"') do
                listed[name] = true
                expect(#loader.read(base .. "/" .. name) > 0).toBe(true)
            end
            local p = io.popen('ls "' .. base .. '"')
            for name in p:lines() do
                if name:find("%.lua$") then expect(listed[name]).toBe(true) end
            end
            p:close()
        end
    end)
end)

describe("espanhol no jogo", function()
    local function gather(lang)
        local env = wow.env()
        local L = wow.locale(lang, { "Main", "Guide", "HarvestNodes" })
        env.LibStub = function() return { GetLocale = function() return L end } end
        env.Nx = { db = { profile = { Debug = { DBGather = false } } } }
        loader.run(env, "Carbonite/Modules/Gather/GatherStorage.lua")
        return env.Nx, L
    end
    local function indexOf(list, name)
        for i, v in ipairs(list) do if v[3] == name then return i end end
    end

    it("a coleta reconhece as ervas e os veios, também os cobertos de gosma", function()
        for lang, covered in pairs({ esES = "Filón de plata cubierto de moco", esMX = "Veta de plata cubierta de moco" }) do
            local Nx, L = gather(lang)
            local M = Nx.GatherInfo.M
            expect(Nx:HerbNameToId("Flor de paz")).toBe(indexOf(Nx.GatherInfo.H, L["Peacebloom"]))
            expect(Nx:IsGathering("Filón de cobre")).toBe(L["Mining"])
            expect(Nx:MineNameToId("Filón de cobre")).toBe(indexOf(M, L["Copper Vein"]))
            expect(Nx:MineNameToId(covered)).toBe(indexOf(M, L["Silver Vein"]))
            expect(Nx:MineNameToId("Filón de torio cubierto de moco")).toBe(indexOf(M, L["Small Thorium Vein"]))
        end
    end)

    it("as palavras do guarda da cidade acham o tipo do Guia", function()
        local env = wow.lenientEnv()
        local L = wow.locale("esES", { "Guide" })
        env.LibStub = function() return { GetLocale = function() return L end } end
        env.C_GossipInfo = nil
        local data = {}
        for _, key in ipairs({ "Banker", "Innkeeper", "Auctioneer", "Flight Master", "Mailbox" }) do
            data[L[key]] = { Mode = 32, [1454] = "2,1,1" }
        end
        env.Nx = wow.namespace({ Map = { RMapId = 1454 }, GuideData = data })
        loader.run(env, "Carbonite/Modules/Map/GuardRoute.lua")
        local GR = env.Carbonite.Modules.Map.GuardRoute
        expect(GR:GuideKey("El banco")).toBe("Banquero")
        expect(GR:GuideKey("La posada")).toBe("Tabernero")
        expect(GR:GuideKey("La casa de subastas")).toBe("Subastador")
        expect(GR:GuideKey("El buzón")).toBe("Buzón")
        expect(GR:GuideKey("El maestro de grifos")).toBe("Maestro de vuelo")
        expect(GR:GuideKey("El maestro jinete del viento")).toBe("Maestro de vuelo")
    end)

    it("/carb ayuda mostra a ajuda", function()
        expect(loader.read("Carbonite/Core/SlashCommands.lua"):find("ayuda = true", 1, true) ~= nil).toBe(true)
    end)
end)
