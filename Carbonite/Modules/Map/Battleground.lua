-- Carbonite | Modules / Map / Battleground
-- Owns battleground / instance-type detection. The old code peppered
-- IsBattleGroundMap / IsMicroDungeon / IsScenario / GCMI_OVERRIDE
-- across NxMap and checked the global Nx.InBG / Nx.inBG flag ad hoc.
-- This class is one place those answers live, plus a single event
-- listener that keeps Nx.InBG in sync via PLAYER_ENTERING_WORLD.
--
--   Battleground:IsBGMap(mapID)        -> bool
--   Battleground:IsMicroDungeon(mapID) -> bool
--   Battleground:IsScenario(mapID)     -> bool
--   Battleground:GetShortName(mapID)   -> "AB", "WSG", etc.
--   Battleground:GetOverrideMapID(id)  -> overrideMapWorldId or id
--   Battleground:IsInBG()              -> bool, mirrors Nx.InBG
--   Battleground:Refresh()             -> recompute Nx.InBG now
--   Battleground:GetFlag(i, mapID)     -> x, y, texture of a flag, or nil
--   Battleground:DrawFlags(map, mapID) -> draws the flags on Carbonite's map
--
-- Nx.InBG is only a yes/no flag. The map id of the battleground the
-- player entered is Nx.InBGMapId, kept by Nx.Map:Update (MapEngine).

local Carbonite = _G.Carbonite
local Battleground = {}
Carbonite.Modules.Map.Battleground = Battleground

local function NxMap() return _G.Nx and _G.Nx.Map end

-- micro-dungeon mapType is 5 in Enum.UIMapType.Micro
local UIMAP_TYPE_MICRO = 5

local microCache = {}

function Battleground:IsBGMap(mapID)
    local m = NxMap()
    if not m or not m.MapWorldInfo or not m.MapWorldInfo[mapID] then return false end
    return m.MapWorldInfo[mapID].Short ~= nil
end

function Battleground:IsMicroDungeon(mapID)
    -- Forever gives no map id inside dungeons; C_Map.GetMapInfo(nil) raises an error.
    if mapID == nil then return false end
    if microCache[mapID] ~= nil then return microCache[mapID] end
    local info = _G.C_Map and _G.C_Map.GetMapInfo and _G.C_Map.GetMapInfo(mapID)
    local enum = _G.Enum and _G.Enum.UIMapType
    local micro = enum and enum.Micro or UIMAP_TYPE_MICRO
    local isMicro = info and info.mapType == micro or false
    microCache[mapID] = isMicro
    return isMicro
end

function Battleground:IsScenario(mapID)
    local m = NxMap()
    if not m or not _G.GetInstanceInfo then return false end
    local _, _, difficultyIndex = _G.GetInstanceInfo()
    if m.GetCurrentMapId and m:GetCurrentMapId() == mapID and difficultyIndex == 1 then
        return true
    end
    return false
end

function Battleground:GetShortName(mapID)
    local m = NxMap()
    return m and m.MapWorldInfo and m.MapWorldInfo[mapID] and m.MapWorldInfo[mapID].Short or nil
end

function Battleground:GetOverrideMapID(mapID)
    if not mapID then return mapID end
    local zone = Carbonite.Modules.Map.ZoneIterator
    if zone then
        local info = zone:GetZone(mapID)
        if info and info.overrideMapWorldId then return info.overrideMapWorldId end
    end
    return mapID
end

function Battleground:IsInBG()
    return _G.Nx and _G.Nx.InBG == true
end

-- A battleground flag (Warsong Gulch, Eye of the Storm...) on the map
-- `mapID`: x, y in 0..1 and the texture, or nil when it is not on that map.
-- Modern clients only have C_PvP.GetBattlefieldFlagPosition(index, uiMapID),
-- whose texture is a file ID. There the old global GetBattlefieldFlagPosition
-- does not exist, and calling it threw an error on every map update while a
-- flag was carried (#349). It stays for the clients that still have it, with
-- a texture name in Interface\WorldStateFrame. Any failure draws nothing.
function Battleground:GetFlag(index, mapID)
    local pvp = _G.C_PvP
    local ok, x, y, tex
    if pvp and pvp.GetBattlefieldFlagPosition then
        if type(mapID) ~= "number" then return nil end
        ok, x, y, tex = pcall(pvp.GetBattlefieldFlagPosition, index, mapID)
    elseif _G.GetBattlefieldFlagPosition then
        ok, x, y, tex = pcall(_G.GetBattlefieldFlagPosition, index)
        if ok and type(tex) == "string" and tex ~= "" then
            tex = "Interface\\WorldStateFrame\\" .. tex
        end
    end
    if not ok or type(x) ~= "number" or type(y) ~= "number"
        or (x == 0 and y == 0) or tex == nil or tex == "" then
        return nil
    end
    return x, y, tex
end

-- Draws the battleground flags on Carbonite's map (Nx.Map:Update): one icon
-- per flag, carried or dropped, at its place in the world.
function Battleground:DrawFlags(map, mapID)
    local count = _G.GetNumBattlefieldFlagPositions
    local n = count and tonumber((count())) or 0
    for i = 1, n do
        local x, y, tex = self:GetFlag(i, mapID)
        if x then
            local icon = map:GetIcon(3)
            local wx, wy = map:GetWorldPos(mapID, x * 100, y * 100)
            local size = 32 * (map.ScaleDraw or 1)
            map:ClipFrameWChop(icon, wx, wy, size, size)
            icon.texture:SetTexture(tex)
        end
    end
end

-- Recompute Nx.InBG from the live instance type. Called from the
-- listener registered below; safe to invoke from outside too.
function Battleground:Refresh()
    local Nx = _G.Nx
    if not Nx then return end
    if not _G.GetInstanceInfo then return end
    local _, instanceType = _G.GetInstanceInfo()
    Nx.InBG = (instanceType == "pvp" or instanceType == "arena")
    Carbonite.Core.EventBus:Fire("BG_STATE_CHANGED", Nx.InBG)
end

-- Single listener for BG transitions. Subscribed at addon enable.
local function bindListener()
    local frame = CreateFrame("Frame", "CarbBattlegroundListener")
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    frame:SetScript("OnEvent", function() Battleground:Refresh() end)
    Battleground:Refresh()
end

local function rewireLegacy()
    local m = NxMap()
    if not m then return end
    m.IsBattleGroundMap = function(_, mapID) return Battleground:IsBGMap(mapID) end
    m.IsMicroDungeon    = function(_, mapID) return Battleground:IsMicroDungeon(mapID) end
    m.IsScenario        = function(_, mapID) return Battleground:IsScenario(mapID) end
    m.GetShortName      = function(_, mapID) return Battleground:GetShortName(mapID) end
    m.GCMI_OVERRIDE     = function(_, mapID) return Battleground:GetOverrideMapID(mapID) end
    m.DrawBattlefieldFlags = function(map, mapID) return Battleground:DrawFlags(map, mapID) end
end

Carbonite.Core.EventBus:Subscribe("CARBONITE_LOADED", rewireLegacy)
Carbonite.Core.EventBus:Subscribe("CARBONITE_ENABLE", function() rewireLegacy(); bindListener() end)
