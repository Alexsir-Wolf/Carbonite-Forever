-- Carbonite | Modules / Gather
-- Public class around the Carbonite gathering-node database. The
-- legacy code exposed it via Nx.GatherInfo (data) + a bag of
-- Nx:XxxNameToId / Nx:GatherXxx / Nx:GetGather / Nx:IsGathering
-- helpers. This module wraps those into a stable API, keeping the
-- legacy global as the source of truth so existing callers and
-- the data files keep working.
--
-- Public API:
--   Gather:Get(typ, id)               -> name, item, color    (legacy 3-tuple)
--   Gather:NameToID(typ, name)        -> id or nil
--   Gather:HerbNameToID(name)
--   Gather:MineNameToID(name)
--   Gather:IsGathering(spellName)     -> "Herb Gathering"/"Mining"/nil
--   Gather:RecordHerb(id, mapID, x, y, level)
--   Gather:RecordMine(id, mapID, x, y, level)
--   Gather:PlayerPos()                -> mapID, x, y, level of the player
--   Gather:GatheredHerb(name)         - record what the player just gathered
--   Gather:GatheredMine(name)           where the player stands (#359)
--   Gather:GatheredTimber(name)
--   Gather:GatheredOpen(typ)
--   Gather:GetMaxSkill()              -> per-client cap
--   Gather:ShouldShowNode(skill, exp) -> bool
--
-- `typ` is the legacy single-letter key: "H" = herbs, "M" = mines,
-- "L" = timber. Other letters can be added by the data files.

local Carbonite = _G.Carbonite

local Gather = {}
Carbonite.Modules = Carbonite.Modules or {}
Carbonite.Modules.Gather = Gather

local function nx() return _G.Nx end
local function info(typ)
    local n = nx()
    return n and n.GatherInfo and n.GatherInfo[typ]
end

-- ----------------------------------------------------------------
-- Lookups
-- ----------------------------------------------------------------

function Gather:Get(typ, id)
    local i = info(typ)
    if not i or not i[id] then return nil end
    local v = i[id]
    return v[3], v[2], v[1]
end

function Gather:NameToID(typ, name)
    local i = info(typ)
    if not i or not name then return nil end
    for k, v in ipairs(i) do
        if v[3] == name then return k end
    end
end

function Gather:HerbNameToID(name)
    return self:NameToID("H", name)
end

function Gather:MineNameToID(name)
    local n = nx()
    if not name then return nil end
    -- Mirror the legacy normalization: strip "Ooze Covered" prefix
    -- and translate the special "Thorium Vein" case.
    local L = n and n.L or nil
    if n and n.gsub then
        local oozePrefix = (L and L["Ooze Covered"] or "Ooze Covered") .. " "
        name = name:gsub(oozePrefix, "")
        if name == (L and L["Thorium Vein"] or "Thorium Vein") then
            name = (L and L["Small Thorium Vein"]) or "Small Thorium Vein"
        end
    end
    return self:NameToID("M", name)
end

-- ----------------------------------------------------------------
-- Spell -> category. Cached so per-pulse tradeskill checks stay
-- O(1) after first call.
-- ----------------------------------------------------------------

local spellCache = { H = nil, M = nil }

local function buildSpellCache(typ)
    spellCache[typ] = {}
    local i = info(typ) or {}
    for _, v in ipairs(i) do
        if type(v[3]) == "string" then spellCache[typ][v[3]] = true end
    end
end

function Gather:IsGathering(spellName)
    if type(spellName) ~= "string" then return nil end
    if not spellCache.H then buildSpellCache("H") end
    if not spellCache.M then buildSpellCache("M") end
    if spellCache.H[spellName] then return "Herb Gathering" end
    if spellCache.M[spellName] then return "Mining" end
end

-- Bust the cache; called when gather data is reloaded (rare).
function Gather:InvalidateCache()
    spellCache.H, spellCache.M = nil, nil
end

-- ----------------------------------------------------------------
-- Recording. Forwards to the legacy Nx:GatherHerb / Nx:GatherMine
-- because the storage layout lives there and is read by the map
-- renderer; we don't reimplement.
-- ----------------------------------------------------------------

function Gather:RecordHerb(id, mapID, x, y, level)
    local n = nx()
    if n and n.GatherHerb then n:GatherHerb(id, mapID, x, y, level) end
    Carbonite.Core.EventBus:Fire("GATHER_RECORDED", "herb", id, mapID, x, y)
end

function Gather:RecordMine(id, mapID, x, y, level)
    local n = nx()
    if n and n.GatherMine then n:GatherMine(id, mapID, x, y, level) end
    Carbonite.Core.EventBus:Fire("GATHER_RECORDED", "mine", id, mapID, x, y)
end

-- ----------------------------------------------------------------
-- What the player just gathered, recorded where the player stands.
-- It came from the Events module (AddHerb / AddMine / AddTimber /
-- AddOpen), which left the addon (#359): the event list
-- went with it, the recording stays.
-- ----------------------------------------------------------------

function Gather:PlayerPos()
    local Map = nx().Map
    local mapID = Map.GetPlayerMapAreaID and Map:GetPlayerMapAreaID() or Map:GetRealMapId()
    local map = Map:GetMap(1)
    if not map then return mapID, nil, nil, Map.DungeonLevel end
    return mapID, map.PlyrRZX, map.PlyrRZY, Map.DungeonLevel
end

-- The player's position, when gathering is on and the position is known.
local function gatherPos()
    local n = nx()
    if not (n and n.db and n.db.profile.Guide.GatherEnabled) then return end
    local mapID, x, y, level = Gather:PlayerPos()
    if mapID and x and y then return mapID, x, y, level end
end

-- The guide redraws its gather folders with the new node.
local function updateGuide()
    local map = nx().Map:GetMap(1)
    if map and map.Guide then map.Guide:Update() end
end

function Gather:GatheredHerb(name)
    local mapID, x, y, level = gatherPos()
    local id = mapID and nx():HerbNameToId(name)
    if not id then return end
    self:RecordHerb(id, mapID, x, y, level)
    updateGuide()
end

function Gather:GatheredMine(name)
    local mapID, x, y, level = gatherPos()
    local id = mapID and nx():MineNameToId(name)
    if not id then return end
    self:RecordMine(id, mapID, x, y, level)
    updateGuide()
end

-- Timber size by node name (retail logging).
local function timberSize(name)
    local L = LibStub("AceLocale-3.0"):GetLocale("Carbonite")
    if name == L["Small Timber"] then return 1 end
    if name == L["Timber"] or name == L["Medium Timber"] then return 2 end
    if name == L["Large Timber"] then return 3 end
end

function Gather:GatheredTimber(name)
    local mapID, x, y, level = gatherPos()
    local size = mapID and timberSize(name)
    if not size then return end
    nx():GatherTimber(size, mapID, x, y, level)
    updateGuide()
end

-- Opened objects (artifacts, gas, Everfrost) go to the "Misc" gather list.
function Gather:GatheredOpen(typ)
    local mapID, x, y, level = gatherPos()
    if mapID then nx():Gather("Misc", typ, mapID, x, y, level, "ShowGatherA") end
end

-- ----------------------------------------------------------------
-- Expansion-aware show / hide filters. Forward to the legacy
-- helpers on the addon table; both already exist (added in earlier
-- commits to fix WoD+ gather node detection).
-- ----------------------------------------------------------------

function Gather:GetMaxSkill()
    local n = nx()
    if n and n.GetMaxGatherSkill then return n:GetMaxGatherSkill() end
    return Carbonite.Compat.Expansion and Carbonite.Compat.Expansion:GetMaxGatherSkill() or 9999
end

function Gather:ShouldShowNode(skill, isExpansionNode)
    local n = nx()
    if n and n.ShouldShowGatherNode then return n:ShouldShowGatherNode(skill, isExpansionNode) end
    if not skill then return true end
    return skill <= self:GetMaxSkill()
end
