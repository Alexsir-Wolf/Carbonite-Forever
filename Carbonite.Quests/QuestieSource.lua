-- Carbonite.Quests | QuestieSource
-- Quests the Forever client has and Carbonite's camelot data lacks, read from QuestieDB.
-- They are marked ForeverOnly: Carbonite's data is Classic Era's, so these have no Wowhead page.
--
-- Carbonite's camelot quest data was generated offline from an older Questie export, and
-- Forever keeps adding quests. QuestieDB (a library addon, usable without Questie) carries the
-- current Forever data behind a versioned API, asked for by name: `GetLibQuestieDB`, contract 6
-- (#312). A QuestieDB before 1.1.12 has only the `LibQuestieDB` global, contract 4. Once
-- Carbonite has processed its own data (Nx.Quest:ProcessQuestDB), this module converts every
-- QuestieDB quest Carbonite does not have into Carbonite's record format and adds it, with the
-- same indexes ProcessQuestDB builds (sorted list, quest givers per map, chains), so the map,
-- the watch list, Goto and the quest window treat it like any other quest.
--
-- * Carbonite's own records keep what they have; only fields they lack (Start, End,
--   Objectives) are filled. A record Carbonite synthesized from the quest log for a quest it
--   had no data for (marked Synth, Nx.Quest:SynthHeader) is replaced.
-- * Forever redrew Mulgore, Eastern Plaguelands, Redridge and Stormwind. As each data file
--   loads, Carbonite's Classic Era points there are projected with EraToForeverByUiMapId.
-- * The work runs in batches over frames; quests in the player's log go first. No chat output
--   except one line when the installed QuestieDB cannot be used. When GetLibQuestieDB refuses
--   Carbonite's contract, QuestieDB tells the player itself.
-- * Nothing runs without QuestieDB. Loaded by the Forever (camelot) TOC only.
--
-- Record format written (DataAndComm.lua Unpack / UnpackSE / ParseLoc):
--   Quest      "name|side|level|minLevel|nextId|0|0"   side 1 Alliance, 2 Horde, 3 both
--   Start/End  "name|uiMapID|32|x|y"                   name literal: new NPCs are in no
--                                                      Carbonite table, NPC/object ids collide
--   Objectives { [n] = { "desc|uiMapID|32|x|y", ... } }
--
-- Public (on Nx.Quest.QuestieSource, for tests and diagnostics):
--   QS.Convert(qId)      Carbonite record for one QuestieDB quest, or nil
--   QS:Start()           convert and add the missing quests (runs after ProcessQuestDB)
--   QS.added             quest ids added by the last completed run
--   QS.filled            quest ids whose missing fields the last completed run filled
--   QS.ForeverLoc(f, s)  one location string projected with f(uiMapId, x, y)
--   QS.ConvertLoadedCoords(lib)  project the Era points of records not yet converted
--   QS.InDungeon(qId, instanceId)  { items } when QuestieDB places the quest inside that
--                        instance (no positions there), else nil; for the dungeon panel
--   QS.XPAt(questLevel, xp, playerLevel)  XP a quest gives at a player level
--   Nx.Quest:GetXP(qId)  that XP for the player: the client's for a logged quest, else the QuestXP table, or nil
--   Nx.Quest:XPText(qId) the XP as " 1.650 XP" for lists and tooltips, or ""
--   Nx.Quest:MeetsQuestieRequirements(qId)  false when QuestieDB says the character cannot
--                        take it: a profession below the skill it asks, reputation outside
--                        the range it asks, a quest that excludes it done or in the log, or
--                        the next quest of its chain done or in the log
--   Nx.Quest:QuestiePrereqMet(qId)  whether QuestieDB's prerequisites are done, or nil when
--                        QuestieDB lists none (Nx.Quest:PrereqMet then reads Nx.QuestPrev)
--   Nx.Quest:QuestieRequiredLevel(qId)  QuestieDB's minimum level, or nil
--   Nx.Quest:QuestieQuestKind(qId)  "event", "daily" (also weekly, monthly), "repeatable" or nil

local addonName = ...
local Nx = _G.Nx
if not Nx or not Nx.Quest then return end
local L = LibStub("AceLocale-3.0"):GetLocale("Carbonite.Quest", true)

local QS = {}
Nx.Quest.QuestieSource = QS

local floor, format, max, min = math.floor, string.format, math.max, math.min
local ipairs, pairs, pcall, tostring, type = ipairs, pairs, pcall, tostring, type
local sort, tinsert = table.sort, table.insert

