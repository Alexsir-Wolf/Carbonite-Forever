-- Coverage: every interface text of enUS has a pt-BR (#50) and a Spanish translation (#397).
-- The esES files serve the esMX client too.
-- Zones, FlightMasters and HarvestNodes are names from the game client: they are translated
-- where the translated name is known and otherwise fall back to English.

local UI = { "Bindings", "Com", "Guide", "Main", "Map", "Options" }
local MODULES = { "Carbonite.Quests", "Carbonite.Notes", "Carbonite.Info", "Carbonite.Warehouse" }

local function keys(files)
    local out = {}
    for _, path in ipairs(files) do
        for line in loader.read(path):gmatch("[^\n]+") do
            local key, value = line:match('^%s*L%["(.*)"%]%s*=%s*(.-)%s*$')
            if key then out[key] = value end
        end
    end
    return out
end

local function untranslated(enFiles, files)
    local en, tr = keys(enFiles), keys(files)
    local missing = {}
    for key in pairs(en) do
        local value = tr[key]
        if value == nil or value == "true" then missing[#missing + 1] = key end
    end
    table.sort(missing)
    return table.concat(missing, " | ")
end

for _, locale in ipairs({ "ptBR", "esES" }) do
    describe("tradução " .. locale, function()
        it("cobre todos os textos da interface do Carbonite", function()
            local en, tr = {}, {}
            for _, name in ipairs(UI) do
                en[#en + 1] = "Carbonite/Locales/enUS/" .. name .. ".lua"
                tr[#tr + 1] = "Carbonite/Locales/" .. locale .. "/" .. name .. ".lua"
            end
            expect(untranslated(en, tr)).toBe("")
        end)

        for _, mod in ipairs(MODULES) do
            it("cobre todos os textos de " .. mod, function()
                expect(untranslated({ mod .. "/Locales/enUS.lua" }, { mod .. "/Locales/" .. locale .. ".lua" })).toBe("")
            end)
        end
    end)
end
