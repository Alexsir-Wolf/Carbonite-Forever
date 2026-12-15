-- Carbonite.Quests | QuestOffers
-- Quest offers on the map (the "Show quest offers on map" option) and the
-- related offers in Quest Hub tooltips. This lived at the end of
-- WorldQuestWindow.lua and moved here so the Forever, whose TOC no longer
-- loads the world-quest list (#359), keeps it. Every client loads this file.

local L = LibStub("AceLocale-3.0"):GetLocale("Carbonite.Quest", true)

local Nx = _G.Nx
if not Nx then return end
Nx.Quest = Nx.Quest or {}

local C_QuestLog = _G.C_QuestLog
local C_QuestInfoSystem = _G.C_QuestInfoSystem
local Enum = _G.Enum
local GetTime = _G.GetTime
local format = string.format
local ipairs = ipairs
local pairs = pairs

-------------------------------------------------------------------------------
-- QUEST HUB TOOLTIP SUPPORT
-- Functions to display related quest offers for Quest Hub POIs
-------------------------------------------------------------------------------

---
-- Get quest offers related to a Quest Hub POI
-- @param mapID         The map ID to get quest offers for
-- @param hubAreaPoiID  The areaPoiID of the Quest Hub
-- @return              Table of related quest offers {questID = questInfo, ...}
--
function Nx.Quest:GetRelatedQuestOffersForHub(mapID, hubAreaPoiID)
    if not mapID or not hubAreaPoiID then
        return {}
    end

    -- Check if required APIs exist
    if not C_QuestLine or not C_QuestLine.GetAvailableQuestLines then
        return {}
    end
    if not C_QuestHub or not C_QuestHub.IsQuestCurrentlyRelatedToHub then
        return {}
    end

    local relatedQuests = {}

    -- Get available quest lines for the map
    local questLines = C_QuestLine.GetAvailableQuestLines(mapID)
    if questLines then
        for _, questLineInfo in ipairs(questLines) do
            if questLineInfo.questID then
                -- Check if this quest is related to the hub
                local isRelated = C_QuestHub.IsQuestCurrentlyRelatedToHub(questLineInfo.questID, hubAreaPoiID)
                if isRelated then
                    relatedQuests[questLineInfo.questID] = {
                        questID = questLineInfo.questID,
                        questName = questLineInfo.questName,
                        questLineID = questLineInfo.questLineID,
                        questLineName = questLineInfo.questLineName,
                        isLegendary = questLineInfo.isLegendary,
                        isCampaign = questLineInfo.isCampaign,
                        isImportant = questLineInfo.isImportant,
                    }
                end
            end
        end
    end

    return relatedQuests
end

---
-- Add Quest Hub related quests to a tooltip
-- @param tooltip       The GameTooltip to add to
-- @param mapID         The map ID
-- @param hubAreaPoiID  The areaPoiID of the Quest Hub
-- @return              Number of quests added
--
function Nx.Quest:AddQuestHubTooltipData(tooltip, mapID, hubAreaPoiID)
    if not tooltip or not mapID or not hubAreaPoiID then
        return 0
    end

    local relatedQuests = self:GetRelatedQuestOffersForHub(mapID, hubAreaPoiID)

    -- Count quests
    local questCount = 0
    for _ in pairs(relatedQuests) do
        questCount = questCount + 1
    end

    if questCount == 0 then
        return 0
    end

    -- Add header
    GameTooltip_AddBlankLineToTooltip(tooltip)
    if QUEST_HUB_TOOLTIP_AVAILABLE_QUESTS_HEADER then
        GameTooltip_AddHighlightLine(tooltip, QUEST_HUB_TOOLTIP_AVAILABLE_QUESTS_HEADER)
    else
        GameTooltip_AddHighlightLine(tooltip, L["Available Quests:"])
    end

    -- Add quest names (limit to 5)
    local displayed = 0
    local maxDisplay = 5

    -- Sort quests by priority (Campaign > Important > Legendary > Normal)
    local sortedQuests = {}
    for questID, questInfo in pairs(relatedQuests) do
        table.insert(sortedQuests, questInfo)
    end
    table.sort(sortedQuests, function(a, b)
        -- Campaign first
        if a.isCampaign ~= b.isCampaign then
            return a.isCampaign
        end
        -- Then Important
        if a.isImportant ~= b.isImportant then
            return a.isImportant
        end
        -- Then Legendary
        if a.isLegendary ~= b.isLegendary then
            return a.isLegendary
        end
        -- Then alphabetical
        return (a.questName or "") < (b.questName or "")
    end)

    for _, questInfo in ipairs(sortedQuests) do
        if displayed < maxDisplay then
            local questName = questInfo.questName or ("Quest " .. questInfo.questID)
            local prefix = ""
            if questInfo.isCampaign then
                prefix = "|cFFFFD100" -- Gold for campaign
            elseif questInfo.isImportant then
                prefix = "|cFFFF8000" -- Orange for important
            elseif questInfo.isLegendary then
                prefix = "|cFFFF8000" -- Orange for legendary
            else
                prefix = "|cFFFFFFFF" -- White for normal
            end
            GameTooltip_AddNormalLine(tooltip, prefix .. "  " .. questName .. "|r")
            displayed = displayed + 1
        end
    end

    -- Show overflow count
    if questCount > maxDisplay then
        local remaining = questCount - maxDisplay
        if QUEST_HUB_TOOLTIP_MORE_QUESTS_REMAINING then
            GameTooltip_AddNormalLine(tooltip, QUEST_HUB_TOOLTIP_MORE_QUESTS_REMAINING:format(remaining))
        else
            GameTooltip_AddNormalLine(tooltip, "  +" .. format(L["%d more quests"], remaining))
        end
    end

    return questCount
end

-------------------------------------------------------------------------------
-- QUEST OFFER MAP ICONS
-- Functions to display quest offers on the Carbonite map
-------------------------------------------------------------------------------

-- Quest offer icon atlas based on classification
local questOfferAtlas = {
    Normal = "QuestNormal",
    Questline = "QuestNormal",
    Recurring = "UI-QuestPoiRecurring-QuestBang",
    Meta = "quest-wrapper-available",
    Calling = "Quest-DailyCampaign-Available",
    Campaign = "Quest-Campaign-Available",
    Legendary = "UI-QuestPoiLegendary-QuestBang",
    Important = "importantavailablequesticon",
}

-- Cache for quest offers
Nx.Quest.QuestOfferCache = nil
Nx.Quest.QuestOfferCacheMapID = nil
Nx.Quest.QuestOfferCacheTime = 0

function Nx.Quest:ClearQuestOfferCache()
    self.QuestOfferCache = nil
    self.QuestOfferCacheMapID = nil
    self.QuestOfferCacheTime = 0
end

local function IsInstanceQuestIconContext(mapID)
    return Nx.Map and Nx.Map.IsInstanceDisplayContext
        and Nx.Map:IsInstanceDisplayContext(mapID) or false
end

---
-- Get all quest offers for a map
-- @param mapID  The map ID to get quest offers for
-- @return       Table of quest offers {questID = questInfo, ...}
--
function Nx.Quest:GetQuestOffersForMap(mapID)
    if not mapID or IsInstanceQuestIconContext(mapID) then
        return {}
    end

    -- Check if required APIs exist
    if not C_QuestLine or not C_QuestLine.GetAvailableQuestLines then
        return {}
    end

    -- Use cache if valid (same map, less than 2 seconds old)
    local now = GetTime()
    if self.QuestOfferCache and self.QuestOfferCacheMapID == mapID and (now - self.QuestOfferCacheTime) < 2 then
        return self.QuestOfferCache
    end

    local questOffers = {}

    -- Get quest hubs for the map to filter out hub-related quests (unless toggled on)
    local questHubIds = {}
    local toggledHubs = Nx.Map and Nx.Map.QuestHubToggles or {}
    if C_AreaPoiInfo and C_AreaPoiInfo.GetQuestHubsForMap then
        local hubs = C_AreaPoiInfo.GetQuestHubsForMap(mapID)
        if hubs then
            for _, hubAreaPoiID in ipairs(hubs) do
                local hubKey = mapID .. "_" .. hubAreaPoiID
                -- Only add to filter if hub is NOT toggled on
                if not toggledHubs[hubKey] then
                    questHubIds[hubAreaPoiID] = true
                end
            end
        end
    end

    -- Helper function to check if quest is related to any non-toggled hub
    -- If a hub is toggled on, we want to show its quests, so don't filter them out
    local function isQuestRelatedToNonToggledHub(questID)
        if not C_QuestHub or not C_QuestHub.IsQuestCurrentlyRelatedToHub then
            return false
        end
        for hubAreaPoiID in pairs(questHubIds) do
            if C_QuestHub.IsQuestCurrentlyRelatedToHub(questID, hubAreaPoiID) then
                return true
            end
        end
        return false
    end

    -- Get available quest lines for the map
    local questLines = C_QuestLine.GetAvailableQuestLines(mapID)
    if questLines then
        for _, info in ipairs(questLines) do
            -- C_QuestLine.GetAvailableQuestLines returns every node
            -- in every quest line known for this map — including
            -- accepted quests (inProgress=true) and mid-line nodes
            -- (isQuestStart=false). Only ones that are actually a
            -- "new quest available to pick up here" deserve the
            -- yellow ! marker. isQuestStart may not exist on older
            -- flavors (MoP Classic etc.) — treat nil as "yes,
            -- counts as a start" so we don't filter everything out.
            -- (isAccountCompleted means the player has done it
            -- before on this account — not relevant for a fresh
            -- character, so don't filter on that.)
            local isStart = info.isQuestStart
            if isStart == nil then isStart = true end
            if info.questID and isStart and not info.inProgress then
                -- Skip quests that are related to a non-toggled Quest Hub (they'll show in hub tooltip)
                -- If a hub is toggled on (expanded), show its quests on the map
                if not isQuestRelatedToNonToggledHub(info.questID) then
                    -- Get quest classification
                    local questClassification = nil
                    if C_QuestInfoSystem and C_QuestInfoSystem.GetQuestClassification then
                        questClassification = C_QuestInfoSystem.GetQuestClassification(info.questID)
                    end
                    
                    -- Determine atlas icon
                    local atlas = "QuestNormal"
                    local priority = 1
                    if questClassification then
                        if questClassification == Enum.QuestClassification.Legendary then
                            atlas = questOfferAtlas.Legendary
                            priority = 6
                        elseif questClassification == Enum.QuestClassification.Important then
                            atlas = questOfferAtlas.Important
                            priority = 7
                        elseif questClassification == Enum.QuestClassification.Campaign then
                            atlas = questOfferAtlas.Campaign
                            priority = 5
                        elseif questClassification == Enum.QuestClassification.Calling then
                            atlas = questOfferAtlas.Calling
                            priority = 4
                        elseif questClassification == Enum.QuestClassification.Meta then
                            atlas = questOfferAtlas.Meta
                            priority = 3
                        elseif questClassification == Enum.QuestClassification.Recurring then
                            atlas = questOfferAtlas.Recurring
                            priority = 2
                        end
                    elseif info.isLegendary then
                        atlas = questOfferAtlas.Legendary
                        priority = 6
                    elseif info.isCampaign then
                        atlas = questOfferAtlas.Campaign
                        priority = 5
                    elseif info.isImportant then
                        atlas = questOfferAtlas.Important
                        priority = 7
                    end
                    
                    -- Check if quest should be hidden
                    local isHidden = false
                    if C_QuestLog and C_QuestLog.IsQuestTrivial then
                        isHidden = C_QuestLog.IsQuestTrivial(info.questID)
                    end
                    
                    -- Skip hidden quests unless tracking them
                    local skipHidden = isHidden and C_Minimap and C_Minimap.IsTrackingHiddenQuests and not C_Minimap.IsTrackingHiddenQuests()
                    if not skipHidden then
                        questOffers[info.questID] = {
                            questID = info.questID,
                            questName = info.questName,
                            questLineID = info.questLineID,
                            questLineName = info.questLineName,
                            isLegendary = info.isLegendary,
                            isCampaign = info.isCampaign,
                            isImportant = info.isImportant,
                            isHidden = isHidden,
                            x = info.x,
                            y = info.y,
                            atlas = atlas,
                            priority = priority,
                            floorLocation = info.floorLocation,
                        }
                    end
                end
            end
        end
    end

    -- Cache the results
    self.QuestOfferCache = questOffers
    self.QuestOfferCacheMapID = mapID
    self.QuestOfferCacheTime = now

    return questOffers
end

---
-- Update quest offer icons on the map
-- Called from map update loop
-- @param map  The Carbonite map object
--
function Nx.Quest:UpdateQuestOfferIcons(map)
    if not map or not Nx.qdb or not Nx.qdb.profile or not Nx.qdb.profile.Quest then
        return
    end

    -- Check if quest offer display is enabled
    if not Nx.qdb.profile.Quest.ShowQuestOffers then
        return
    end

    local mapID = map.MapId
    if not mapID then
        return
    end
    if IsInstanceQuestIconContext(mapID) then
        self:ClearQuestOfferCache()
        return
    end

    local questOffers = self:GetQuestOffersForMap(mapID)

    for questID, offer in pairs(questOffers) do
        if offer.x and offer.y then
            -- Get world position
            local wx, wy = map:GetWorldPos(mapID, offer.x * 100, offer.y * 100)
            
            -- Get icon frame
            local icon = map:GetIcon(1)

            -- 10-unit footprint (was 16) — ClipFrameTL multiplies by
            -- map.ScaleDraw so the previous 16 ended up huge at
            -- typical zoom levels. Half-offset keeps the icon
            -- centered on (wx, wy).
            if map:ClipFrameTL(icon, wx - 5, wy - 5, 10, 10, 0) then
                -- Set atlas texture
                if offer.atlas then
                    icon.texture:SetAtlas(offer.atlas)
                else
                    icon.texture:SetTexture("Interface\\Minimap\\ObjectIcons")
                    icon.texture:SetTexCoord(0.125, 0.25, 0, 0.25) -- Quest icon
                end
                
                -- Alpha for hidden quests
                if offer.isHidden then
                    icon.texture:SetVertexColor(1, 1, 1, 0.5)
                else
                    icon.texture:SetVertexColor(1, 1, 1, 1)
                end
                
                -- Set tooltip
                local tipText = offer.questName or ("Quest " .. questID)
                if offer.questLineName then
                    tipText = tipText .. "\n|cFF808080" .. offer.questLineName .. "|r"
                end
                if offer.isCampaign then
                    tipText = "|cFFFFD100[Campaign]|r " .. tipText
                elseif offer.isImportant then
                    tipText = "|cFFFF8000[Important]|r " .. tipText
                elseif offer.isLegendary then
                    tipText = "|cFFFF8000[Legendary]|r " .. tipText
                end
                
                icon.NxTip = tipText
                -- Use NXType 8500 range for quest offers (not 9000+ which is for active quests)
                -- This prevents IconOnEnter from treating these as active quest icons
                icon.NXType = 8500
                -- Mark as quest offer - set NXData to nil explicitly to clear stale data
                icon.NXData = nil
                -- Flag to prevent TooltipProcess from adding wrong quest data
                icon.NxQuestOffer = true
            end
        end
    end
end

---
-- Initialize quest offer display options
-- Called during quest system initialization
--
function Nx.Quest:InitQuestOfferOptions()
    -- Add default option if not exists
    if Nx.qdb and Nx.qdb.profile and Nx.qdb.profile.Quest then
        if Nx.qdb.profile.Quest.ShowQuestOffers == nil then
            Nx.qdb.profile.Quest.ShowQuestOffers = true
        end
    end
end