local CONTRACT = 6          -- asked of GetLibQuestieDB (#312)
local GLOBAL_CONTRACT = 4   -- checked on the LibQuestieDB global of a QuestieDB before 1.1.12
local ADDON_NAME = type(addonName) == "string" and addonName ~= "" and addonName or "Carbonite.Quests"
local BATCH = 50
local MAX_POINTS = 20
local BOTH_SIDES = 3

local built = {}        -- qId -> record, or false when it cannot be converted
local spawnCache = {}   -- "Npc:id" / "Object:id" -> spawns table or false
local zoneMap, zoneParents
local said, generation = false, 0

QS.added = {}
QS.filled = {}

local function Say(msg)
    if said then return end
    said = true
    Nx.prt(L["QuestieDB quests not added: %s"], tostring(msg))
end

--------------------------------------------------------------------------------------------
-- QuestieDB access
--------------------------------------------------------------------------------------------

local function DecodeTable(src)
    if type(src) == "table" then return src end
    if type(src) ~= "string" or not loadstring then return {} end
    local fn = loadstring(src)
    if not fn then return {} end
    local ok, t = pcall(fn)
    return ok and type(t) == "table" and t or {}
end

-- AreaTable ids (QuestieDB's spawn and zone keys) to uiMapIDs (Carbonite's maps), from the
-- conversion data QuestieDB ships for Questie's ZoneDB: base table, then its overrides.
local function LoadZones(lib)
    local zoneDB = lib.Support and lib.Support.Get and lib.Support.Get("ZoneDB")
    local private = type(zoneDB) == "table" and zoneDB.private
    if type(private) ~= "table" then return false end
    zoneMap = DecodeTable(private.areaIdToUiMapId)
    for areaId, uiMapId in pairs(DecodeTable(private.areaIdToUiMapIdOverride)) do
        zoneMap[areaId] = uiMapId
    end
    zoneParents = DecodeTable(private.subZoneToParentZone)
    for areaId, parentId in pairs(DecodeTable(private.subZoneToParentZoneOverride)) do
        zoneParents[areaId] = parentId
    end
    return next(zoneMap) ~= nil
end

-- QuestieDB, asked for once, by name and contract (#312). GetLibQuestieDB (QuestieDB 1.1.12,
-- contract 6) checks the contract itself and tells the player when it refuses, so a refusal says
-- nothing here; an error is said once. A QuestieDB before it has only the LibQuestieDB global,
-- which is going away: it is read only then. Returns the library or nil, and true when it came
-- from GetLibQuestieDB.
local asked, askedLib = false, nil
local function QuestieLib()
    local get = _G.GetLibQuestieDB
    if type(get) ~= "function" then
        local lib = _G.LibQuestieDB
        return type(lib) == "table" and lib or nil, false
    end
    if not asked then
        asked = true
        local ok, lib = pcall(get, CONTRACT, ADDON_NAME)
        if not ok then
            Say(lib)
        elseif type(lib) == "table" then
            askedLib = lib
        end
    end
    return askedLib, true
end

-- The installed QuestieDB with everything this module reads, or nil. A problem is said once.
-- RequireContract is only for the global: GetLibQuestieDB already checked the contract, and
-- RequireContract goes away with the global.
local function Lib()
    local lib, named = QuestieLib()
    if not lib then return nil end
    if not named then
        if type(lib.RequireContract) ~= "function" then
            Say("QuestieDB has no RequireContract")
            return nil
        end
        local ok, compatible, msg = pcall(lib.RequireContract, GLOBAL_CONTRACT)
        if not ok or not compatible then
            Say(ok and msg or compatible)
            return nil
        end
    end
    for _, name in ipairs({ "Quest", "Npc", "Object", "Item" }) do
        if type(lib[name]) ~= "table" or type(lib[name].Get) ~= "function" then
            Say("QuestieDB has no " .. name .. ".Get")
            return nil
        end
    end
    if not zoneMap and not LoadZones(lib) then
        Say("QuestieDB has no zone conversion data")
        return nil
    end
    return lib
end

local function Get(lib, entity, id, key)
    local ok, value = pcall(lib[entity].Get, id, key)
    if ok then return value end
end

local function Spawns(lib, entity, id)
    local key = entity .. ":" .. tostring(id)
    local spawns = spawnCache[key]
    if spawns == nil then
        spawns = Get(lib, entity, id, "spawns")
        spawns = type(spawns) == "table" and spawns or false
        spawnCache[key] = spawns
    end
    return spawns or nil
end

local function Clean(text)
    if type(text) ~= "string" then return nil end
    text = text:gsub("|", "")
    return text ~= "" and text or nil
end

--------------------------------------------------------------------------------------------
-- Conversion
--------------------------------------------------------------------------------------------

-- uiMapID of an AreaTable id, when Carbonite has that map.
local function UiMap(areaId)
    local uiMapId = zoneMap[areaId]
    if not uiMapId and zoneParents[areaId] then uiMapId = zoneMap[zoneParents[areaId]] end
    local worldInfo = Nx.Map and Nx.Map.MapWorldInfo
    if type(uiMapId) == "number" and uiMapId > 0 and worldInfo and worldInfo[uiMapId] then
        return uiMapId
    end
end

local function SortedKeys(t)
    local keys = {}
    for k in pairs(t) do
        if type(k) == "number" then keys[#keys + 1] = k end
    end
    sort(keys)
    return keys
end

-- Spawns are { [areaId] = { {x, y, phase?}, ... } } in percent; -1,-1 means inside an
-- instance. Points on the quest's own map come first.
local function AddPoints(points, spawns, preferMap, limit)
    if type(spawns) ~= "table" then return end
    local areas = SortedKeys(spawns)
    for pass = 1, 2 do
        for _, areaId in ipairs(areas) do
            local uiMapId = UiMap(areaId)
            if uiMapId and (pass == 1) == (uiMapId == preferMap) then
                for _, p in ipairs(spawns[areaId]) do
                    if #points >= limit then return end
                    local x, y = type(p) == "table" and p[1], type(p) == "table" and p[2]
                    if type(x) == "number" and type(y) == "number" and x >= 0 and y >= 0 then
                        points[#points + 1] = { uiMapId, x, y }
                    end
                end
            end
        end
    end
end

local function Loc(name, point)
    return format("%s|%d|32|%.2f|%.2f", name, point[1], point[2], point[3])
end

-- A side for Carbonite from QuestieDB's race mask. Masks reach bit 33 (Skyborne), past what
-- bit.band handles, so bits are tested arithmetically.
local function HasAnyBit(mask, of)
    for bit = 0, 40 do
        local p = 2 ^ bit
        if p > mask or p > of then return false end
        if mask % (2 * p) >= p and of % (2 * p) >= p then return true end
    end
    return false
end

function QS.Side(races, factionMasks)
    if type(races) ~= "number" or races <= 0 or type(factionMasks) ~= "table" then return BOTH_SIDES end
    local alliance = type(factionMasks.Alliance) == "number" and HasAnyBit(races, factionMasks.Alliance)
    local horde = type(factionMasks.Horde) == "number" and HasAnyBit(races, factionMasks.Horde)
    if alliance and not horde then return 1 end
    if horde and not alliance then return 2 end
    return BOTH_SIDES
end

-- Start or End: the first starter/ender with a spawn Carbonite can show, else a name without
-- a position ("|0|..." is Carbonite's no-coordinates sentinel).
local function StartEnd(lib, ids, preferMap)
    if type(ids) ~= "table" then return nil end
    local fallback
    for group, entity in ipairs({ "Npc", "Object" }) do
        for _, id in ipairs(type(ids[group]) == "table" and ids[group] or {}) do
            local name = Clean(Get(lib, entity, id, "name"))
            if name then
                local points = {}
                AddPoints(points, Spawns(lib, entity, id), preferMap, 1)
                if points[1] then return Loc(name, points[1]) end
                fallback = fallback or format("%s|0|32|0|0", name)
            end
        end
    end
    return fallback
end

-- Objective groups in QuestieDB order: creatures, objects, items; then an area to explore.
local function Objectives(lib, objectives, triggerEnd, preferMap, units)
    local list = {}
    local function add(desc, points)
        if desc and points[1] then
            local locs = {}
            for i, point in ipairs(points) do locs[i] = Loc(desc, point) end
            list[#list + 1] = locs
            return #list
        end
    end
    if type(objectives) == "table" then
        for group, entity in ipairs({ "Npc", "Object", "Item" }) do
            for _, entry in ipairs(type(objectives[group]) == "table" and objectives[group] or {}) do
                local id = type(entry) == "table" and entry[1]
                if type(id) == "number" then
                    local desc = Clean(entry[2]) or Clean(Get(lib, entity, id, "name"))
                    local points = {}
                    if entity == "Item" then
                        for _, npcId in ipairs(Get(lib, "Item", id, "npcDrops") or {}) do
                            AddPoints(points, Spawns(lib, "Npc", npcId), preferMap, MAX_POINTS)
                        end
                        for _, objectId in ipairs(Get(lib, "Item", id, "objectDrops") or {}) do
                            AddPoints(points, Spawns(lib, "Object", objectId), preferMap, MAX_POINTS)
                        end
                    else
                        AddPoints(points, Spawns(lib, entity, id), preferMap, MAX_POINTS)
                    end
                    local n = add(desc, points)
                    if n and entity == "Npc" then units[id] = n end
                end
            end
        end
    end
    if type(triggerEnd) == "table" then
        local points = {}
        AddPoints(points, triggerEnd[2], preferMap, MAX_POINTS)
        add(Clean(triggerEnd[1]), points)
    end
    return list[1] and list or nil
end

local QUEST_KEYS = { "name", "startedBy", "finishedBy", "requiredLevel", "questLevel",
    "requiredRaces", "requiredClasses", "objectives", "triggerEnd", "preQuestGroup",
    "preQuestSingle", "nextQuestInChain", "zoneOrSort" }

-- Carbonite record for one QuestieDB quest, plus what goes into Carbonite's side tables.
-- Nil when the quest has nothing Carbonite could place on a map.
function QS.Convert(qId, lib)
    lib = lib or Lib()
    if not lib then return nil end
    local ok, v = pcall(lib.Quest.GetAll, qId, QUEST_KEYS)
    if not ok or type(v) ~= "table" then return nil end
    local name, startedBy, finishedBy, reqLevel, questLevel, races, classes, objectives,
        triggerEnd, preGroup, preSingle, nextId, zone = v[1], v[2], v[3], v[4], v[5], v[6],
        v[7], v[8], v[9], v[10], v[11], v[12], v[13]

    name = Clean(name)
    -- "<NYI>" marks quests the game does not offer (not yet implemented); Questie hides them too.
    if not name or name:find("<NYI>", 1, true) then return nil end
    local preferMap = type(zone) == "number" and zone > 0 and UiMap(zone) or nil
    local units = {}
    local record = {
        Start = StartEnd(lib, startedBy, preferMap),
        End = StartEnd(lib, finishedBy, preferMap),
        Objectives = Objectives(lib, objectives, triggerEnd, preferMap, units),
    }
    local placed = record.Objectives
    for _, se in ipairs({ record.Start, record.End }) do
        if se and not se:find("|0|32|0|0", 1, true) then placed = true end
    end
    if not placed then return nil end

    reqLevel = type(reqLevel) == "number" and reqLevel > 0 and floor(reqLevel) or 0
    local level = type(questLevel) == "number" and questLevel > 0 and floor(questLevel) or reqLevel
    record.Quest = format("%s|%d|%d|%d|%d|0|0", name, QS.Side(races, lib.Enum and lib.Enum.factionRaceMasks),
        level, reqLevel, type(nextId) == "number" and nextId or 0)

    local prev = type(preSingle) == "table" and preSingle[1] or type(preGroup) == "table" and preGroup[1]
    return record, {
        classes = type(classes) == "number" and classes > 0 and classes or nil,
        prev = type(prev) == "number" and prev or nil,
        units = units,
    }
end

--------------------------------------------------------------------------------------------
-- Era coordinates in Carbonite's own data
--------------------------------------------------------------------------------------------
-- Dungeons (#8)
--------------------------------------------------------------------------------------------

-- QuestieDB files what is inside an instance under the instance's AreaTable ids, with no
-- position (-1, -1): Carbonite has no map for them, so Convert leaves those points out. The
-- dungeon panel (Carbonite/Modules/Map/DungeonGuide.lua) lists them instead.

local areaCache, dungeonCache = {}, {}

-- AreaTable ids of an instance (GetInstanceInfo's 8th value): its zone and the other ids
-- QuestieDB files it under. Nil when QuestieDB does not know the instance.
local function InstanceAreas(lib, instanceId)
    local cached = areaCache[instanceId]
    if cached ~= nil then return cached or nil end
    local zoneDB = lib.Support and lib.Support.Get and lib.Support.Get("ZoneDB")
    local byInstance = type(zoneDB) == "table" and DecodeTable(zoneDB.instanceIdToAreaId) or {}
    local areaId = byInstance[instanceId]
    local areas = false
    if type(areaId) == "number" then
        areas = { [areaId] = true }
        local dungeons = DecodeTable(type(zoneDB.private) == "table" and zoneDB.private.dungeons)
        local entry = dungeons[areaId]
        for _, alt in ipairs(type(entry) == "table" and type(entry[2]) == "table" and entry[2] or {}) do
            areas[alt] = true
        end
    end
    areaCache[instanceId] = areas
    return areas or nil
end

local function SpawnsIn(spawns, areas)
    for areaId in pairs(type(spawns) == "table" and spawns or {}) do
        if areas[areaId] or (zoneParents and zoneParents[areaId] and areas[zoneParents[areaId]]) then
            return true
        end
    end
    return false
end

local function DropsIn(lib, itemId, areas)
    for _, npcId in ipairs(Get(lib, "Item", itemId, "npcDrops") or {}) do
        if SpawnsIn(Spawns(lib, "Npc", npcId), areas) then return true end
    end
    for _, objectId in ipairs(Get(lib, "Item", itemId, "objectDrops") or {}) do
        if SpawnsIn(Spawns(lib, "Object", objectId), areas) then return true end
    end
    return false
end

-- What QuestieDB places of a quest inside an instance: nil when nothing, else
-- { items = { names of objective items that drop there } }. The quest counts when its zone is
-- the instance, or an objective creature, object or item drop, or who ends it, is inside.
function QS.InDungeon(qId, instanceId, lib)
    lib = lib or Lib()
    if not lib or type(instanceId) ~= "number" then return nil end
    local key = instanceId .. ":" .. tostring(qId)
    local cached = dungeonCache[key]
    if cached ~= nil then return cached or nil end
    local areas = InstanceAreas(lib, instanceId)
    local ok, v = false, nil
    if areas then ok, v = pcall(lib.Quest.GetAll, qId, { "zoneOrSort", "objectives", "finishedBy" }) end
    if not ok or type(v) ~= "table" then
        dungeonCache[key] = false
        return nil
    end
    local zone, objectives, finishedBy = v[1], v[2], v[3]
    local inside = type(zone) == "number" and areas[zone] or false
    local items = {}
    for group, entity in ipairs({ "Npc", "Object", "Item" }) do
        local list = type(objectives) == "table" and type(objectives[group]) == "table" and objectives[group] or {}
        for _, entry in ipairs(list) do
            local id = type(entry) == "table" and entry[1]
            if type(id) == "number" then
                if entity == "Item" then
                    if DropsIn(lib, id, areas) then
                        items[#items + 1] = Clean(entry[2]) or Clean(Get(lib, "Item", id, "name")) or tostring(id)
                        inside = true
                    end
                elseif SpawnsIn(Spawns(lib, entity, id), areas) then
                    inside = true
                end
            end
        end
    end
    for group, entity in ipairs({ "Npc", "Object" }) do
        for _, id in ipairs(type(finishedBy) == "table" and type(finishedBy[group]) == "table" and finishedBy[group] or {}) do
            if not inside and SpawnsIn(Spawns(lib, entity, id), areas) then inside = true end
        end
    end
    local result = inside and { items = items } or false
    dungeonCache[key] = result
    return result or nil
end

--------------------------------------------------------------------------------------------

local POINT, AREA = 32, 35

-- "desc|uiMapId|type|x|y[|w|h]" with x, y projected by convert(uiMapId, x, y). Points keep
-- their trailing fields; an area is projected corner to corner, which keeps it exact because
-- the projection is linear. Other types and unknown maps come back unchanged.
function QS.ForeverLoc(convert, loc)
    if type(loc) ~= "string" then return loc end
    local desc, map, typ, x, y, rest = loc:match("^([^|]*)|(%d+)|(%d+)|([^|]+)|([^|]+)(.*)$")
    map, typ, x, y = tonumber(map), tonumber(typ), tonumber(x), tonumber(y)
    if not (map and x and y) or (typ ~= POINT and typ ~= AREA) then return loc end
    local fx, fy = convert(map, x, y)
    if fx == x and fy == y then return loc end
    if typ == POINT then
        return format("%s|%d|%d|%.2f|%.2f%s", desc, map, typ, fx, fy, rest)
    end
    local w, h = rest:match("^|([^|]+)|([^|]+)$")
    w, h = tonumber(w), tonumber(h)
    if not (w and h) then return loc end
    local ex, ey = convert(map, x + w, y + h)
    return format("%s|%d|%d|%.2f|%.2f|%.2f|%.2f", desc, map, typ, fx, fy, ex - fx, ey - fy)
end

local function ProjectRecord(convert, q)
    q.Start = QS.ForeverLoc(convert, q.Start)
    q.End = QS.ForeverLoc(convert, q.End)
    for _, locs in pairs(type(q.Objectives) == "table" and q.Objectives or {}) do
        if type(locs) == "table" then
            for n, loc in ipairs(locs) do locs[n] = QS.ForeverLoc(convert, loc) end
        end
    end
end

-- Records come from the data files as fresh tables, so ForeverCoords marks the ones already
-- handled: each point is projected once. Synthesized records hold live (Forever) points.
function QS.ConvertLoadedCoords(lib)
    local convert = lib and lib.EraToForeverByUiMapId
    if type(convert) ~= "function" then return end
    for _, q in pairs(Nx.Quests) do
        if type(q) == "table" and not q.ForeverCoords then
            if not q.Synth then pcall(ProjectRecord, convert, q) end
            q.ForeverCoords = true
        end
    end
end

-- Each data file loads through Nx.ModQuests:LoadN (SuperTrack.lua), before quest-log patches
-- can add live points to those records.
if hooksecurefunc and type(Nx.ModQuests) == "table" then
    for name, fn in pairs(Nx.ModQuests) do
        if type(fn) == "function" and name:match("^Load%d+$") then
            hooksecurefunc(Nx.ModQuests, name, function() QS.ConvertLoadedCoords(Lib()) end)
        end
    end
end

--------------------------------------------------------------------------------------------
-- Adding to Carbonite
--------------------------------------------------------------------------------------------

local function IsSynthesized(q)
    return type(q) == "table" and q.Synth == true
end

local function Inject(qId, entry)
    local record, extra = entry[1], entry[2]
    -- A fresh table each time: ProcessQuestDB-style indexing writes CNum/CLvlMax into it.
    Nx.Quests[qId] = { Quest = record.Quest, Start = record.Start, End = record.End,
        Objectives = record.Objectives, ForeverCoords = true, ForeverOnly = true }
    Nx.Quests[-qId] = nil

    if extra.classes then
        Nx.QuestRequiredClasses = Nx.QuestRequiredClasses or {}
        Nx.QuestRequiredClasses[qId] = Nx.QuestRequiredClasses[qId] or extra.classes
    end
    if extra.prev then
        Nx.QuestPrev = Nx.QuestPrev or {}
        Nx.QuestPrev[qId] = Nx.QuestPrev[qId] or extra.prev
    end
    if Nx.Units2Quests then
        for npcId, objective in pairs(extra.units) do
            local token = format("%d,%d", qId, objective)
            local cur = Nx.Units2Quests[npcId]
            if not cur then
                Nx.Units2Quests[npcId] = token
            elseif not ("|" .. cur .. "|"):find("|" .. token .. "|", 1, true) then
                Nx.Units2Quests[npcId] = cur .. "|" .. token
            end
        end
    end
end

-- The quest giver on its map (Quest.QGivers), as ProcessQuestDB indexes it.
local function AddGiver(qId, q)
    local Quest = Nx.Quest
    local giver, zone, x, y = Quest:GetSEPos(q.Start)
    if zone and x and y and x ~= 0 and y ~= 0 then
        Quest.QGivers = Quest.QGivers or {}
        local key = format("%s=%d%d", giver, floor(x), floor(y))
        local onMap = Quest.QGivers[zone] or {}
        Quest.QGivers[zone] = onMap
        onMap[key] = (onMap[key] or "") .. format("%6x", qId)
    end
end

-- Whether ProcessQuestDB lists the quest for this character (side and level filter).
local function Listed(q)
    local profile = Nx.qdb and Nx.qdb.profile and Nx.qdb.profile.Quest or {}
    local enemySide = Nx.PlFactionNum == 1 and 1 or 2
    local loadLevel = max(1, (UnitLevel and UnitLevel("player") or 1) + (profile.LevelsToLoad or 0))
    local _, side, level = Nx.Quest:Unpack(q.Quest)
    level = level or 0
    return not (side == enemySide or level > 0 and profile.maxLoadLevel and level > loadLevel)
end

-- Fills the fields a Carbonite record lacks from the QuestieDB record; keeps the rest.
local function Fill(qId, q, record)
    local filled = false
    for _, key in ipairs({ "Start", "End", "Objectives" }) do
        if q[key] == nil and record[key] ~= nil then
            q[key] = record[key]
            filled = true
        end
    end
    if filled and q.Start == record.Start and Listed(q) then AddGiver(qId, q) end
    return filled
end

-- What ProcessQuestDB does for each quest (SuperTrack.lua), for the added ones only: the
-- sorted list, chain numbers and quest givers per map. Re-running ProcessQuestDB instead would
-- print its "Quests Loaded" line again.
local function Index(ids)
    local Quest = Nx.Quest
    Quest.Sorted = Quest.Sorted or {}

    for _, qId in ipairs(ids) do
        local q = Nx.Quests[qId]
        if Listed(q) then
            local _, _, level, _, nextId = Quest:Unpack(q.Quest)
            level = level or 0
            tinsert(Quest.Sorted, qId)
            if not q.CNum and nextId and nextId > 0 then
                local maxLevel, qc, count, seen = level, q, 0, {}
                while qc do
                    count = count + 1
                    qc.CNum = count
                    local _, _, lvl, _, nxt = Quest:Unpack(qc.Quest)
                    maxLevel = max(maxLevel, lvl or 0)
                    if not nxt or nxt == 0 or seen[nxt] or count > 40 then break end
                    seen[nxt] = true
                    qc = Nx.Quests[nxt]
                end
                q.CLvlMax = maxLevel
            end
            AddGiver(qId, q)
        end
    end

    Nx.QuestsByTitle = nil
    if Quest.RecordQuests then Quest:RecordQuests() end
    if Quest.List and Quest.List.Opened and Quest.List.Update then Quest.List:Update() end
end

-- Quest ids in the player's log, converted first so the live quests get data before Carbonite
-- synthesizes stand-ins for them.
local function LogQuestIds()
    local ids = {}
    local log = C_QuestLog
    if log and log.GetNumQuestLogEntries and log.GetInfo then
        local ok, count = pcall(log.GetNumQuestLogEntries)
        for i = 1, ok and type(count) == "number" and count or 0 do
            local okInfo, info = pcall(log.GetInfo, i)
            if okInfo and type(info) == "table" and not info.isHeader and type(info.questID) == "number" then
                ids[#ids + 1] = info.questID
            end
        end
    end
    return ids
end

function QS:Start()
    local lib = Lib()
    if not lib then return end
    local okIds, all = pcall(lib.Quest.GetAllIds)
    if not okIds or type(all) ~= "table" then return end

    generation = generation + 1
    local run = generation
    local queue = LogQuestIds()
    for _, qId in ipairs(all) do queue[#queue + 1] = qId end

    local added, filled, seen, i = {}, {}, {}, 1
    local function step()
        if run ~= generation then return end      -- Carbonite reloaded its data meanwhile
        local last = min(i + BATCH - 1, #queue)
        for k = i, last do
            local qId = queue[k]
            local q = Nx.Quests[qId]
            local replace = q == nil or IsSynthesized(q)
            local incomplete = not replace and type(q) == "table"
                and (q.Start == nil or q.End == nil or q.Objectives == nil)
            if not seen[qId] and (replace or incomplete) then
                seen[qId] = true
                local entry = built[qId]
                if entry == nil then
                    local ok, record, extra = pcall(QS.Convert, qId, lib)
                    entry = ok and record and { record, extra } or false
                    built[qId] = entry
                end
                if entry and replace then
                    Inject(qId, entry)
                    added[#added + 1] = qId
                elseif entry and Fill(qId, q, entry[1]) then
                    filled[#filled + 1] = qId
                end
            end
        end
        i = last + 1
        if i <= #queue then
            C_Timer.After(0, step)
        else
            QS.added = added
            QS.filled = filled
            if added[1] then
                local ok, err = pcall(Index, added)
                if not ok then Say(err) end
            end
        end
    end
    step()
end

-- After each completed ProcessQuestDB: at login, and whenever Carbonite reloads its data
-- (which rebuilds Nx.Quests). In combat ProcessQuestDB defers itself and is called again.
if hooksecurefunc then
    hooksecurefunc(Nx.Quest, "ProcessQuestDB", function()
        if InCombatLockdown and InCombatLockdown() then return end
        local ok, err = pcall(QS.Start, QS)
        if not ok then Say(err) end
    end)
end

-------------------------------------------------------------------------------
-- Quest XP. QuestieDB keeps { quest level, full XP } per quest id. The game
-- cuts the XP when the player is over 5 levels above the quest and rounds it
-- to a step that grows with the amount.
-------------------------------------------------------------------------------

-- Share of the XP by levels above the quest: 6 above gives 80%, 9 gives 20%,
-- 10 or more give 10%.
local XP_SHARE = { [6] = .8, [7] = .6, [8] = .4, [9] = .2 }

local function RoundXP(xp)
    local step = xp <= 100 and 5 or xp <= 500 and 10 or xp <= 1000 and 25 or 50
    return floor(xp / step + .5) * step
end

function QS.XPAt(questLevel, xp, playerLevel)
    local over = playerLevel - questLevel
    local share = over <= 5 and 1 or XP_SHARE[over] or .1
    return RoundXP(xp * share)
end

-- The XP table. QuestieDB publishes it through Support, but drops it from there
-- after Questie's QuestXP module has taken it; that module keeps it in `db`.
local function XPTable()
    local lib = QuestieLib()
    local support = type(lib) == "table" and type(lib.Support) == "table" and lib.Support.Get
    local data = support and support("QuestXP")
    if type(data) == "table" and type(data.db) == "table" then return data.db end
    local loader = rawget(_G, "QuestieLoader")
    local module = type(loader) == "table" and loader.ImportModule and loader:ImportModule("QuestXP")
    return type(module) == "table" and type(module.db) == "table" and module.db or nil
end

-- XP the client gives for a quest in the log, already cut for the player's
-- level; nil when the client has no number for it (not cached, or a secret value).
local function LogXP(qId)
    local get = rawget(_G, "GetQuestLogRewardXP")
    if type(get) ~= "function" then return nil end
    local ok, xp = pcall(get, qId)
    if not ok or type(xp) ~= "number" then return nil end
    local positive, isPositive = pcall(function() return xp > 0 end)
    return positive and isPositive and xp or nil
end

function Nx.Quest:GetXP(qId)
    local level = UnitLevel("player")
    local maxLevel = GetMaxPlayerLevel and GetMaxPlayerLevel()
    if maxLevel and level >= maxLevel then return nil end
    local logXP = LogXP(qId)
    if logXP then return logXP end
    local db = XPTable()
    local entry = db and db[qId]
    if type(entry) ~= "table" or not entry[2] then return nil end
    local xp = QS.XPAt(entry[1] or level, entry[2], level)
    return xp > 0 and xp or nil
end

function Nx.Quest:XPText(qId)
    local xp = self:GetXP(qId)
    if not xp then return "" end
    local amount = BreakUpLargeNumbers and BreakUpLargeNumbers(xp) or tostring(xp)
    return format(" |cff9f9fff%s %s|r", amount, L["XP"])
end

--------------------------------------------------------------------------------------------
-- Requirements Carbonite's data lacks (#80)
--------------------------------------------------------------------------------------------

-- qId -> { skill, exclusive, minRep, maxRep, preSingle, preGroup, level, nextId } or false
local requirements = {}

-- A list of quest ids, or nil when it has none.
local function QuestIds(list)
    if type(list) ~= "table" then return nil end
    local ids = {}
    for _, id in ipairs(list) do
        if type(id) == "number" and id ~= 0 then ids[#ids + 1] = id end
    end
    return ids[1] and ids or nil
end

local function Requirements(qId)
    local cached = requirements[qId]
    if cached ~= nil then return cached end
    -- Only Quest.GetAll is needed: no zone data, unlike Lib().
    local lib = QuestieLib()
    local getAll = type(lib) == "table" and type(lib.Quest) == "table" and lib.Quest.GetAll
    local ok, v = false, nil
    if type(getAll) == "function" then
        ok, v = pcall(getAll, qId, { "requiredSkill", "exclusiveTo", "requiredMinRep", "requiredMaxRep",
            "preQuestSingle", "preQuestGroup", "requiredLevel", "nextQuestInChain" })
    end
    local req = false
    if ok and type(v) == "table" then
        local skill, exclusive = v[1], v[2]
        if type(skill) == "table" and type(skill[1]) == "number" then
            req = { skill = skill }
        end
        if type(exclusive) == "table" and exclusive[1] then
            req = req or {}
            req.exclusive = exclusive
        end
        for key, n in pairs({ minRep = 3, maxRep = 4 }) do
            local r = v[n]
            if type(r) == "table" and type(r[1]) == "number" and type(r[2]) == "number" then
                req = req or {}
                req[key] = r
            end
        end
        -- Prerequisites, minimum level and the next quest of the chain (#337)
        local preSingle, preGroup = QuestIds(v[5]), QuestIds(v[6])
        if preSingle or preGroup then
            req = req or {}
            req.preSingle, req.preGroup = preSingle, preGroup
        end
        if type(v[7]) == "number" and v[7] > 1 then
            req = req or {}
            req.level = floor(v[7])
        end
        if type(v[8]) == "number" and v[8] > 0 then
            req = req or {}
            req.nextId = v[8]
        end
    end
    requirements[qId] = req
    return req
end

-- Reputation with a faction, as QuestieDB counts it (raw points), or nil.
local function Reputation(factionId)
    local get = _G.GetFactionInfoByID
    if type(get) ~= "function" then return nil end
    local _, _, _, _, _, value = get(factionId)
    return type(value) == "number" and value or nil
end

local function Done(qId)
    local log = _G.C_QuestLog
    if log and log.IsQuestFlaggedCompleted and log.IsQuestFlaggedCompleted(qId) then return true end
    return Nx.Quest:GetQuest(qId) == "C"
end

--------------------------------------------------------------------------------------------
-- Quest kind: event, daily or repeatable (#80)
--------------------------------------------------------------------------------------------

-- questFlags DAILY 4096, WEEKLY 32768, MONTHLY 65536; specialFlags 1 repeatable, 2 needs a
-- world event (cmangos quest_template, as Questie reads them).
local QUEST_FLAGS_PERIODIC = { 4096, 32768, 65536 }
local SPECIAL_REPEATABLE, SPECIAL_EVENT = 1, 2

-- QuestSort ids (negative zoneOrSort) of holidays and recurring world events.
local EVENT_SORTS = {
    [-404] = true, [-402] = true, [-378] = true, [-376] = true, [-375] = true, [-374] = true,
    [-370] = true, [-369] = true, [-366] = true, [-364] = true, [-41] = true, [-22] = true,
    [-21] = true,
}

local function HasFlag(flags, flag)
    return type(flags) == "number" and flags % (flag * 2) >= flag
end

local kinds = {}            -- qId -> "event" | "daily" | "repeatable" | false

-- One kind per quest, the event first: a holiday daily counts as an event quest, and a
-- daily (also repeatable in the data) as a daily. nil for an ordinary quest or no QuestieDB.
function Nx.Quest:QuestieQuestKind(qId)
    local cached = kinds[qId]
    if cached ~= nil then return cached or nil end
    local lib = QuestieLib()
    local getAll = type(lib) == "table" and type(lib.Quest) == "table" and lib.Quest.GetAll
    local ok, v = false, nil
    if type(getAll) == "function" then ok, v = pcall(getAll, qId, { "questFlags", "specialFlags", "zoneOrSort" }) end
    local kind = false
    if ok and type(v) == "table" then
        local questFlags, special, zoneOrSort = v[1], v[2], v[3]
        if HasFlag(special, SPECIAL_EVENT) or EVENT_SORTS[zoneOrSort] then
            kind = "event"
        else
            for _, flag in ipairs(QUEST_FLAGS_PERIODIC) do
                if HasFlag(questFlags, flag) then kind = "daily" end
            end
            if not kind and HasFlag(special, SPECIAL_REPEATABLE) then kind = "repeatable" end
        end
    end
    kinds[qId] = kind
    return kind or nil
end

function Nx.Quest:MeetsQuestieRequirements(qId)
    local req = Requirements(qId)
    if not req then return true end
    if req.skill then
        local api = _G.Carbonite and _G.Carbonite.Compat and _G.Carbonite.Compat.Api
        local rank = api and api.Skill and api.Skill:GetRank(req.skill[1]) or 0
        if rank < (req.skill[2] or 1) then return false end
    end
    if req.minRep then
        local value = Reputation(req.minRep[1])
        if value and value < req.minRep[2] then return false end
    end
    if req.maxRep then
        local value = Reputation(req.maxRep[1])
        if value and value >= req.maxRep[2] then return false end
    end
    for _, other in ipairs(req.exclusive or {}) do
        if Done(other) or (self.IdToCurQ and self.IdToCurQ[other]) then return false end
    end
    -- The next quest of the chain done or in the log: this one is behind the player (#337)
    if req.nextId and (Done(req.nextId) or (self.IdToCurQ and self.IdToCurQ[req.nextId])) then
        return false
    end
    return true
end

--------------------------------------------------------------------------------------------
-- Prerequisites and minimum level from QuestieDB (#337)
--------------------------------------------------------------------------------------------
-- Carbonite's own Nx.QuestPrev has one quest before each and misses many; QuestieDB has them
-- all. Read as Questie's QuestieDB.IsDoable does.

-- A quest of a preQuestGroup is done, or one exclusive to it is, since the player could take
-- only one of them. A negative id asks for that quest itself.
local function GroupPartDone(id)
    if id < 0 then return Done(-id) end
    if Done(id) then return true end
    local other = Requirements(id)
    for _, exclusive in ipairs(other and other.exclusive or {}) do
        if Done(exclusive) then return true end
    end
    return false
end

-- One quest of preQuestSingle done is enough. preQuestGroup, read only without preQuestSingle,
-- needs all of its quests. nil when QuestieDB lists no prerequisite.
function Nx.Quest:QuestiePrereqMet(qId)
    local req = Requirements(qId)
    if not req then return nil end
    if req.preSingle then
        for _, id in ipairs(req.preSingle) do
            if id > 0 and Done(id) then return true end
        end
        return false
    end
    if req.preGroup then
        for _, id in ipairs(req.preGroup) do
            if not GroupPartDone(id) then return false end
        end
        return true
    end
    return nil
end

function Nx.Quest:QuestieRequiredLevel(qId)
    local req = Requirements(qId)
    return req and req.level or nil
end

