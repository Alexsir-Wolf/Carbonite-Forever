if ( GetLocale() ~= "esMX" ) then
	return;
end

local L = LibStub("AceLocale-3.0"):NewLocale("Carbonite", "esMX")
if not L then return end

-- General Nodes
L["Artifact"] = "Artefacto"
L["Ooze Covered"] = true

-- Herbs
L["Adder's Tongue"] = true
L["Ancient Lichen"] = true
L["Arthas' Tears"] = "Lágrimas de Arthas"
L["Azshara's Veil"] = true
L["Black Lotus"] = "Loto negro"
L["Blindweed"] = "Carolina"
L["Bloodthistle"] = true
L["Briarthorn"] = "Brezospina"
L["Bruiseweed"] = "Hierba cardenal"
L["Chameleon Lotus"] = true
L["Cinderbloom"] = true
L["Dragon's Teeth"] = true
L["Dreamfoil"] = "Hojasueño"
L["Dreaming Glory"] = true
L["Earthroot"] = "Raíz de tierra"
L["Fadeleaf"] = "Pálida"
L["Felweed"] = true
L["Firebloom"] = "Flor de fuego"
L["Firethorn"] = true
L["Fireweed"] = true
L["Flame Cap"] = true
L["Fool's Cap"] = true
L["Frost Lotus"] = true
L["Frostweed"] = true
L["Frozen Herb"] = true
L["Ghost Mushroom"] = "Champiñón fantasma"
L["Glowcap"] = true
L["Goldclover"] = true
L["Golden Lotus"] = "Loto Dorado"
L["Golden Sansam"] = "Sansam dorado"
L["Goldthorn"] = "Espina de oro"
L["Gorgrond Flytrap"] = true
L["Grave Moss"] = "Musgo de tumba"
L["Green Tea Leaf"] = "Hoja de té verde"
L["Gromsblood"] = "Gromsanguina"
L["Heartblossom"] = true
L["Icecap"] = "Setelo"
L["Icethorn"] = true
L["Khadgar's Whisker"] = "Mostacho de Khadgar"
L["Kingsblood"] = "Sangrerregia"
L["Lichbloom"] = true
L["Liferoot"] = "Vidarraíz"
L["Mageroyal"] = "Marregal"
L["Mana Thistle"] = true
L["Mountain Silversage"] = "Salviargenta de montaña"
L["Nagrand Arrowbloom"] = true
L["Netherbloom"] = true
L["Netherdust Bush"] = true
L["Nightmare Vine"] = true
L["Peacebloom"] = "Flor de paz"
L["Purple Lotus"] = "Loto cárdeno"
L["Ragveil"] = true
L["Rain Poppy"] = true
L["Sha-Touched Herb"] = true
L["Silkweed"] = true
L["Silverleaf"] = "Hojaplata"
L["Snow Lily"] = true
L["Sorrowmoss"] = true
L["Starflower"] = true
L["Stormvine"] = true
L["Stranglekelp"] = "Alga estranguladora"
L["Sungrass"] = "Solea"
L["Talador Orchid"] = true
L["Talandra's Rose"] = true
L["Terocone"] = true
L["Tiger Lily"] = true
L["Twilight Jasmine"] = true
L["Whiptail"] = true
L["Wild Steelbloom"] = "Acérita salvaje"
L["Withered Herb"] = true
-- Legion Herbs
L["Aethril"] = true
L["Dreamleaf"] = true
L["Felwort"] = true
L["Fjarnskaggl"] = true
L["Foxflower"] = true
L["Starlight Rose"] = true
-- 7.3 Changes
L["Astral Glory"] = true

-- Mines
L["Adamantite Deposit"] = true
L["Ancient Gem Vein"] = true
L["Blackrock Deposit"] = true
L["Cobalt Deposit"] = true
L["Copper Vein"] = "Filón de cobre"
L["Dark Iron Deposit"] = "Depósito de hierro negro"
L["Elementium Vein"] = true
L["Fel Iron Deposit"] = true
L["Ghost Iron Deposit"] = true
L["Gold Vein"] = "Filón de oro"
L["Incendicite Mineral Vein"] = "Filón de incendicita"
L["Indurium Mineral Vein"] = "Filón de indurio"
L["Iron Deposit"] = "Depósito de hierro"
L["Khorium Vein"] = true
L["Kyparite Deposit"] = true
L["Large Obsidian Chunk"] = "Fragmento grande de obsidiana"
L["Lesser Bloodstone Deposit"] = "Depósito de sangrita inferior"
L["Mithril Deposit"] = "Depósito de mitril"
L["Nethercite Deposit"] = true
L["Obsidium Deposit"] = true
L["Pyrite Deposit"] = true
L["Rich Adamantite Deposit"] = true
L["Rich Blackrock Deposit"] = true
L["Rich Cobalt Deposit"] = true
L["Rich Elementium Vein"] = true
L["Rich Ghost Iron Deposit"] = true
L["Rich Kyparite Deposit"] = true
L["Rich Obsidium Deposit"] = true
L["Rich Pyrite Deposit"] = true
L["Rich Saronite Deposit"] = true
L["Rich Thorium Vein"] = "Filón de torio enriquecido"
L["Rich Trillium Vein"] = true
L["Rich True Iron Deposit"] = true
L["Saronite Deposit"] = true
L["Silver Vein"] = "Filón de plata"
L["Small Obsidian Chunk"] = "Fragmento pequeño de obsidiana"
L["Small Thorium Vein"] = "Filón pequeño de torio"
L["Smoldering True Iron Deposit"] = true
L["Thorium Vein"] = true -- Used for Ooze covered even tho it's not a real node
L["Tin Vein"] = "Filón de estaño"
L["Titanium Vein"] = true
L["Trillium Vein"] = true
L["True Iron Deposit"] = true
L["Truesilver Deposit"] = "Depósito de veraplata"
--Legion Mines
L["Felslate Deposit"] = true
L["Felslate Seam"] = true
L["Living Felslate"] = true
L["Leystone Deposit"] = true
L["Leystone Seam"] = true
L["Living Leystone"] = true
-- 7.3 change
L["Empyrium Deposit"] = true
L["Rich Empyrium Deposit"] = true
L["Empyrium Seam"] = true

-- WoW Forever
L["Small Timber"] = "Madera pequeña"
L["Medium Timber"] = "Madera mediana"
L["Large Timber"] = "Madera grande"
L["Timber"] = "Madera"
L["Logging"] = "Tala"
L["Wintersbite"] = "Invernalia"
L["Plaguebloom"] = "Flor de plaga"
L["Ooze Covered Silver Vein"] = "Veta de plata cubierta de moco"
L["Ooze Covered Gold Vein"] = "Veta de oro cubierta de moco"
L["Ooze Covered Mithril Deposit"] = "Depósito de mitril cubierto de moco"
L["Ooze Covered Truesilver Deposit"] = "Depósito de veraplata cubierto de moco"
L["Ooze Covered Thorium Vein"] = "Filón de torio cubierto de moco"
L["Ooze Covered Rich Thorium Vein"] = "Filón de torio enriquecido cubierto de moco"
