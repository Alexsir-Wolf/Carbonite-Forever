-- Carbonite.Quests | WorldQuestNone
-- WoW: Forever (vanilla) has no world quests, so its TOC loads this file in
-- place of WorldQuestWindow.lua (#359). The rest of the Quests addon still
-- calls the list, which does nothing here. The window never opened on the
-- Forever anyway: WorldQuestWindow's IsAvailable() asks for retail.
-- The quest offers on the map, which also lived in WorldQuestWindow.lua,
-- are in QuestOffers.lua and still load here.

local Nx = _G.Nx
Nx.Quest = Nx.Quest or {}
Nx.Quest.WQList = Nx.Quest.WQList or {}

local WQList = Nx.Quest.WQList

function WQList:IsAvailable() return false end
function WQList:Open() end
function WQList:Show() end
function WQList:Update() end
